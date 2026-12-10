#!/usr/bin/env bash
set -euo pipefail

# Hardened obfuscated release builds (strips Dart symbols to deter reverse engineering).
# Usage: ./build_release.sh [apk|appbundle|ios|macos|web] [user|vendor|admin|all]

PLATFORM="${1:-apk}"
TARGET="${2:-all}"

case "$TARGET" in
  user)   ENTRY="lib/main_user.dart" ;;
  vendor) ENTRY="lib/main_vendor.dart" ;;
  admin)  ENTRY="lib/main_admin.dart" ;;
  all)    ENTRY="lib/main.dart" ;;
  *)
    echo "Unknown target: $TARGET (use user|vendor|admin|all)"
    exit 1
    ;;
esac

if [ "$PLATFORM" = "web" ]; then
  flutter build web -t "$ENTRY" --release --no-source-maps-in-release 2>/dev/null || flutter build web -t "$ENTRY" --release
else
  flutter build "$PLATFORM" -t "$ENTRY" --release --obfuscate --split-debug-info="build/symbols/$TARGET"
fi
