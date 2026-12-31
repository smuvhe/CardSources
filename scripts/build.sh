#!/usr/bin/env bash
# Build CardSources.dylib (arm64, iOS 16+) with the iOS SDK from Xcode.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OUT="$ROOT/build"
MODULE="CardSources"
TARGET="arm64-apple-ios16.0"
SWIFT_LANG="5"

SDK="$(xcrun --sdk iphoneos --show-sdk-path)"
echo "== Toolchain =="
xcodebuild -version || true
swift --version || true
echo "iOS SDK: $SDK"

rm -rf "$OUT"
mkdir -p "$OUT"

echo "== 1/3 Swift -> object + ObjC header =="
xcrun --sdk iphoneos swiftc -c -wmo -parse-as-library \
  -target "$TARGET" -sdk "$SDK" -swift-version "$SWIFT_LANG" \
  -module-name "$MODULE" \
  -emit-objc-header -emit-objc-header-path "$OUT/$MODULE-Swift.h" \
  -o "$OUT/Swift.o" \
  "$ROOT"/Sources/*.swift

echo "== 2/3 Objective-C entry -> object =="
xcrun --sdk iphoneos clang -c -target "$TARGET" -isysroot "$SDK" \
  -fobjc-arc -fmodules -I "$OUT" \
  "$ROOT/Sources/Entry.m" -o "$OUT/Entry.o"

echo "== 3/3 Link $MODULE.dylib =="
xcrun --sdk iphoneos swiftc -emit-library \
  -target "$TARGET" -sdk "$SDK" -module-name "$MODULE" \
  "$OUT/Swift.o" "$OUT/Entry.o" \
  -o "$OUT/$MODULE.dylib" \
  -framework SwiftUI -framework UIKit -framework Foundation \
  -framework Combine -framework CryptoKit -lobjc \
  -Xlinker -install_name -Xlinker "@rpath/$MODULE.dylib"

echo "== Done =="
ls -lh "$OUT/$MODULE.dylib"
file "$OUT/$MODULE.dylib" 2>/dev/null || true
