#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
export PATH="/Users/artsiom/.cargo/bin:$PATH"
export CARGO_TARGET_DIR="$ROOT/pariapp/target"

cd "$ROOT/pariapp"
cargo run -p pariapp_mint

# Build universal macOS dylib (arm64 + x86_64)
rustup target add aarch64-apple-darwin x86_64-apple-darwin >/dev/null 2>&1 || true
cargo build --release -p pariapp --target aarch64-apple-darwin
cargo build --release -p pariapp --target x86_64-apple-darwin
mkdir -p "$ROOT/macos/Runner"
lipo -create \
  "$CARGO_TARGET_DIR/aarch64-apple-darwin/release/libpariapp.dylib" \
  "$CARGO_TARGET_DIR/x86_64-apple-darwin/release/libpariapp.dylib" \
  -output "$ROOT/macos/Runner/libpariapp.dylib"
cp "$ROOT/macos/Runner/libpariapp.dylib" "$ROOT/libpariapp.dylib"

# Build Android JNI libs via NDK clang
NDK_BIN="/Users/artsiom/Library/Android/sdk/ndk/28.2.13676358/toolchains/llvm/prebuilt/darwin-x86_64/bin"
if [ -d "$NDK_BIN" ]; then
  export CC_aarch64_linux_android="$NDK_BIN/aarch64-linux-android26-clang"
  export AR_aarch64_linux_android="$NDK_BIN/llvm-ar"
  export CARGO_TARGET_AARCH64_LINUX_ANDROID_LINKER="$NDK_BIN/aarch64-linux-android26-clang"

  export CC_armv7_linux_androideabi="$NDK_BIN/armv7a-linux-androideabi26-clang"
  export AR_armv7_linux_androideabi="$NDK_BIN/llvm-ar"
  export CARGO_TARGET_ARMV7_LINUX_ANDROIDEABI_LINKER="$NDK_BIN/armv7a-linux-androideabi26-clang"

  export CC_x86_64_linux_android="$NDK_BIN/x86_64-linux-android26-clang"
  export AR_x86_64_linux_android="$NDK_BIN/llvm-ar"
  export CARGO_TARGET_X86_64_LINUX_ANDROID_LINKER="$NDK_BIN/x86_64-linux-android26-clang"

  cargo build --release -p pariapp --target aarch64-linux-android
  cargo build --release -p pariapp --target armv7-linux-androideabi
  cargo build --release -p pariapp --target x86_64-linux-android

  JNI_DIR="$ROOT/android/app/src/main/jniLibs"
  mkdir -p "$JNI_DIR/arm64-v8a" "$JNI_DIR/armeabi-v7a" "$JNI_DIR/x86_64"
  cp "$CARGO_TARGET_DIR/aarch64-linux-android/release/libpariapp.so" "$JNI_DIR/arm64-v8a/libpariapp.so"
  cp "$CARGO_TARGET_DIR/armv7-linux-androideabi/release/libpariapp.so" "$JNI_DIR/armeabi-v7a/libpariapp.so"
  cp "$CARGO_TARGET_DIR/x86_64-linux-android/release/libpariapp.so" "$JNI_DIR/x86_64/libpariapp.so"
  echo "Android .so libraries built and copied to $JNI_DIR"
fi
