#!/bin/bash

# AppFactory Project Creator
# Usage: ./create-project.sh <project-name> <template>

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Print usage
usage() {
    echo "Usage: $0 <project-name> <template>"
    echo ""
    echo "Available templates:"
    echo "  basic       - Simple single-view app"
    echo "  tabbar      - App with tab bar navigation"
    echo "  navigation  - App with navigation stack"
    echo ""
    echo "Example: $0 MyApp basic"
    exit 1
}

# Validate arguments
if [ $# -ne 2 ]; then
    usage
fi

PROJECT_NAME=$1
TEMPLATE=$2

# Validate template
if [[ "$TEMPLATE" != "basic" && "$TEMPLATE" != "tabbar" && "$TEMPLATE" != "navigation" ]]; then
    echo -e "${RED}Error: Invalid template '$TEMPLATE'${NC}"
    usage
fi

# Get script directory
SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
TEMPLATES_DIR="$SCRIPT_DIR/../Templates"
TEMPLATE_DIR="$TEMPLATES_DIR/$TEMPLATE"

# Check if template exists
if [ ! -d "$TEMPLATE_DIR" ]; then
    echo -e "${RED}Error: Template directory not found: $TEMPLATE_DIR${NC}"
    exit 1
fi

echo -e "${GREEN}Creating project '$PROJECT_NAME' from template '$TEMPLATE'...${NC}"

# Create project directory
mkdir -p "$PROJECT_NAME"
cd "$PROJECT_NAME"

# Copy template files
echo "Copying template files..."
cp -r "$TEMPLATE_DIR"/* .

# Replace placeholders
echo "Customizing project files..."

# Get bundle identifier from project name (lowercase, no spaces)
BUNDLE_ID="com.appfactory.$(echo "$PROJECT_NAME" | tr '[:upper:]' '[:lower:]' | tr -d ' ' | tr -d '-')"

# Replace PROJECT_NAME placeholder
find . -type f -name "*.swift" -o -name "*.yml" -o -name "*.md" | while read -r file; do
    if [[ -f "$file" ]]; then
        sed -i '' "s/PROJECT_NAME/$PROJECT_NAME/g" "$file"
        sed -i '' "s/BUNDLE_ID/$BUNDLE_ID/g" "$file"
    fi
done

# Generate Xcode project if xcodegen is available
if command -v xcodegen &> /dev/null; then
    echo "Generating Xcode project..."
    xcodegen generate
    echo -e "${GREEN}✓ Xcode project generated${NC}"
else
    echo -e "${YELLOW}⚠ xcodegen not found. Install it with: brew install xcodegen${NC}"
    echo -e "${YELLOW}  Then run: xcodegen generate${NC}"
fi

echo ""
echo -e "${GREEN}✓ Project '$PROJECT_NAME' created successfully!${NC}"
echo ""
echo "Next steps:"
echo "  1. cd $PROJECT_NAME"
echo "  2. open $PROJECT_NAME.xcodeproj (or .xcworkspace if using SPM)"
echo "  3. Build and run!"
echo ""
