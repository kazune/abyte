# abyte

`abyte` checks a byte stream for prohibited bytes while forwarding the input from stdin to stdout.
Use it in a Unix pipeline to stop at the first prohibited byte or to forward the full stream and report the result at EOF.

## Build

Build on a POSIX system with `make` and a C17 compiler.

```sh
make
./abyte --version
```

## Usage

```text
abyte (-f | -k) [-c] [--] SET
abyte --help
abyte --version
```

- `-f` forwards bytes up to the first prohibited byte and exits with status `1`.
- `-k` forwards every byte and returns status `1` at EOF if the input contained a prohibited byte.
- `-c` inverts the set so that only the bytes in `SET` are allowed.

Choose exactly one of `-f` and `-k`.
Place options before `SET`, optionally grouping them as in `-fc`.
Each option may appear once, and `--` ends option parsing.

Quote `SET` to preserve its backslashes when passing it through the shell.
A set can contain literal bytes, inclusive ranges such as `a-z`, and escapes such as `\000` for NUL, `\n` for LF, and `\-` for a literal hyphen.
See [DESIGN.md](DESIGN.md) for the full set grammar and signal behavior.

## Examples

Stop at the first NUL byte, writing only `ABC` and returning status `1`.

```sh
printf 'ABC\000DEF' | ./abyte -f '\000'
```

Check for CR while copying the entire file to stdout.
If the input contains CR, the command returns status `1` after the copy.

```sh
./abyte -k '\r' < input.txt
```

Allow only printable ASCII bytes and LF.

```sh
printf 'hello\n' | ./abyte -fc '\040-\176\n'
```

## Exit status

| Status | Meaning |
| --- | --- |
| `0` | The check passed, or help or version output succeeded. |
| `1` | The input contained a prohibited byte. |
| `2` | An argument, set syntax, or I/O error occurred. |

A prohibited byte is reported through the exit status.
Argument, syntax, and I/O errors produce a diagnostic on stderr.

## Tests and lint

Run the CLI tests with Bats and check the test file with ShellCheck.

```sh
make test
make lint
```
