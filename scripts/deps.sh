#!/usr/bin/env bash
# Builds GDB's libraries for wasm32-wasip1 into $OUT/deps: GMP and MPFR,
# which GDB requires, expat, for target descriptions, and libiconv, for
# character sets (wasi-libc has no iconv). zlib comes from pywasi
# ($ZLIB_WASI).
#
#   OUT=build GMP_SRC=... MPFR_SRC=... EXPAT_SRC=... ICONV_SRC=... scripts/deps.sh
set -euo pipefail
here=$(cd "$(dirname "$0")/.." && pwd)
: "${OUT:?}" "${GMP_SRC:?}" "${MPFR_SRC:?}" "${EXPAT_SRC:?}" "${ICONV_SRC:?}"
OUT=$(realpath -m "$OUT")
prefix=$OUT/deps
export CC=$here/toolchain/wasi-cc CXX=$here/toolchain/wasi-c++
export AR=$WASI_SDK_PATH/bin/llvm-ar RANLIB=$WASI_SDK_PATH/bin/llvm-ranlib
export CFLAGS="-O2" CXXFLAGS="-O2"
host=wasm32-unknown-wasi
build=$("$here/scripts/config.guess" 2>/dev/null || echo x86_64-pc-linux-gnu)
jobs=${JOBS:-$(nproc)}

unpack() {
  rm -rf "$OUT/src/$1" && mkdir -p "$OUT/src/$1"
  tar -xf "$2" -C "$OUT/src/$1" --strip-components=1
}

if [ ! -f "$prefix/lib/libgmp.a" ]; then
  unpack gmp "$GMP_SRC"
  (cd "$OUT/src/gmp" && ./configure --host=wasm32-unknown-none --build="$build" --prefix="$prefix" \
     --disable-assembly --disable-shared --enable-static --disable-cxx \
   && make -j"$jobs" && make install)
fi
if [ ! -f "$prefix/lib/libmpfr.a" ]; then
  unpack mpfr "$MPFR_SRC"
  (cd "$OUT/src/mpfr" && ./configure --host="$host" --build="$build" --prefix="$prefix" \
     --with-gmp="$prefix" --disable-shared --enable-static --disable-thread-safe \
   && make -j"$jobs" && make install)
fi
if [ ! -f "$prefix/lib/libexpat.a" ]; then
  unpack expat "$EXPAT_SRC"
  (cd "$OUT/src/expat" && ./configure --host="$host" --build="$build" --prefix="$prefix" \
     --disable-shared --enable-static --without-docbook --without-examples --without-tests --without-xmlwf \
   && make -j"$jobs" && make install)
fi
if [ ! -f "$prefix/lib/libiconv.a" ]; then
  unpack iconv "$ICONV_SRC"
  (cd "$OUT/src/iconv" && ./configure --host="$host" --build="$build" --prefix="$prefix" \
     --disable-shared --enable-static --disable-nls \
   && make lib/localcharset.h && make -C lib -j"$jobs" && make -C lib install && mkdir -p "$prefix/include" && cp include/iconv.h.inst "$prefix/include/iconv.h")
fi
echo "deps in $prefix"
