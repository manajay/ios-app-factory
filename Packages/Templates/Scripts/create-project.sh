#!/bin/bash

# AppFactory Project Creator - Interactive Version
# Usage: ./create-project.sh [project-name] [template]
# If arguments not provided, prompts interactively

set -e

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
BOLD='\033[1m'
NC='\033[0m'

# Banner
echo ""
echo -e "${CYAN}╔══════════════════════════════════════════════╗${NC}"
echo -e "${CYAN}║${NC}  ${BOLD}🏭 iOS App Factory - Project Creator${NC}        ${CYAN}║${NC}"
echo -e "${CYAN}╚══════════════════════════════════════════════╝${NC}"
echo ""

# ─── Helper Functions ───────────────────────────────────────────

print_step() {
    echo -e "\n${BLUE}━━━ $1 ━━━${NC}"
}

print_success() {
    echo -e "  ${GREEN}✓${NC} $1"
}

print_warning() {
    echo -e "  ${YELLOW}⚠${NC} $1"
}

prompt() {
    echo -ne "  ${BOLD}$1${NC}: "
}

select_option() {
    local prompt_text="$1"
    shift
    local options=("$@")
    local count=${#options[@]}

    echo -e "  ${BOLD}$prompt_text${NC}"
    for i in "${!options[@]}"; do
        echo "    $((i+1)). ${options[$i]}"
    done
    echo -ne "  ${CYAN}选择 [1-$count]${NC}: "
    read -r choice

    while ! [[ "$choice" =~ ^[1-$count]$ ]]; do
        echo -ne "  ${RED}无效选择，请重试${NC}: "
        read -r choice
    done

    echo "${options[$((choice-1))]}"
}

multi_select() {
    local prompt_text="$1"
    shift
    local options=("$@")
    local count=${#options[@]}
    local selected=()

    echo -e "  ${BOLD}$prompt_text${NC}"
    echo "    ${YELLOW}(输入逗号分隔的编号，如: 1,3,5)${NC}"
    for i in "${!options[@]}"; do
        echo "    $((i+1)). ${options[$i]}"
    done
    echo -ne "  ${CYAN}选择${NC}: "
    read -r input

    IFS=',' read -ra nums <<< "$input"
    for num in "${nums[@]}"; do
        num=$(echo "$num" | tr -d ' ')
        if [[ "$num" =~ ^[1-$count]$ ]]; then
            selected+=("${options[$((num-1))]}")
        fi
    done

    echo "${selected[@]}"
}

# ─── Step 1: Project Info ───────────────────────────────────────

print_step "1/6 项目信息"

if [ -n "$1" ]; then
    PROJECT_NAME=$1
    print_success "项目名称: $PROJECT_NAME"
else
    prompt "项目名称"
    read -r PROJECT_NAME
    while [ -z "$PROJECT_NAME" ]; do
        echo -ne "  ${RED}项目名称不能为空${NC}: "
        read -r PROJECT_NAME
    done
fi

# Generate bundle ID
BUNDLE_ID="com.appfactory.$(echo "$PROJECT_NAME" | tr '[:upper:]' '[:lower:]' | tr -d ' ' | tr -d '-')"
prompt "Bundle ID [$BUNDLE_ID]"
read -r input_id
if [ -n "$input_id" ]; then
    BUNDLE_ID="$input_id"
fi
print_success "Bundle ID: $BUNDLE_ID"

# ─── Step 2: Template Selection ─────────────────────────────────

print_step "2/6 选择模板"

TEMPLATES=("basic" "tabbar" "navigation" "feed" "telegram")
TEMPLATE=$(select_option "选择项目模板" "${TEMPLATES[@]}")
print_success "模板: $TEMPLATE"

# ─── Step 3: Core Modules ───────────────────────────────────────

print_step "3/6 基础能力"

CORE_MODULES=("Networking" "Persistence" "Logging" "DI" "ReactiveKit" "MessageBus" "Keychain" "Analytics" "Localization")
SELECTED_CORE=$(multi_select "选择基础模块" "${CORE_MODULES[@]}")
IFS=' ' read -ra CORE_LIST <<< "$SELECTED_CORE"
print_success "已选: ${CORE_LIST[*]:-无}"

# ─── Step 4: UI Modules ─────────────────────────────────────────

print_step "4/6 UI 能力"

UI_MODULES=("DesignSystem" "Components" "Router" "ImageLoader" "SwipeKit" "LayoutKit" "AnimationKit" "RichTextKit")
SELECTED_UI=$(multi_select "选择 UI 模块" "${UI_MODULES[@]}")
IFS=' ' read -ra UI_LIST <<< "$SELECTED_UI"
print_success "已选: ${UI_LIST[*]:-无}"

# ─── Step 5: CI/CD ─────────────────────────────────────────────

print_step "5/6 CI/CD 配置"

CI_OPTIONS=("gitlab" "github-actions" "none")
CI_CHOICE=$(select_option "选择 CI/CD 方案" "${CI_OPTIONS[@]}")
print_success "CI/CD: $CI_CHOICE"

# ─── Step 6: Branding ──────────────────────────────────────────

print_step "6/6 品牌配置"

prompt "主题色 (十六进制，如 #FF6B00) [#007AFF]"
read -r BRAND_COLOR
if [ -z "$BRAND_COLOR" ]; then
    BRAND_COLOR="#007AFF"
fi
print_success "主题色: $BRAND_COLOR"

# ─── Generate Project ───────────────────────────────────────────

echo ""
echo -e "${CYAN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo -e "${BOLD}  正在生成项目...${NC}"
echo ""

SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
TEMPLATES_DIR="$SCRIPT_DIR/../Templates"

# Map template names to directories
case "$TEMPLATE" in
    basic)      TEMPLATE_DIR="$TEMPLATES_DIR/BasicApp" ;;
    tabbar)     TEMPLATE_DIR="$TEMPLATES_DIR/TabBarApp" ;;
    navigation) TEMPLATE_DIR="$TEMPLATES_DIR/NavigationApp" ;;
    feed)       TEMPLATE_DIR="$TEMPLATES_DIR/FeedApp" ;;
    telegram)   TEMPLATE_DIR="$TEMPLATES_DIR/TelegramApp" ;;
    *)
        echo -e "${RED}Error: Unknown template '$TEMPLATE'${NC}"
        exit 1
        ;;
