setup_file() {
	export BATS_TEST_TIMEOUT=5
}

setup() {
	abyte="$BATS_TEST_DIRNAME/../abyte"
	input="$BATS_TEST_TMPDIR/input"
	actual="$BATS_TEST_TMPDIR/actual"
	expected="$BATS_TEST_TMPDIR/expected"
	diagnostic="$BATS_TEST_TMPDIR/stderr"
}

assert_transfer() {
	local expected_status=$1
	shift
	local actual_status=0

	"$abyte" "$@" <"$input" >"$actual" 2>"$diagnostic" || actual_status=$?
	[ "$actual_status" -eq "$expected_status" ]
	cmp "$expected" "$actual"
	if [ "$expected_status" -eq 2 ]; then
		[ -s "$diagnostic" ]
	else
		[ ! -s "$diagnostic" ]
	fi
}

@test "keep going transfers NUL, high bytes, and the rest of the input" {
	printf 'ABC\000\377DEF' >"$input"
	cp "$input" "$expected"
	assert_transfer 1 -k '\000'
}

@test "fail fast writes only the prefix at a block boundary" {
	dd if=/dev/zero of="$expected" bs=65536 count=1 2>/dev/null
	cp "$expected" "$input"
	printf 'Xtail' >>"$input"
	assert_transfer 1 -f X
}

@test "fail fast writes nothing when the first byte is prohibited" {
	printf '\000tail' >"$input"
	: >"$expected"
	assert_transfer 1 -f '\000'
}

@test "fail fast stops an infinite input stream at the first newline" {
	printf 'line' >"$expected"
	run bash -c '
		set +o pipefail
		yes line 2>/dev/null | "$1" -f -- "$2" | { head -c 100; cat >/dev/null; } >"$3"
		exit "${PIPESTATUS[1]}"
	' bash "$abyte" '\n' "$actual"
	[ "$status" -eq 1 ]
	cmp "$expected" "$actual"
	[ -z "$output" ]
}

@test "empty and complemented sets handle empty and nonempty input" {
	printf '\000\377' >"$input"
	cp "$input" "$expected"
	assert_transfer 0 -k ''
	assert_transfer 1 -kc ''
	assert_transfer 0 -kc '\000-\377'
	: >"$input"
	: >"$expected"
	assert_transfer 0 -fc ''
}

@test "ranges include both endpoints and accept escaped bytes" {
	printf 'z' >"$input"
	cp "$input" "$expected"
	assert_transfer 1 -k 'a-zz'
	printf '\377' >"$input"
	cp "$input" "$expected"
	assert_transfer 1 -k '\376-\377'
	printf '\0007' >"$input"
	cp "$input" "$expected"
	assert_transfer 0 -fc '\0007'
}

@test "escaped literals and option terminator are accepted" {
	printf '%s' '-' >"$input"
	cp "$input" "$expected"
	assert_transfer 1 -k -- '\-'
	printf '\\\n\r\t' >"$input"
	: >"$expected"
	assert_transfer 1 -f $'\\\\'
	cp "$input" "$expected"
	assert_transfer 0 -kc '\\\n\r\t'
}

@test "invalid sets fail before transferring input" {
	printf 'input' >"$input"
	: >"$expected"
	for set in '\00' '\400' '\q' $'\\' 'z-a' 'a-b-c' 'a-' '-a'; do
		assert_transfer 2 -k -- "$set"
	done
}

@test "standalone help and version print one line without reading stdin" {
	printf 'abyte 0.1.0-dev\n' >"$expected"
	"$abyte" --version 0<&- >"$actual" 2>"$diagnostic"
	cmp "$expected" "$actual"
	[ ! -s "$diagnostic" ]

	printf 'Usage: abyte (-f | -k) [-c] [--] SET\n' >"$expected"
	"$abyte" --help 0<&- >"$actual" 2>"$diagnostic"
	cmp "$expected" "$actual"
	[ ! -s "$diagnostic" ]
}

@test "help and version require one exact argument" {
	printf 'input' >"$input"
	: >"$expected"
	assert_transfer 2 --hel
	assert_transfer 2 --version=x
	assert_transfer 2 --version extra
	assert_transfer 2 --help --help
	assert_transfer 2 -k --help
}

@test "options must precede SET and may appear only once" {
	printf 'input' >"$input"
	: >"$expected"
	assert_transfer 2 a
	assert_transfer 2 -k
	assert_transfer 2 -fk a
	assert_transfer 2 -f -f a
	assert_transfer 2 -k -k a
	assert_transfer 2 -fcc a
	assert_transfer 2 -f a -c
	assert_transfer 2 -x a
}

@test "read and write errors return status 2 even after a violation" {
	local actual_status=0
	"$abyte" -k '' 0<&- >"$actual" 2>"$diagnostic" || actual_status=$?
	[ "$actual_status" -eq 2 ]
	[ -s "$diagnostic" ]

	printf 'X' >"$input"
	actual_status=0
	"$abyte" -k X <"$input" 1>&- 2>"$diagnostic" || actual_status=$?
	[ "$actual_status" -eq 2 ]
	[ -s "$diagnostic" ]
}

@test "closed downstream pipe terminates with SIGPIPE" {
	local launcher="$BATS_TEST_TMPDIR/default-sigpipe"

	cc -std=c17 -o "$launcher" "$BATS_TEST_DIRNAME/default-sigpipe.c"
	dd if=/dev/zero of="$input" bs=65536 count=32 2>/dev/null
	run bash -o pipefail -c '"$1" "$2" -k "" <"$3" | true' bash "$launcher" "$abyte" "$input"
	[ "$status" -eq 141 ]
	[ -z "$output" ]
}

@test "closed downstream pipe is a write error when the caller ignores SIGPIPE" {
	dd if=/dev/zero of="$input" bs=65536 count=32 2>/dev/null
	run bash -o pipefail -c 'trap "" PIPE; "$1" -k "" <"$2" 2>"$3" | true' bash "$abyte" "$input" "$diagnostic"
	[ "$status" -eq 2 ]
	[ -s "$diagnostic" ]
}
