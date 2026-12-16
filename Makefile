CFLAGS ?= -Wall -Wextra -pedantic
OPTFLAGS ?= -O2
BATS ?= bats
SHELLCHECK ?= shellcheck

.PHONY: all test lint clean

all: abyte

abyte: abyte.c
	$(CC) $(CPPFLAGS) $(OPTFLAGS) $(CFLAGS) -std=c17 $(LDFLAGS) -o $@ abyte.c $(LDLIBS)

test: abyte
	$(BATS) tests/cli.bats

lint:
	$(SHELLCHECK) tests/cli.bats

clean:
	$(RM) abyte
