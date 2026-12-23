#!/bin/bash
# Night Off. © 2026 Karat. All rights reserved. See LICENSE.md.
# Builds "Night Off.app" and installs it to /Applications.
#
#   Scripts/build.sh                build, sign and install to /Applications
#   Scripts/build.sh --no-install   build into ./build only
#   Scripts/build.sh --run          also open the installed app
#
# Works with the Command Line Tools alone: compiles the Swift sources directly into a universal
# (Apple silicon + Intel) binary and puts the bundle together by hand. The version is in the file VERSION.
set -euo pipefail

cd "$(dirname "$0")/.."
ROOT="$(pwd)"
APP_NAME="Night Off"
MIN_MACOS="14.2"
BUILD_DIR="$ROOT/build"
APP="$BUILD_DIR/$APP_NAME.app"
INSTALLED="/Applications/$APP_NAME.app"
TIMER="$HOME/Library/Application Support/$APP_NAME/Timer.json"
LSREGISTER="/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister"
INSTALL=1
RUN=0
for arg in "$@"; do
  case "$arg" in
    --no-install) INSTALL=0 ;;
    --run) RUN=1 ;;
    *) echo "unknown option: $arg"; exit 2 ;;
  esac
done

running() { pgrep -f "^$INSTALLED/Contents/MacOS/" || true; }
if [ "$INSTALL" = 1 ] && [ -n "$(running)" ] && [ -f "$TIMER" ]; then
  echo "A timer is running in Night Off. Install after it is done."
  exit 1
fi

SDK="$(xcrun --sdk macosx --show-sdk-path)"
echo "==> Compiling (SDK: $(basename "$SDK"))"
rm -rf "$BUILD_DIR/obj" "$APP"
SOURCES=()
while IFS= read -r -d '' f; do SOURCES+=("$f"); done < <(find "$ROOT/Sources/NightOff" -name '*.swift' -print0 | sort -z)
BINARIES=()
for ARCH in arm64 x86_64; do
  OBJ="$BUILD_DIR/obj/$ARCH"
  mkdir -p "$OBJ"
  xcrun swiftc -O -wmo -swift-version 5 -target "$ARCH-apple-macos$MIN_MACOS" -sdk "$SDK" \
    -file-prefix-map "$ROOT=." -enable-upcoming-feature ConciseMagicFile -module-name NightOff "${SOURCES[@]}" -o "$OBJ/$APP_NAME"
  # Local symbols are of no use without the sources, and they name folders of this Mac.
  strip -x "$OBJ/$APP_NAME"
  BINARIES+=("$OBJ/$APP_NAME")
done

echo "==> Assembling $APP_NAME.app"
CONTENTS="$APP/Contents"
mkdir -p "$CONTENTS/MacOS"
lipo -create "${BINARIES[@]}" -output "$CONTENTS/MacOS/$APP_NAME"
"$ROOT/Scripts/resources.sh" "$CONTENTS"

# The plug-in that shows the chosen icon in the Dock while the app is closed
PLUGIN="$CONTENTS/PlugIns/DockTile.docktileplugin"
mkdir -p "$PLUGIN/Contents/MacOS"
sed -e "s/__VERSION__/$(cat VERSION)/" "$ROOT/PlugIns/DockTile/Info.plist" > "$PLUGIN/Contents/Info.plist"
xcrun clang -bundle -fobjc-arc -Os -Wall -Wextra -Werror -arch arm64 -arch x86_64 -mmacosx-version-min="$MIN_MACOS" -isysroot "$SDK" "-ffile-prefix-map=$ROOT=." \
  "$ROOT/PlugIns/DockTile/DockTile.m" -framework AppKit -o "$PLUGIN/Contents/MacOS/DockTile"

chmod -R u+rwX,go+rX "$APP"   # for every user of the Mac

echo "==> Signing"
if "$ROOT/Scripts/signing.sh" sign "$PLUGIN" com.ab.nightoff.docktile 2>"$BUILD_DIR/obj/signing.log" &&
   "$ROOT/Scripts/signing.sh" sign "$APP" com.ab.nightoff 2>>"$BUILD_DIR/obj/signing.log"; then
  echo "    with Night Off's own certificate"
else
  cat "$BUILD_DIR/obj/signing.log"
  echo "    own certificate is not usable: ad-hoc signature"
  codesign --force --sign - --identifier com.ab.nightoff.docktile "$PLUGIN"
  codesign --force --sign - --identifier com.ab.nightoff "$APP"
fi
codesign --verify --strict --deep "$APP"

if [ "$INSTALL" = 1 ]; then
  echo "==> Installing to /Applications"
  # A running copy without a timer is asked to quit and opened again afterwards.
  if [ -n "$(running)" ]; then
    kill $(running)
    for _ in $(seq 1 50); do [ -z "$(running)" ] && break; sleep 0.1; done
    RUN=1
  fi
  # The older copy goes to the Trash.
  if [ -e "$INSTALLED" ]; then /usr/bin/trash "$INSTALLED"; fi
  ditto "$APP" "$INSTALLED"
  "$LSREGISTER" -f "$INSTALLED" >/dev/null 2>&1 || true
  # Only the installed copy stays, so that Spotlight shows one "Night Off".
  "$LSREGISTER" -u "$APP" >/dev/null 2>&1 || true
  rm -rf "$APP"
  APP="$INSTALLED"
  echo "    installed: $APP"
fi
if [ "$RUN" = 1 ]; then open "$APP"; fi
echo "==> Done"
