#!/usr/bin/env bash
# Configures and builds GDB for wasm32-wasip1, for MIPS targets only, with
# the libraries scripts/deps.sh built, into $OUT/gdb.
#
#   OUT=build GDB_SRC=... ZLIB_WASI=... scripts/gdb.sh
set -euo pipefail
here=$(cd "$(dirname "$0")/.." && pwd)
: "${OUT:?}" "${GDB_SRC:?}"
OUT=$(realpath -m "$OUT")
deps=$OUT/deps
export CC=$here/toolchain/wasi-cc CXX=$here/toolchain/wasi-c++
export AR=$WASI_SDK_PATH/bin/llvm-ar RANLIB=$WASI_SDK_PATH/bin/llvm-ranlib
: "${PYWASI_SUPPORT:?set PYWASI_SUPPORT to toolchain/support in pywasi}"
# The calls wasi-libc leaves out: the stubs in support, and pywasi's sockets
# and terminals, with their host functions in the "gdbwasi" module, which
# the host gives with go.chrisrx.dev/pywasi/wasisock and wasiterm.
inc="-I$here/support/include -I$PYWASI_SUPPORT/include -I$PYWASI_SUPPORT/termios"
export WASI_CC_INCLUDE=$here/support/include/gdbwasi-compat.h
mkdir -p "$OUT/support"
"$here/toolchain/wasi-cc" -O2 $inc -c "$here/support/compat.c" -o "$OUT/support/compat.o"
"$here/toolchain/wasi-cc" -O2 $inc -DWASISOCK_MODULE='"gdbwasi"' -c "$PYWASI_SUPPORT/pywasi_socket.c" -o "$OUT/support/socket.o"
"$here/toolchain/wasi-cc" -O2 $inc -DWASITERM_MODULE='"gdbwasi"' -DWASITERM_NO_PYTHON -c "$PYWASI_SUPPORT/pywasi_term.c" -o "$OUT/support/term.o"
rm -f "$OUT/support/libgdbwasi.a"
"$AR" rcs "$OUT/support/libgdbwasi.a" "$OUT/support/compat.o" "$OUT/support/socket.o" "$OUT/support/term.o"
export CFLAGS="-O2 -g0 $inc" CXXFLAGS="-O2 -g0 $inc"
export LDFLAGS="-L$deps/lib -L$OUT/support -Wl,--wrap=pipe,--wrap=pipe2" LIBS="-lgdbwasi"
if [ -n "${ZLIB_WASI:-}" ]; then
  CFLAGS="$CFLAGS -I$ZLIB_WASI/include" CXXFLAGS="$CXXFLAGS -I$ZLIB_WASI/include" LDFLAGS="$LDFLAGS -L$ZLIB_WASI/lib"
fi
jobs=${JOBS:-$(nproc)}
src=$OUT/src/gdb
if [ ! -d "$src" ]; then
  mkdir -p "$src"
  tar -xf "$GDB_SRC" -C "$src" --strip-components=1
  for p in "$here"/patches/*.patch; do
    patch -d "$src" -p1 < "$p"
  done
fi
mkdir -p "$OUT/gdb"
cd "$OUT/gdb"
if [ ! -f Makefile ]; then
  # libiconv's iconvlist, which configure's test links without libiconv and
  # misses. Without it GDB lists character sets by running iconv -l, which
  # fails here only after fork's retries, 15 seconds of sleeps.
  export ac_cv_func_libiconvlist=yes
  "$src/configure" --host=wasm32-unknown-wasi --build=x86_64-pc-linux-gnu \
    --target=mipsel-elf --prefix=/gdb \
    --disable-gdbserver --disable-sim --disable-tui --disable-nls --disable-werror \
    --disable-threading --disable-source-highlight --disable-shared --enable-static \
    --disable-libctf --disable-binutils --disable-ld --disable-gas --disable-gprof --disable-gprofng --disable-libbacktrace \
    --without-python --without-guile --without-babeltrace --without-intel-pt \
    --without-debuginfod --without-lzma --without-zstd --without-xxhash --without-libunwind-ia64 \
    --with-expat --with-libexpat-prefix="$deps" \
    --with-gmp="$deps" --with-mpfr="$deps" --with-libiconv-prefix="$deps" \
    ${ZLIB_WASI:+--with-system-zlib}
fi
make -j"$jobs" all-gdb "$@"
