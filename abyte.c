#define _POSIX_C_SOURCE 200809L

#include <errno.h>
#include <stdbool.h>
#include <stdio.h>
#include <string.h>
#include <unistd.h>

enum { BYTE_COUNT = 256, BUFFER_SIZE = 64 * 1024 };
enum { SUCCESS = 0, VIOLATION = 1, ERROR = 2 };

static int
diagnostic(const char *message)
{
    fprintf(stderr, "abyte: %s\n", message);
    return ERROR;
}

static int
io_error(const char *stream)
{
    fprintf(stderr, "abyte: %s: %s\n", stream, strerror(errno));
    return ERROR;
}

static int
parse_byte(const unsigned char **cursor)
{
    const unsigned char *p = *cursor;
    int value = *p;

    if (value == '\0' || value == '-') {
        return -1;
    }
    ++p;
    if (value == '\\') {
        switch (*p) {
        case '\\':
        case '-': value = *p++; break;
        case 'n': value = 0x0a; ++p; break;
        case 'r': value = 0x0d; ++p; break;
        case 't': value = 0x09; ++p; break;
        default:
            if (*p < '0' || *p > '3') {
                return -1;
            }
            value = 0;
            for (int digit = 0; digit < 3; ++digit) {
                if (*p < '0' || *p > '7') {
                    return -1;
                }
                value = value * 8 + (*p++ - '0');
            }
            break;
        }
    }
    *cursor = p;
    return value;
}

static bool
parse_set(const char *argument, bool prohibited[BYTE_COUNT])
{
    const unsigned char *cursor = (const unsigned char *)argument;

    while (*cursor != '\0') {
        int first = parse_byte(&cursor);
        int last = first;

        if (first < 0) {
            return false;
        }
        if (*cursor == '-') {
            ++cursor;
            last = parse_byte(&cursor);
            if (last < first) {
                return false;
            }
        }
        for (int value = first; value <= last; ++value) {
            prohibited[value] = true;
        }
    }
    return true;
}

static bool
write_all(const unsigned char *buffer, size_t length)
{
    while (length > 0) {
        ssize_t written = write(STDOUT_FILENO, buffer, length);

        if (written < 0 && errno == EINTR) {
            continue;
        } else if (written <= 0) {
            if (written == 0) {
                errno = EIO;
            }
            return false;
        }
        buffer += written;
        length -= (size_t)written;
    }
    return true;
}

static int
transfer(const bool prohibited[BYTE_COUNT], bool fail_fast)
{
    unsigned char buffer[BUFFER_SIZE];
    bool violation = false;

    for (;;) {
        ssize_t count = read(STDIN_FILENO, buffer, sizeof buffer);
        size_t length;

        if (count < 0 && errno == EINTR) {
            continue;
        } else if (count < 0) {
            return io_error("stdin");
        } else if (count == 0) {
            return violation ? VIOLATION : SUCCESS;
        }
        length = (size_t)count;
        if (!violation) {
            size_t index = 0;

            while (index < length && !prohibited[buffer[index]]) {
                ++index;
            }
            violation = index < length;
            if (violation && fail_fast) {
                length = index;
            }
        }
        if (!write_all(buffer, length)) {
            return io_error("stdout");
        }
        if (violation && fail_fast) {
            return VIOLATION;
        }
    }
}

int
main(int argc, char **argv)
{
    bool fail_fast = false;
    bool keep_going = false;
    bool complement = false;
    int index = 1;
    bool prohibited[BYTE_COUNT] = { false };

    for (; index < argc && argv[index][0] == '-' && argv[index][1]; ++index) {
        if (strcmp(argv[index], "--") == 0) {
            ++index;
            break;
        }
        for (const char *option = argv[index] + 1; *option; ++option) {
            bool *seen;

            switch (*option) {
            case 'f': seen = &fail_fast; break;
            case 'k': seen = &keep_going; break;
            case 'c': seen = &complement; break;
            default: return diagnostic("unknown option");
            }
            if (*seen) {
                return diagnostic("duplicate option");
            }
            *seen = true;
        }
    }
    if (fail_fast == keep_going || argc - index != 1) {
        return diagnostic("usage: abyte (-f | -k) [-c] [--] SET");
    }
    if (!parse_set(argv[index], prohibited)) {
        return diagnostic("invalid SET");
    }
    if (complement) {
        for (int value = 0; value < BYTE_COUNT; ++value) {
            prohibited[value] = !prohibited[value];
        }
    }
    return transfer(prohibited, fail_fast);
}
