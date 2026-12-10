#!/usr/bin/env bash
set -euo pipefail

BUILD_DIR="${1:?usage: package_ios_smoke.sh <build-dir> <output-dir>}"
OUT_DIR="${2:?usage: package_ios_smoke.sh <build-dir> <output-dir>}"
APP="$BUILD_DIR/FNVRecompSmoke.app"
PAYLOAD="$OUT_DIR/Payload"

if [[ ! -d "$APP" ]]; then
    echo "Missing iOS app bundle: $APP" >&2
    exit 2
fi

rm -rf "$OUT_DIR"
mkdir -p "$PAYLOAD"
ditto "$APP" "$PAYLOAD/FNVRecompSmoke.app"
(
    cd "$OUT_DIR"
    /usr/bin/zip -qry FNV-iOS-Smoke.ipa Payload
)
echo "Created $OUT_DIR/FNV-iOS-Smoke.ipa"
