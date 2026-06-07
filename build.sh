#!/bin/bash
# ─────────────────────────────────────────────────────────────────────────────
# Papyrus — Build Script
# Builds a signed (ad-hoc) .app bundle and zips it for distribution.
# Requirements: macOS 14+, Xcode 15+, command-line tools installed.
# Usage:  chmod +x build.sh && ./build.sh
# ─────────────────────────────────────────────────────────────────────────────

set -e
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
PROJ="$SCRIPT_DIR/Papyrus.xcodeproj"
BUILD_DIR="$SCRIPT_DIR/build"
DERIVED="$BUILD_DIR/DerivedData"
ARCHIVE="$BUILD_DIR/Papyrus.xcarchive"
APP_OUT="$BUILD_DIR/Papyrus.app"
ZIP_OUT="$SCRIPT_DIR/Papyrus_app.zip"

echo "╔══════════════════════════════════════════╗"
echo "║       Papyrus — Build Script       ║"
echo "╚══════════════════════════════════════════╝"
echo ""

# ── Check Xcode ───────────────────────────────────────────────────────────────
if ! command -v xcodebuild &>/dev/null; then
    echo "❌  xcodebuild not found. Install Xcode from the Mac App Store."
    exit 1
fi
SDK_VER=$(xcodebuild -showsdks 2>/dev/null | grep "macosx" | tail -1 | awk '{print $NF}')
echo "✓  Xcode found. SDK: $SDK_VER"

# ── Clean previous build ──────────────────────────────────────────────────────
rm -rf "$BUILD_DIR"
mkdir -p "$BUILD_DIR"

# ── Build → Archive ───────────────────────────────────────────────────────────
echo ""
echo "▸ Building Papyrus…"
xcodebuild archive \
    -project "$PROJ" \
    -scheme "Papyrus" \
    -configuration Release \
    -archivePath "$ARCHIVE" \
    -derivedDataPath "$DERIVED" \
    CODE_SIGN_IDENTITY="-" \
    CODE_SIGNING_REQUIRED=NO \
    CODE_SIGNING_ALLOWED=YES \
    ONLY_ACTIVE_ARCH=NO \
    | grep -E "^(Build|error:|warning:|note:|Linking|Compiling|Archive)" | grep -v "^note:" || true

if [ ! -d "$ARCHIVE" ]; then
    echo "❌  Archive failed — check build errors above."
    echo "   You can also open Papyrus.xcodeproj in Xcode and build from there."
    exit 1
fi

# ── Export .app ───────────────────────────────────────────────────────────────
echo "▸ Exporting .app…"
cp -R "$ARCHIVE/Products/Applications/Papyrus.app" "$APP_OUT"

# Ad-hoc sign
codesign --force --deep --sign - "$APP_OUT" 2>/dev/null || true

# ── Zip ───────────────────────────────────────────────────────────────────────
echo "▸ Zipping…"
cd "$BUILD_DIR"
zip -r "$ZIP_OUT" Papyrus.app --exclude "*/.DS_Store"
cd "$SCRIPT_DIR"

# ── Done ──────────────────────────────────────────────────────────────────────
SIZE=$(du -sh "$APP_OUT" | awk '{print $1}')
echo ""
echo "╔══════════════════════════════════════════╗"
echo "║  ✅  Build complete!                     ║"
echo "╚══════════════════════════════════════════╝"
echo ""
echo "  App:  $APP_OUT  ($SIZE)"
echo "  Zip:  $ZIP_OUT"
echo ""
echo "  To run:"
echo "    open \"$APP_OUT\""
echo ""
echo "  If macOS blocks the app (unsigned):"
echo "    xattr -cr \"$APP_OUT\" && open \"$APP_OUT\""
echo ""
