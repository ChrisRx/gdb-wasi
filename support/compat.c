/* The calls support/include/gdbwasi-compat.h declares, for a GDB in
 * wasm32-wasip1: no processes, no users, no limits. Each fails as a system
 * without the facility would. */
#include <errno.h>
#include <stdarg.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <signal.h>
#include <pwd.h>
#include "gdbwasi-compat.h"

#define NOSYS(type, call) type call { errno = ENOSYS; return (type)-1; }

NOSYS(pid_t, fork(void))
NOSYS(pid_t, vfork(void))
NOSYS(int, execv(const char *path, char *const argv[]))
NOSYS(int, execvp(const char *file, char *const argv[]))
NOSYS(int, execve(const char *path, char *const argv[], char *const envp[]))
int execl(const char *path, const char *arg, ...) { errno = ENOSYS; return -1; }
int execlp(const char *file, const char *arg, ...) { errno = ENOSYS; return -1; }
pid_t wait(int *status) { errno = ECHILD; return -1; }
pid_t waitpid(pid_t pid, int *status, int options) { errno = ECHILD; return -1; }
NOSYS(int, kill(pid_t pid, int sig))
NOSYS(int, killpg(pid_t pgrp, int sig))
NOSYS(int, dup(int fd))
NOSYS(int, dup2(int oldfd, int newfd))
NOSYS(pid_t, setsid(void))
NOSYS(int, setpgid(pid_t pid, pid_t pgid))
NOSYS(pid_t, tcgetpgrp(int fd))
NOSYS(int, tcsetpgrp(int fd, pid_t pgrp))
NOSYS(int, sigsuspend(const void *mask))
pid_t getppid(void) { return 1; }
pid_t getpgrp(void) { return getpid(); }
uid_t getuid(void) { return 0; }
uid_t geteuid(void) { return 0; }
gid_t getgid(void) { return 0; }
gid_t getegid(void) { return 0; }
unsigned alarm(unsigned seconds) { return 0; }
char *ttyname(int fd) { errno = ENOSYS; return NULL; }

/* mktemp: a name from a counter, which only this process makes. */
char *mktemp(char *tmpl) {
	static unsigned n;
	size_t len = strlen(tmpl);
	if (len < 6 || strcmp(tmpl + len - 6, "XXXXXX") != 0) {
		errno = EINVAL;
		tmpl[0] = 0;
		return tmpl;
	}
	unsigned v = ++n;
	for (int i = 0; i < 6; i++, v /= 36)
		tmpl[len - 1 - i] = "0123456789abcdefghijklmnopqrstuvwxyz"[v % 36];
	return tmpl;
}

struct passwd *getpwuid(uid_t uid) { return NULL; }
struct passwd *getpwnam(const char *name) { return NULL; }
void setpwent(void) {}
void endpwent(void) {}
struct passwd *getpwent(void) { return NULL; }

/* Limits: as many descriptors as WASI gives, and no limit on the rest. */
int getrlimit(int resource, struct rlimit *rlim) {
	rlim->rlim_cur = rlim->rlim_max = resource == RLIMIT_NOFILE ? 1024 : RLIM_INFINITY;
	return 0;
}
int setrlimit(int resource, const struct rlimit *rlim) { return 0; }

/* Signal masks: no signals arrive, so the mask is always empty. */
int sigprocmask(int how, const void *set, void *old) {
	if (old)
		memset(old, 0, sizeof(sigset_t));
	return 0;
}

mode_t umask(mode_t mask) { return 022; }
int sigemptyset(void *set) { memset(set, 0, sizeof(sigset_t)); return 0; }
int sigfillset(void *set) { memset(set, 0xff, sizeof(sigset_t)); return 0; }
int sigaddset(void *set, int sig) { return 0; }
int sigdelset(void *set, int sig) { return 0; }
int sigismember(const void *set, int sig) { return 0; }
int sigpending(void *set) { return sigemptyset(set); }
int sigwait(const void *set, int *sig) { return ENOSYS; }

FILE *popen(const char *command, const char *mode) { errno = ENOSYS; return NULL; }
int pclose(FILE *f) { errno = ECHILD; return -1; }

int system(const char *command) { return command ? -1 : 0; }
char *getlogin(void) { errno = ENOSYS; return NULL; }

/* Readline's input.c uses its original signal mask wherever pselect is,
 * but signals.c defines it only with POSIX signals, which configure finds
 * missing here. */
sigset_t _rl_orig_sigset;

/* pipe and pipe2: wasi-libc's fail, and GDB's event loop needs one, so
 * links wrap them (-Wl,--wrap=pipe,--wrap=pipe2) with a socket pair from
 * the host (pywasi's shim). There is no exec to close descriptors on. */
#include <fcntl.h>
#include <sys/socket.h>
int __wrap_pipe(int fds[2]) {
	return socketpair(AF_UNIX, SOCK_STREAM, 0, fds);
}
int __wrap_pipe2(int fds[2], int flags) {
	int type = SOCK_STREAM;
	if (flags & O_NONBLOCK)
		type |= SOCK_NONBLOCK;
	return socketpair(AF_UNIX, type, 0, fds);
}