esac

# Check template exists, fallback to basic
if [ ! -d "$TEMPLATE_DIR" ]; then
    print_warning "模板 '$TEMPLATE' 不存在，使用 'basic' 模板"
    TEMPLATE_DIR="$TEMPLATES_DIR/BasicApp"
fi

# Create project directory
OUTPUT_DIR="${PROJECT_NAME}"
if [ -d "$OUTPUT_DIR" ]; then
    echo -e "  ${RED}目录 '$OUTPUT_DIR' 已存在${NC}"
    prompt "是否覆盖? (y/N)"
    read -r overwrite
    if [ "$overwrite" != "y" ]; then
        echo "取消"
        exit 0
    fi
    rm -rf "$OUTPUT_DIR"
fi

mkdir -p "$OUTPUT_DIR"

# Copy template
cp -r "$TEMPLATE_DIR"/* "$OUTPUT_DIR/" 2>/dev/null || true

# Create feature module directories
mkdir -p "$OUTPUT_DIR"/{Features,Services,Resources,Bootstrap}

# ─── Generate project.yml ───────────────────────────────────────

print_success "生成 project.yml..."

cat > "$OUTPUT_DIR/project.yml" << YML_EOF
name: $PROJECT_NAME
options:
  bundleIdPrefix: $BUNDLE_ID
  deploymentTarget:
    iOS: "15.0"
  xcodeVersion: "15.0"

settings:
  base:
    SWIFT_VERSION: "5.9"
    TARGETED_DEVICE_FAMILY: "1,2"
    CODE_SIGN_STYLE: "Automatic"
    ASSETCATALOG_COMPILER_APPICON_NAME: "AppIcon"

packages:
  Core:
    path: "../Packages/Core"
  UI:
    path: "../Packages/UI"
  Media:
    path: "../Packages/Media"
  Debug:
    path: "../Packages/Debug"

targets:
  $PROJECT_NAME:
    type: application
    platform: iOS
    sources:
      - path: .
    dependencies:
YML_EOF

# Add Core dependencies
for mod in "${CORE_LIST[@]}"; do
    case "$mod" in
        Networking)     echo "      - package: Core" >> "$OUTPUT_DIR/project.yml"; echo "        product: Networking" >> "$OUTPUT_DIR/project.yml" ;;
        Persistence)    echo "      - package: Core" >> "$OUTPUT_DIR/project.yml"; echo "        product: Persistence" >> "$OUTPUT_DIR/project.yml" ;;
        Logging)        echo "      - package: Core" >> "$OUTPUT_DIR/project.yml"; echo "        product: AppFactoryLogging" >> "$OUTPUT_DIR/project.yml" ;;
        DI)             echo "      - package: Core" >> "$OUTPUT_DIR/project.yml"; echo "        product: DI" >> "$OUTPUT_DIR/project.yml" ;;
        ReactiveKit)    echo "      - package: Core" >> "$OUTPUT_DIR/project.yml"; echo "        product: ReactiveKit" >> "$OUTPUT_DIR/project.yml" ;;
        MessageBus)     echo "      - package: Core" >> "$OUTPUT_DIR/project.yml"; echo "        product: MessageBus" >> "$OUTPUT_DIR/project.yml" ;;
        Keychain)       echo "      - package: Core" >> "$OUTPUT_DIR/project.yml"; echo "        product: Keychain" >> "$OUTPUT_DIR/project.yml" ;;
        Analytics)      echo "      - package: Core" >> "$OUTPUT_DIR/project.yml"; echo "        product: Analytics" >> "$OUTPUT_DIR/project.yml" ;;
        Localization)   echo "      - package: Core" >> "$OUTPUT_DIR/project.yml"; echo "        product: Localization" >> "$OUTPUT_DIR/project.yml" ;;
    esac
done

# Add UI dependencies
for mod in "${UI_LIST[@]}"; do
    case "$mod" in
        DesignSystem)   echo "      - package: UI" >> "$OUTPUT_DIR/project.yml"; echo "        product: DesignSystem" >> "$OUTPUT_DIR/project.yml" ;;
        Components)     echo "      - package: UI" >> "$OUTPUT_DIR/project.yml"; echo "        product: Components" >> "$OUTPUT_DIR/project.yml" ;;
        Router)         echo "      - package: UI" >> "$OUTPUT_DIR/project.yml"; echo "        product: Router" >> "$OUTPUT_DIR/project.yml" ;;
        ImageLoader)    echo "      - package: UI" >> "$OUTPUT_DIR/project.yml"; echo "        product: ImageLoader" >> "$OUTPUT_DIR/project.yml" ;;
        SwipeKit)       echo "      - package: UI" >> "$OUTPUT_DIR/project.yml"; echo "        product: SwipeKit" >> "$OUTPUT_DIR/project.yml" ;;
        LayoutKit)      echo "      - package: UI" >> "$OUTPUT_DIR/project.yml"; echo "        product: LayoutKit" >> "$OUTPUT_DIR/project.yml" ;;
        AnimationKit)   echo "      - package: UI" >> "$OUTPUT_DIR/project.yml"; echo "        product: AnimationKit" >> "$OUTPUT_DIR/project.yml" ;;
        RichTextKit)    echo "      - package: UI" >> "$OUTPUT_DIR/project.yml"; echo "        product: RichTextKit" >> "$OUTPUT_DIR/project.yml" ;;
    esac
done

# ─── Generate CI/CD ─────────────────────────────────────────────

if [ "$CI_CHOICE" == "gitlab" ]; then
    print_success "生成 .gitlab-ci.yml..."
    cat > "$OUTPUT_DIR/.gitlab-ci.yml" << 'CI_EOF'
stages:
  - build
  - test
  - lint
  - archive

variables:
  LANG: "en_US.UTF-8"

build:
  stage: build
  tags: [ios, macos]
  script:
    - xcodegen generate
    - xcodebuild build -workspace *.xcworkspace -scheme * -destination 'generic/platform=iOS'

test:
  stage: test
  tags: [ios, macos]
  script:
    - xcodebuild test -workspace *.xcworkspace -scheme * -destination 'platform=iOS Simulator,name=iPhone 15'

lint:
  stage: lint
  tags: [ios, macos]
  script:
    - swiftlint lint --strict

archive:
  stage: archive
  tags: [ios, macos]
  script:
    - bundle exec fastlane archive
  only:
    - tags
    - master
CI_EOF

elif [ "$CI_CHOICE" == "github-actions" ]; then
    print_success "生成 GitHub Actions workflow..."
    mkdir -p "$OUTPUT_DIR/.github/workflows"
    cat > "$OUTPUT_DIR/.github/workflows/ci.yml" << 'CI_EOF'
name: CI
on:
  push:
    branches: [main, master]
  pull_request:
    branches: [main, master]

jobs:
  build:
    runs-on: macos-latest
    steps:
      - uses: actions/checkout@v4
      - name: Generate Project
        run: xcodegen generate
      - name: Build
        run: xcodebuild build -workspace *.xcworkspace -scheme * -destination 'generic/platform=iOS'
      - name: Test
        run: xcodebuild test -workspace *.xcworkspace -scheme * -destination 'platform=iOS Simulator,name=iPhone 15'
      - name: Lint
        run: swiftlint lint --strict || true
CI_EOF
fi

# ─── Generate Brand Config ──────────────────────────────────────

print_success "生成品牌配置..."
mkdir -p "$OUTPUT_DIR/Resources"
cat > "$OUTPUT_DIR/Resources/BrandConfig.swift" << BRAND_EOF
import UIKit

/// Brand configuration for $PROJECT_NAME
struct BrandConfig {
    static let primaryColor = UIColor(hex: "$BRAND_COLOR")
    static let appName = "$PROJECT_NAME"
    static let bundleId = "$BUNDLE_ID"
}

extension UIColor {
    convenience init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let a, r, g, b: UInt64
        switch hex.count {
        case 6: (a, r, g, b) = (255, int >> 16, int >> 8 & 0xFF, int & 0xFF)
        case 8: (a, r, g, b) = (int >> 24, int >> 16 & 0xFF, int >> 8 & 0xFF, int & 0xFF)
        default: (a, r, g, b) = (255, 0, 0, 0)
        }
        self.init(red: CGFloat(r) / 255, green: CGFloat(g) / 255, blue: CGFloat(b) / 255, alpha: CGFloat(a) / 255)
    }
}
BRAND_EOF

# ─── Generate AppDelegate ───────────────────────────────────────

cat > "$OUTPUT_DIR/Bootstrap/AppDelegate.swift" << APP_EOF
import UIKit
import DI

@main
class AppDelegate: UIResponder, UIApplicationDelegate {
    var window: UIWindow?

    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {

        // Initialize DI container
        let container = Container.shared

        // Initialize localization
        // LocalizationManager.shared.setup(supportedLanguages: ["en", "zh-Hans"])

        // Setup window
        window = UIWindow(frame: UIScreen.main.bounds)
        window?.makeKeyAndVisible()

        print("[AppDelegate] $PROJECT_NAME launched")
        return true
    }
}
APP_EOF

# ─── Replace placeholders ───────────────────────────────────────

find "$OUTPUT_DIR" -type f \( -name "*.swift" -o -name "*.yml" -o -name "*.md" \) | while read -r file; do
    sed -i '' "s/PROJECT_NAME/$PROJECT_NAME/g" "$file" 2>/dev/null || true
    sed -i '' "s/BUNDLE_ID/$BUNDLE_ID/g" "$file" 2>/dev/null || true
done

# ─── Generate Xcode project ─────────────────────────────────────

if command -v xcodegen &> /dev/null; then
    print_success "运行 xcodegen..."
    (cd "$OUTPUT_DIR" && xcodegen generate 2>&1 | head -3)
else
    print_warning "xcodegen 未安装"
    echo "    运行: brew install xcodegen"
    echo "    然后: cd $OUTPUT_DIR && xcodegen generate"
fi

# ─── Done ───────────────────────────────────────────────────────

echo ""
echo -e "${CYAN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo -e "${GREEN}${BOLD}  ✓ 项目 '$PROJECT_NAME' 创建成功！${NC}"
echo ""
echo -e "  ${BOLD}项目配置:${NC}"
echo -e "    模板: $TEMPLATE"
echo -e "    Bundle ID: $BUNDLE_ID"
echo -e "    基础模块: ${CORE_LIST[*]:-默认}"
echo -e "    UI 模块: ${UI_LIST[*]:-默认}"
echo -e "    CI/CD: $CI_CHOICE"
echo -e "    主题色: $BRAND_COLOR"
echo ""
echo -e "  ${BOLD}下一步:${NC}"
echo -e "    cd $OUTPUT_DIR"
echo -e "    open ${PROJECT_NAME}.xcodeproj"
echo -e "    ⌘R 运行"
echo ""
