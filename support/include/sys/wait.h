/* <sys/wait.h> for wasm32-wasip1, which has no processes to wait for: the
 * declarations are in gdbwasi-compat.h, every compile's first include. */
#ifndef GDBWASI_SYS_WAIT_H
#define GDBWASI_SYS_WAIT_H
#include "gdbwasi-compat.h"
#endif
