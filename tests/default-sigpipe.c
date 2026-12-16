#define _POSIX_C_SOURCE 200809L

#include <signal.h>
#include <stdio.h>
#include <unistd.h>

int
main(int argc, char **argv)
{
    sigset_t signals;

    if (argc < 2) {
        return 1;
    }
    if (signal(SIGPIPE, SIG_DFL) == SIG_ERR ||
        sigemptyset(&signals) < 0 ||
        sigaddset(&signals, SIGPIPE) < 0 ||
        sigprocmask(SIG_UNBLOCK, &signals, NULL) < 0) {
        perror("configure SIGPIPE");
        return 1;
    }
    execv(argv[1], argv + 1);
    perror("execv");
    return 1;
}
