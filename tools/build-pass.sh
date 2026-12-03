#!/bin/sh
# Builds the pass service (Rust, static musl) for one target.
#   tools/build-pass.sh aarch64   -> sailfish/prebuilt/aarch64/railplanner-pass
#   tools/build-pass.sh meego     -> build/meego/railplanner-pass
#   tools/build-pass.sh pc        -> build/pc/railplanner-pass
set -e
cd "$(dirname "$0")/.."
. tools/rust.env
[ -x "$CARGO_HOME/bin/cargo" ] && [ -d /tmp/rust/aarch64-linux-musl-cross ] || { sh tools/toolchain.sh; . tools/rust.env; }
case "$1" in
    meego)   T=armv7-unknown-linux-musleabi; OUT=build/meego ;;
    aarch64) T=aarch64-unknown-linux-musl;   OUT=sailfish/prebuilt/aarch64 ;;
    pc)      T="";                           OUT=build/pc ;;
    *) echo "target: meego | aarch64 | pc" >&2; exit 2 ;;
esac
mkdir -p "$OUT"
if [ -n "$T" ]; then
    cargo build --release --target "$T" --manifest-path pass/Cargo.toml
    cp "$CARGO_TARGET_DIR/$T/release/railplanner-pass" "$OUT/"
else
    cargo build --release --manifest-path pass/Cargo.toml
    cp "$CARGO_TARGET_DIR/release/railplanner-pass" "$OUT/"
fi
echo "== $OUT/railplanner-pass"
