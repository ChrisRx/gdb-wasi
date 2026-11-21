# gdb-wasi

GDB for WebAssembly (wasm32-wasip1), for debugging MIPS programs on a remote
target, such as a PlayStation or its emulator through `yaroze debug`. It is
GDB 17 configured with `--target=mipsel-elf`, run by a host such as wazero.

## Building

```sh
PYWASI=../pywasi scripts/build.sh
```

The build uses [pywasi](https://github.com/ChrisRx/pywasi)'s wasi-sdk and
zlib, and its C shims for sockets and terminals. It writes
`dist/gdb.wasm` and its SHA-256 to `dist/gdb.wasm.sha256`.

- `scripts/deps.sh` builds GMP, MPFR, expat and libiconv.
- `scripts/gdb.sh` builds GDB.
- `scripts/release.sh` publishes `dist/gdb.wasm` to Cloudflare R2, gzipped,
  and writes `dist/gdb.json`, the manifest a host downloads by (yaroze
  embeds it as `cmd/yaroze/wasm/gdb.json`).
- `toolchain/wasi-cc` is the compiler: wasi-sdk's clang, with exceptions and
  setjmp/longjmp as WebAssembly exception handling.
- `support/` covers what wasi-libc leaves out:
  - processes, users, signals and limits fail as a system without them
    would;
  - `pipe` and `pipe2` are socket pairs, which GDB's event loop needs.

## Running

The module imports WASI preview 1 and a host module, `gdbwasi`. It needs
WebAssembly exception handling (`experimental.CoreFeaturesExceptionHandling`
in wazero). The host module has these functions:

- `sock_*` for sockets, from the Go package `go.chrisrx.dev/pywasi/wasisock`
  (`wasisock.Export`);
- `term_*` for terminal modes and size, from `go.chrisrx.dev/pywasi/wasiterm`
  (`wasiterm.Export`, with the run's context from `wasiterm.With`).

`cmd/gdbwasi` is a host to test a build with. It mounts the host's root at
`/`, and the guest's working directory is `/`, so paths given to GDB are
absolute:

```sh
go run ./cmd/gdbwasi dist/gdb.wasm -ex 'target remote localhost:1234' /abs/path/program.elf
```

## Limits

- **No Python, Guile or TUI.**
- **No DAP:** `gdb -i=dap` needs threads, which wasm32-wasip1 doesn't have.
- **No processes:**
  - GDB can't run programs itself; it debugs remote targets only.
  - `shell`, `pipe` and `!` fail, after libiberty's fork retries (about 15
    seconds).

## License

GDB is free software under the GNU General Public License, version 3 or
later; see `COPYING`. This repository's build scripts and support code are
under the same license.
