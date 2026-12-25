.PHONY: setup generate build test lint archive clean help

# Default target
help:
	@echo "iOS App Factory - Build Commands"
	@echo ""
	@echo "  make setup      - Install dependencies (xcodegen, swiftlint)"
	@echo "  make generate   - Generate Xcode project via XcodeGen"
	@echo "  make build      - Build all packages (Core, UI, Media)"
	@echo "  make build-ios  - Build all packages for iOS (including Debug)"
	@echo "  make test       - Run all unit tests"
	@echo "  make lint       - Run SwiftLint"
	@echo "  make archive    - Archive for distribution"
	@echo "  make clean      - Clean build artifacts"
	@echo ""

# Install dependencies
setup:
	@echo "Installing dependencies..."
	brew install xcodegen swiftlint 2>/dev/null || echo "Install Homebrew first: https://brew.sh"
	@echo "Setup complete."

# Generate Xcode project
generate:
	@echo "Generating Xcode project..."
	xcodegen generate
	@echo "Project generated."

# Build all packages (macOS targets - Core, UI, Media)
build:
	@echo "Building Core..."
	swift build --package-path Packages/Core
	@echo "Building UI..."
	swift build --package-path Packages/UI
	@echo "Building Media..."
	swift build --package-path Packages/Media
	@echo "Build complete."

# Build all packages for iOS (including Debug)
build-ios:
	@echo "Building for iOS..."
	xcodebuild build \
		-workspace AppFactory.xcworkspace \
		-scheme AppFactory \
		-destination 'generic/platform=iOS' \
		| xcpretty || true
	@echo "iOS build complete."

# Run all tests
test:
	@echo "Running Core tests..."
	swift test --package-path Packages/Core
	@echo "Running UI tests..."
	swift test --package-path Packages/UI
	@echo "Running Media tests..."
	swift test --package-path Packages/Media
	@echo "Tests complete."

# Run specific package tests
test-core:
	swift test --package-path Packages/Core

test-ui:
	swift test --package-path Packages/UI

test-media:
	swift test --package-path Packages/Media

# Run SwiftLint
lint:
	swiftlint lint --strict

# Auto-fix lint issues
lint-fix:
	swiftlint lint --fix

# Archive for distribution (requires Xcode project)
archive:
	@echo "Archiving..."
	xcodebuild archive \
		-workspace AppFactory.xcworkspace \
		-scheme AppFactory \
		-configuration Release \
		-archivePath build/AppFactory.xcarchive
	@echo "Archive complete: build/AppFactory.xcarchive"

# Clean build artifacts
clean:
	@echo "Cleaning..."
	rm -rf Packages/Core/.build
	rm -rf Packages/UI/.build
	rm -rf Packages/Media/.build
	rm -rf Packages/Debug/.build
	rm -rf build/
	rm -rf .build/
	@echo "Clean complete."
