#!/bin/bash
set -e

# Build script for iOS App Factory apps.
# Usage: scripts/build.sh <AppName> [Debug|Release] [--archive] [--device]

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

# Defaults
APP_NAME="${1:?Usage: scripts/build.sh <AppName> [Debug|Release] [--archive] [--device]}"
CONFIGURATION="Debug"
ARCHIVE=false
DESTINATION="platform=iOS Simulator,name=iPhone 15"

# Parse arguments
shift
while [[ $# -gt 0 ]]; do
    case "$1" in
        Debug|Release) CONFIGURATION="$1" ;;
        --archive) ARCHIVE=true ;;
        --device) DESTINATION="generic/platform=iOS" ;;
        *) echo -e "${RED}Unknown option: $1${NC}"; exit 1 ;;
    esac
    shift
done

# Locate app directory
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(dirname "$SCRIPT_DIR")"
APP_DIR="$ROOT_DIR/Apps/$APP_NAME"

if [ ! -d "$APP_DIR" ]; then
    echo -e "${RED}Error: App '$APP_NAME' not found at $APP_DIR${NC}"
    exit 1
fi

# Check xcodegen
if ! command -v xcodegen &> /dev/null; then
    echo -e "${RED}Error: xcodegen is not installed.${NC}"
    echo "Install with: brew install xcodegen"
    exit 1
fi

cd "$APP_DIR"

# Generate Xcode project
echo -e "${YELLOW}▶ Generating project for $APP_NAME...${NC}"
xcodegen generate

# Find .xcodeproj
XCODEPROJ=$(find . -maxdepth 1 -name "*.xcodeproj" | head -1)
if [ -z "$XCODEPROJ" ]; then
    echo -e "${RED}Error: No .xcodeproj found after generation.${NC}"
    exit 1
fi

SCHEME="$APP_NAME"

if [ "$ARCHIVE" = true ]; then
    echo -e "${YELLOW}▶ Archiving $APP_NAME ($CONFIGURATION)...${NC}"
    mkdir -p build
    xcodebuild archive \
        -project "$XCODEPROJ" \
        -scheme "$SCHEME" \
        -configuration "$CONFIGURATION" \
        -destination "$DESTINATION" \
        -archivePath "build/$APP_NAME.xcarchive" \
        | tail -5
    echo -e "${GREEN}✓ Archive complete: $APP_DIR/build/$APP_NAME.xcarchive${NC}"
else
    echo -e "${YELLOW}▶ Building $APP_NAME ($CONFIGURATION)...${NC}"
    xcodebuild build \
        -project "$XCODEPROJ" \
        -scheme "$SCHEME" \
        -configuration "$CONFIGURATION" \
        -destination "$DESTINATION" \
        CODE_SIGNING_ALLOWED=NO \
        | tail -5
    echo -e "${GREEN}✓ Build complete: $APP_NAME${NC}"
fi
