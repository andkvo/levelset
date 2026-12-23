#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PROJECT_PATH="$ROOT_DIR/Levelset.xcodeproj"
CONFIGURATION="${1:-Release}"
OUTPUT_DIR="${2:-$ROOT_DIR/build}"
DERIVED_DATA_DIR="$OUTPUT_DIR/DerivedData"
APP_PATH="$DERIVED_DATA_DIR/Build/Products/${CONFIGURATION}-iphoneos/Levelset.app"

if [[ "$CONFIGURATION" != "Debug" && "$CONFIGURATION" != "Release" ]]; then
    echo "Usage: $0 [Debug|Release] [output-directory]" >&2
    exit 2
fi

if ! command -v xcodebuild >/dev/null 2>&1; then
    echo "xcodebuild is required. Run this script on a Mac with Xcode installed." >&2
    exit 1
fi

if [[ ! -d "$PROJECT_PATH" ]]; then
    echo "Xcode project not found: $PROJECT_PATH" >&2
    exit 1
fi

mkdir -p "$OUTPUT_DIR"
OUTPUT_DIR="$(cd "$OUTPUT_DIR" && pwd)"
DERIVED_DATA_DIR="$OUTPUT_DIR/DerivedData"
APP_PATH="$DERIVED_DATA_DIR/Build/Products/${CONFIGURATION}-iphoneos/Levelset.app"

signing_settings=(CODE_SIGNING_ALLOWED=NO)
if [[ -n "${DEVELOPMENT_TEAM:-}" ]]; then
    signing_settings=(
        CODE_SIGN_STYLE=Automatic
        "DEVELOPMENT_TEAM=$DEVELOPMENT_TEAM"
        CODE_SIGNING_ALLOWED=YES
    )
fi

xcodebuild \
    -project "$PROJECT_PATH" \
    -scheme Levelset \
    -configuration "$CONFIGURATION" \
    -destination "generic/platform=iOS" \
    -derivedDataPath "$DERIVED_DATA_DIR" \
    "${signing_settings[@]}" \
    build

if [[ ! -d "$APP_PATH" ]]; then
    echo "Build completed but the app was not found at: $APP_PATH" >&2
    exit 1
fi

echo "iPhone app generated: $APP_PATH"
