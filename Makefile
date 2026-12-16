CFLAGS ?= -Wall -Wextra -pedantic
OPTFLAGS ?= -O2
BATS ?= bats

.PHONY: all test clean

all: abyte

abyte: abyte.c
	$(CC) $(CPPFLAGS) $(OPTFLAGS) $(CFLAGS) -std=c17 $(LDFLAGS) -o $@ abyte.c $(LDLIBS)

test: abyte
	$(BATS) tests/cli.bats

clean:
	$(RM) abyte
