#!/usr/bin/env bash
# Publishes dist/gdb.wasm (scripts/build.sh) to Cloudflare R2, gzipped, at
# gdb/KEY/gdb.wasm.gz, unless it is there already. KEY is GDB's version and
# the start of the gzipped module's SHA-256, so a key names one build for
# good and a copy never goes stale.
#
# It writes dist/gdb.json, the manifest a host downloads by: the URL, and
# the SHA-256 and size of the gzipped module. yaroze embeds it as
# cmd/yaroze/wasm/gdb.json; MANIFEST names another file to write it to as
# well.
#
#   R2_ENV=~/.config/r2.env MANIFEST=../psxsdk/cmd/yaroze/wasm/gdb.json scripts/release.sh
#
# Uploading needs the R2_ACCOUNT_ID, R2_ACCESS_KEY_ID and R2_SECRET_ACCESS_KEY
# of a key that can write to the bucket, in the environment or in the file
# R2_ENV names. Finding that it is there needs neither. BUCKET and PUBLIC
# name the bucket and its public URL: psxsdk's by default.
set -euo pipefail
here=$(cd "$(dirname "$0")/.." && pwd)
BUCKET=${BUCKET:-psxsdk}
PUBLIC=${PUBLIC:-https://files.yaroze.dev}
VERSION=${VERSION:-17.2}
module=$here/dist/gdb.wasm
[ -f "$module" ] || { echo "release.sh: no $module; run scripts/build.sh" >&2; exit 1; }
(cd "$here/dist" && sha256sum -c --quiet gdb.wasm.sha256)

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
gzip -9 -n -c "$module" > "$work/gdb.wasm.gz"
sum=$(sha256sum "$work/gdb.wasm.gz" | cut -d' ' -f1)
size=$(wc -c < "$work/gdb.wasm.gz")
key=$VERSION-${sum:0:16}
url=$PUBLIC/gdb/$key/gdb.wasm.gz
printf '{"url":"%s","sha256":"%s","size":%d}\n' "$url" "$sum" "$size" > "$here/dist/gdb.json"
if [ -n "${MANIFEST:-}" ]; then
  cp "$here/dist/gdb.json" "$MANIFEST"
fi

# Cloudflare keeps a 404 for hours, so asking for the file itself before it is
# uploaded would have it missing for that long after. A query of its own asks
# without touching what the file's URL has cached.
if curl -fsI "$url?check=$(date +%s)" > /dev/null; then
  echo "release.sh: $key is there already"
  exit 0
fi

if [ -n "${R2_ENV:-}" ]; then
  # shellcheck disable=SC1090
  source "$R2_ENV"
fi
: "${R2_ACCOUNT_ID:?release.sh: set R2_ACCOUNT_ID, R2_ACCESS_KEY_ID and R2_SECRET_ACCESS_KEY, or R2_ENV to a file that does}"
export AWS_ACCESS_KEY_ID=$R2_ACCESS_KEY_ID AWS_SECRET_ACCESS_KEY=$R2_SECRET_ACCESS_KEY AWS_DEFAULT_REGION=auto
# R2 does not take the checksums the command sends by default.
export AWS_REQUEST_CHECKSUM_CALCULATION=when_required AWS_RESPONSE_CHECKSUM_VALIDATION=when_required
aws=(aws)
command -v aws > /dev/null || aws=(nix shell nixpkgs#awscli2 -c aws)
"${aws[@]}" s3 cp "$work/gdb.wasm.gz" "s3://$BUCKET/gdb/$key/gdb.wasm.gz" \
  --endpoint-url "https://$R2_ACCOUNT_ID.r2.cloudflarestorage.com" \
  --cache-control 'public, max-age=31536000, immutable' \
  --content-type application/gzip --no-progress

# Now it is there, the URL itself can be asked for.
curl -fsS "$url" | sha256sum | grep -q "^$sum " || { echo "release.sh: $url does not match what was uploaded" >&2; exit 1; }
echo "release.sh: published $url"
