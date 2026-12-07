#!/usr/bin/env bash
# Build the OneCore (Xray-core + OneRing) plugin binary for Android ABIs.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
OUT_DIR="$REPO_DIR/app/src/main/jniLibs"
BUILD_DIR="$REPO_DIR/.build"
CORE_REPO="${ONECORE_CORE_REPO:-https://github.com/XTLS/Xray-core.git}"
CORE_REF="${ONECORE_CORE_REF:-919d0ae8eb54b1f4728ce68bef629840b570bb6b}"
PATCH_FILE="$REPO_DIR/patches/onering.patch"
API_LEVEL="${ANDROID_MIN_API:-24}"

NDK="${ANDROID_NDK_LATEST_HOME:-}"
if [ -z "$NDK" ]; then
    for candidate in "${ANDROID_NDK_HOME:-}" "${ANDROID_HOME:-}/ndk/"*; do
        if [ -n "$candidate" ] && [ -d "$candidate" ]; then
            NDK="$candidate"
        fi
    done
fi
if [ -z "$NDK" ] || [ ! -d "$NDK" ]; then
    echo "error: Android NDK not found (set ANDROID_NDK_LATEST_HOME)" >&2
    exit 1
fi

HOST_TAG=""
for candidate in linux-x86_64 darwin-arm64 darwin-x86_64; do
    if [ -d "$NDK/toolchains/llvm/prebuilt/$candidate/bin" ]; then
        HOST_TAG="$candidate"
        break
    fi
done
if [ -z "$HOST_TAG" ]; then
    echo "error: NDK LLVM toolchain not found under $NDK" >&2
    exit 1
fi
TOOLCHAIN="$NDK/toolchains/llvm/prebuilt/$HOST_TAG/bin"

mkdir -p "$BUILD_DIR"
if [ -n "${ONECORE_CORE_SRC:-}" ]; then
    SRC="$ONECORE_CORE_SRC"
else
    SRC="$BUILD_DIR/Xray-core"
    rm -rf "$SRC"
    if ! git clone --depth 1 --branch "$CORE_REF" "$CORE_REPO" "$SRC" 2>/dev/null; then
        git clone --filter=blob:none "$CORE_REPO" "$SRC"
        git -C "$SRC" fetch --depth 1 origin "$CORE_REF"
        git -C "$SRC" checkout --force FETCH_HEAD
    fi
fi
pushd "$SRC" >/dev/null

if [ -f "$PATCH_FILE" ] && ! grep -q "func parseOnering" transport/internet/websocket/dialer.go; then
    echo ">> applying OneRing patch"
    git apply --check "$PATCH_FILE"
    git apply "$PATCH_FILE"
fi

export GOTOOLCHAIN=auto
go mod download

VER="$(grep -E 'Version_[xyz] +byte' core/core.go | sed -E 's/.*= *([0-9]+).*/\1/' | paste -sd. -)"
COMMIT_SHORT="$(git rev-parse --short=7 HEAD 2>/dev/null || echo local)"
VERSION_NAME="${VER}-onering"
VERSION_CODE="$(echo "$VER" | awk -F. '{printf "%d%02d%02d", $1, $2, $3}')"
if [ -z "$VERSION_CODE" ]; then VERSION_CODE=0; fi
cat > "$BUILD_DIR/version.env" <<ENV
ONECORE_VERSION_NAME=$VERSION_NAME
ONECORE_VERSION_CODE=$VERSION_CODE
ONECORE_CORE_COMMIT=$COMMIT_SHORT
ENV

LDFLAGS="-X github.com/xtls/xray-core/core.build=OneCore-${COMMIT_SHORT} -s -w -buildid= -checklinkname=0"

build_abi() {
    local abi="$1" goarch="$2" goarm="$3" cc="$4"
    local out="$OUT_DIR/$abi/libxray.so"
    mkdir -p "$OUT_DIR/$abi"
    echo ">> building $abi"
    if [ -n "$goarm" ]; then
        GOOS=android GOARCH="$goarch" GOARM="$goarm" CGO_ENABLED=1 CC="$cc" \
            go build -trimpath -buildvcs=false -ldflags="$LDFLAGS" -o "$out" ./main
    else
        GOOS=android GOARCH="$goarch" CGO_ENABLED=1 CC="$cc" \
            go build -trimpath -buildvcs=false -ldflags="$LDFLAGS" -o "$out" ./main
    fi
    chmod 755 "$out"
}

build_abi "arm64-v8a"   "arm64" ""  "$TOOLCHAIN/aarch64-linux-android${API_LEVEL}-clang" &
P1=$!
build_abi "armeabi-v7a" "arm"   "7" "$TOOLCHAIN/armv7a-linux-androideabi${API_LEVEL}-clang" &
P2=$!
build_abi "x86"         "386"   ""  "$TOOLCHAIN/i686-linux-android${API_LEVEL}-clang" &
P3=$!
build_abi "x86_64"      "amd64" ""  "$TOOLCHAIN/x86_64-linux-android${API_LEVEL}-clang" &
P4=$!

FAILED=0
for pid in "$P1" "$P2" "$P3" "$P4"; do
    wait "$pid" || FAILED=1
done
popd >/dev/null
if [ "$FAILED" != "0" ]; then
    echo "error: one or more ABI builds failed" >&2
    exit 1
fi
ls -lh "$OUT_DIR"/*/libxray.so
