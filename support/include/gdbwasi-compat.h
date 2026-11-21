/* What wasi-libc leaves out that GDB's sources call, declared for every
 * file (-include): processes, users, resource limits and the like, which a
 * GDB debugging a remote target never needs. support/compat.c implements
 * them to fail with ENOSYS, or with what an empty system would answer. */
#ifndef GDBWASI_COMPAT_H
#define GDBWASI_COMPAT_H

/* The types from wasi-libc's own definitions, not <sys/types.h>: through
 * it, gnulib's <sys/select.h> would come before GDB's config.h. */
#define __NEED_pid_t
#define __NEED_uid_t
#define __NEED_gid_t
#define __NEED_mode_t
#define __NEED_FILE
#define __NEED_sigset_t
#include <bits/alltypes.h>

#ifdef __cplusplus
extern "C" {
#endif

pid_t fork(void);
pid_t vfork(void);
int execv(const char *path, char *const argv[]);
int execvp(const char *file, char *const argv[]);
int execve(const char *path, char *const argv[], char *const envp[]);
int execl(const char *path, const char *arg, ...);
int execlp(const char *file, const char *arg, ...);
pid_t wait(int *status);
pid_t waitpid(pid_t pid, int *status, int options);
int kill(pid_t pid, int sig);
int killpg(pid_t pgrp, int sig);
char *mktemp(char *tmpl);
int pipe(int fds[2]);
int dup(int fd);
int dup2(int oldfd, int newfd);
pid_t getppid(void);
pid_t getpgrp(void);
pid_t setsid(void);
int setpgid(pid_t pid, pid_t pgid);
pid_t tcgetpgrp(int fd);
int tcsetpgrp(int fd, pid_t pgrp);
uid_t getuid(void);
uid_t geteuid(void);
gid_t getgid(void);
gid_t getegid(void);
unsigned alarm(unsigned seconds);
int sigsuspend(const void *mask);
char *ttyname(int fd);

typedef unsigned long long rlim_t;
struct rlimit {
	rlim_t rlim_cur;
	rlim_t rlim_max;
};
#ifndef RLIMIT_NOFILE
#define RLIMIT_STACK 3
#define RLIMIT_CORE 4
#define RLIMIT_NOFILE 7
#define RLIM_INFINITY (~0ULL)
#endif
int getrlimit(int resource, struct rlimit *rlim);
int setrlimit(int resource, const struct rlimit *rlim);

/* Signal masks: wasi-libc's emulated signals have none. */
#define SIG_BLOCK 0
#define SIG_UNBLOCK 1
#define SIG_SETMASK 2

int sigprocmask(int how, const void *set, void *old);
int sigemptyset(void *set);
int sigfillset(void *set);
int sigaddset(void *set, int sig);
int sigdelset(void *set, int sig);
int sigismember(const void *set, int sig);
int sigpending(void *set);
int sigwait(const void *set, int *sig);

/* Shell commands, which need processes. */
FILE *popen(const char *command, const char *mode);
int pclose(FILE *f);
int system(const char *command);
char *getlogin(void);

/* wasi-libc declares sigsetjmp and siglongjmp but has only setjmp and
 * longjmp, which LLVM turns into exceptions (-wasm-enable-sjlj). With no
 * signal mask to save, they are the same. */
#include <setjmp.h>
#define sigsetjmp(env, savemask) setjmp(env)
#define siglongjmp(env, val) longjmp(env, val)

/* No file creation mask in WASI. */
mode_t umask(mode_t mask);

/* Setting a terminal's window size, which only the host could. */
#define TIOCSWINSZ 0x5414

/* Unix domain sockets, which GDB's in-process agent asks for and the host
 * refuses. */
#ifndef PF_UNIX
#define PF_UNIX 1
#endif
#ifndef P_tmpdir
#define P_tmpdir "/tmp"
#endif

#ifndef WNOHANG
#define WNOHANG 1
#endif
#ifndef WIFEXITED
#define WIFEXITED(s) (((s) & 0x7f) == 0)
#define WEXITSTATUS(s) (((s) >> 8) & 0xff)
#define WIFSIGNALED(s) (((s) & 0x7f) != 0 && ((s) & 0x7f) != 0x7f)
#define WTERMSIG(s) ((s) & 0x7f)
#define WIFSTOPPED(s) (((s) & 0xff) == 0x7f)
#define WSTOPSIG(s) (((s) >> 8) & 0xff)
#endif

#ifdef __cplusplus
}
#endif

#endif
