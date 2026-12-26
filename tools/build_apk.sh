#!/usr/bin/env bash
set -euo pipefail

# PHYSICS ARENA — Reproducible Signed Android ARM64-v8a Release APK Builder
PROJECT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
BUILD_DIR="$PROJECT_DIR/build"
KEYSTORE="$PROJECT_DIR/android/release.keystore"
KEY_ALIAS="${KEY_ALIAS:-physicsarena}"
KEY_PASS="${KEY_PASS:-PhysicsArena2026!}"
GODOT_BIN="${GODOT_BIN:-godot4}"

mkdir -p "$BUILD_DIR" "$PROJECT_DIR/android"

if ! command -v "$GODOT_BIN" >/dev/null 2>&1; then
  if command -v godot >/dev/null 2>&1; then
    GODOT_BIN="godot"
  else
    echo "ERROR: Godot 4.3 binary not found."
    exit 1
  fi
fi

if [ ! -f "$KEYSTORE" ]; then
  echo "Generating release keystore at $KEYSTORE ..."
  keytool -genkeypair -v \
    -keystore "$KEYSTORE" \
    -alias "$KEY_ALIAS" \
    -keyalg RSA -keysize 2048 -validity 10000 \
    -storepass "$KEY_PASS" -keypass "$KEY_PASS" \
    -dname "CN=Physics Arena Studio, OU=Games, O=Physics Arena, L=Global, S=NA, C=US"
fi

echo "Importing project resources..."
"$GODOT_BIN" --headless --path "$PROJECT_DIR" --import

echo "Exporting signed ARM64-v8a release APK..."
GODOT_ANDROID_KEYSTORE_RELEASE_PATH="$KEYSTORE" \
GODOT_ANDROID_KEYSTORE_RELEASE_USER="$KEY_ALIAS" \
GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD="$KEY_PASS" \
"$GODOT_BIN" --headless --path "$PROJECT_DIR" \
  --export-release "Android" "$BUILD_DIR/PHYSICS_ARENA.apk"

echo "Built APK: $BUILD_DIR/PHYSICS_ARENA.apk"
if command -v apksigner >/dev/null 2>&1; then
  apksigner verify --verbose "$BUILD_DIR/PHYSICS_ARENA.apk"
fi
if command -v unzip >/dev/null 2>&1; then
  echo "Architectures inside APK:"
  unzip -l "$BUILD_DIR/PHYSICS_ARENA.apk" | grep "lib/" || true
fi
