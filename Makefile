.PHONY: setup generate build test lint lint-deps lint-deps-json archive clean help
.PHONY: build-telegram build-banking build-video build-flexkit-demo build-all
.PHONY: test-core test-ui test-media test-flexkit test-compiler test-all
.PHONY: archive-telegram archive-banking archive-video
.PHONY: agent-claim agent-done agent-status

# Default target
help:
	@echo "iOS App Factory - Build Commands"
	@echo ""
	@echo "Setup:"
	@echo "  make setup           - Install dependencies (xcodegen, swiftlint)"
	@echo "  make generate        - Generate Xcode projects for all apps"
	@echo ""
	@echo "Build:"
	@echo "  make build-telegram  - Build Telegram app"
	@echo "  make build-banking   - Build Banking app"
	@echo "  make build-video     - Build Short Video app"
	@echo "  make build-all       - Build all apps"
	@echo "  make build           - Build all packages (Core, UI, Media)"
	@echo ""
	@echo "Test:"
	@echo "  make test-core       - Test Core package"
	@echo "  make test-ui         - Test UI package"
	@echo "  make test-media      - Test Media package"
	@echo "  make test-all        - Test all packages"
	@echo "  make test            - Run all unit tests"
	@echo ""
	@echo "Package:"
	@echo "  make archive-telegram - Archive Telegram for distribution"
	@echo "  make archive-banking  - Archive Banking for distribution"
	@echo "  make archive-video    - Archive Short Video for distribution"
	@echo "  make archive          - Archive for distribution"
	@echo ""
	@echo "Other:"
	@echo "  make lint            - Run SwiftLint"
	@echo "  make lint-deps       - Check dependency rules"
	@echo "  make sentinel-quick  - Quick regression check (lint + build)"
	@echo "  make sentinel-full   - Full regression check (lint + build + test)"
	@echo "  make sentinel-benchmark - Performance benchmark"
	@echo "  make agent-claim     - Claim a task (TASK=... AGENT=...)"
	@echo "  make agent-done      - Complete a task (TASK=... COMMIT=... EVIDENCE=...)"
	@echo "  make agent-status    - Show task status"
	@echo "  make clean           - Clean all build artifacts"
	@echo ""

# ─── Setup ────────────────────────────────────────────────────────

setup:
	@echo "Installing dependencies..."
	brew install xcodegen swiftlint 2>/dev/null || echo "Install Homebrew first: https://brew.sh"
	@echo "Setup complete."

# ─── Generate ─────────────────────────────────────────────────────

generate:
	@echo "Generating Xcode projects..."
	@for app in Telegram BankingApp ShortVideoApp; do \
		echo "  Generating $$app..."; \
		(cd Apps/$$app && xcodegen generate) || exit 1; \
	done
	@echo "Generating workspace..."
	@xcodegen generate --spec workspace.yml 2>/dev/null || echo "Workspace generation skipped (optional)."
	@echo "Projects generated."

# ─── Build ────────────────────────────────────────────────────────

build-telegram:
	@echo "Building Telegram..."
	@scripts/build.sh Telegram Debug

build-banking:
	@echo "Building BankingApp..."
	@scripts/build.sh BankingApp Debug

build-video:
	@echo "Building Short Video..."
	@scripts/build.sh ShortVideoApp Debug

build-flexkit-demo:
	@echo "Building FlexKit Demo..."
	@scripts/build.sh FlexKitDemo Debug

build-all: build-telegram build-banking build-video build-flexkit-demo
	@echo "All apps built."

# Build all packages (macOS Targets - Core, UI, Media, FlexKit)
build:
	@echo "Building Core..."
	swift build --package-path Packages/Core
	@echo "Building UI..."
	swift build --package-path Packages/UI
	@echo "Building Media..."
	swift build --package-path Packages/Media
	@echo "Building FlexKit..."
	swift build --package-path Packages/FlexKit
	@echo "Build complete."

build-compiler:
	@echo "Building FlexKit Compiler..."
	cd packages/flexkit-compiler && npm run build
	@echo "Compiler build complete."

# ─── Test ─────────────────────────────────────────────────────────

test-core:
	@echo "Running Core tests..."
	swift test --package-path Packages/Core

test-ui:
	@echo "Running UI tests..."
	swift test --package-path Packages/UI

test-media:
	@echo "Running Media tests..."
	swift test --package-path Packages/Media

test-flexkit:
	@echo "Running FlexKit tests..."
	swift test --package-path Packages/FlexKit

test-compiler:
	@echo "Running FlexKit Compiler tests..."
	cd packages/flexkit-compiler && npm test

test-compiler-coverage:
	@echo "Running FlexKit Compiler tests with coverage..."
	cd packages/flexkit-compiler && npm run test:coverage

test-all: test-core test-ui test-media test-flexkit test-compiler
	@echo "All tests complete."

test: test-all

# ─── Archive ──────────────────────────────────────────────────────

archive-telegram:
	@echo "Archiving Telegram..."
	@scripts/build.sh Telegram Release --archive

archive-banking:
	@echo "Archiving BankingApp..."
	@scripts/build.sh BankingApp Release --archive

archive-video:
	@echo "Archiving ShortVideoApp..."
	@scripts/build.sh ShortVideoApp Release --archive

archive: archive-telegram archive-banking archive-video
	@echo "All apps archived."

# ─── Lint ─────────────────────────────────────────────────────────

lint:
	swiftlint lint --strict

lint-fix:
	swiftlint lint --fix

lint-deps:
	@echo "Checking dependency rules..."
	@python3 scripts/lint-deps.py

lint-deps-json:
	@python3 scripts/lint-deps.py --json

# ─── Sentinel (回归检查) ──────────────────────────────────────────

sentinel-quick:
	@./scripts/sentinel.sh --quick

sentinel-full:
	@./scripts/sentinel.sh --full

sentinel-benchmark:
	@./scripts/sentinel.sh --benchmark

# ─── Agent Coordination ───────────────────────────────────────────

agent-claim:
	@if [ -z "$(TASK)" ] || [ -z "$(AGENT)" ]; then \
		echo "Usage: make agent-claim TASK=<task-id> AGENT=<agent-name>"; \
		exit 1; \
	fi
	@./agent-coordination/tools/claim.sh $(TASK) $(AGENT)

agent-done:
	@if [ -z "$(TASK)" ] || [ -z "$(COMMIT)" ] || [ -z "$(EVIDENCE)" ]; then \
		echo "Usage: make agent-done TASK=<task-id> COMMIT=<hash> EVIDENCE=<text>"; \
		exit 1; \
	fi
	@./agent-coordination/tools/done.sh $(TASK) $(COMMIT) "$(EVIDENCE)"

agent-status:
	@./agent-coordination/tools/status.sh

# ─── Clean ────────────────────────────────────────────────────────

clean:
	@echo "Cleaning..."
	rm -rf Packages/Core/.build
	rm -rf Packages/UI/.build
	rm -rf Packages/Media/.build
	rm -rf Packages/Debug/.build
	rm -rf build/
	rm -rf .build/
	rm -rf Apps/*/build/
	rm -rf Apps/*/*.xcodeproj
	rm -rf *.xcworkspace
	@echo "Clean complete."
