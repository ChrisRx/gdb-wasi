#!/usr/bin/env bash
# Builds dist/gdb.wasm from scratch: fetches the sources and pywasi's
# wasi-sdk and zlib with Nix, builds the libraries (deps.sh) and GDB
# (gdb.sh), and writes the module and its SHA-256.
#
#   PYWASI=../pywasi scripts/build.sh
set -euo pipefail
here=$(cd "$(dirname "$0")/.." && pwd)
pywasi=$(realpath "${PYWASI:-$here/../pywasi}")
src() { nix build --no-link --print-out-paths "nixpkgs#$1.src"; }

export OUT=${OUT:-$here/build}
export WASI_SDK_PATH=$(nix build --no-link --print-out-paths "$pywasi#wasi-sdk")
export ZLIB_WASI=$(nix build --no-link --print-out-paths "$pywasi#zlib-wasi")
export PYWASI_SUPPORT=$pywasi/toolchain/support
export GDB_SRC=$(src gdb) GMP_SRC=$(src gmp) MPFR_SRC=$(src mpfr) EXPAT_SRC=$(src expat) ICONV_SRC=$(src libiconvReal)

tools=(nixpkgs#gnumake nixpkgs#m4 nixpkgs#bison nixpkgs#flex nixpkgs#texinfo nixpkgs#perl)
nix shell "${tools[@]}" -c "$here/scripts/deps.sh"
nix shell "${tools[@]}" -c "$here/scripts/gdb.sh" -O

mkdir -p "$here/dist"
"$WASI_SDK_PATH/bin/llvm-strip" --strip-debug -o "$here/dist/gdb.wasm" "$OUT/gdb/gdb/gdb"
(cd "$here/dist" && sha256sum gdb.wasm > gdb.wasm.sha256)
cat "$here/dist/gdb.wasm.sha256"
