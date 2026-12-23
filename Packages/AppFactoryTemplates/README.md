# AppFactoryTemplates

Project templates and scaffolding tools for iOS applications built with AppFactory.

## Overview

AppFactoryTemplates provides ready-to-use project templates and a command-line tool to quickly create new iOS projects with AppFactory modules pre-configured.

## Available Templates

### BasicApp
A simple single-screen application with navigation stack. Ideal for simple apps or starting points.

**Structure:**
- Single view controller
- Navigation controller
- AppFactory modules pre-configured

### TabBarApp
A tab-based application with multiple tabs. Perfect for apps with distinct sections.

**Structure:**
- Tab bar controller with 3 tabs
- Navigation controller in each tab
- AppFactory modules pre-configured

### NavigationApp
A navigation-based application with push/pop navigation. Suitable for hierarchical apps.

**Structure:**
- Root view controller with navigation
- Detail view controller
- AppFactory modules pre-configured

## Usage

### Creating a New Project

Use the `create-project.sh` script to create a new project:

```bash
cd Packages/AppFactoryTemplates/Scripts
./create-project.sh <ProjectName> <Template>
```

**Parameters:**
- `ProjectName`: Name of your new project (e.g., "MyApp")
- `Template`: Template to use (`basic`, `tabbar`, or `navigation`)

**Examples:**

```bash
# Create a basic app named "MyApp"
./create-project.sh MyApp basic

# Create a tab bar app named "Dashboard"
./create-project.sh Dashboard tabbar

# Create a navigation app named "Shop"
./create-project.sh Shop navigation
```

### After Project Creation

1. **Open the project:**
   ```bash
   cd ../..  # Go to project root
   xcodebuild -workspace <ProjectName>.xcworkspace -scheme <ProjectName> -destination 'platform=iOS Simulator,name=iPhone 15' build
   ```

   Or simply open `<ProjectName>.xcworkspace` in Xcode.

2. **Configure your app:**
   - Update bundle identifier in project settings
   - Add your app's assets
   - Configure AppFactory modules as needed

3. **Start building!**

## Template Structure

Each template includes:

```
<ProjectName>/
├── <ProjectName>.xcodeproj
├── <ProjectName>/
│   ├── AppDelegate.swift
│   ├── ViewController.swift (or variants)
│   ├── Info.plist
│   └── Assets.xcassets
└── Package.swift
```

## Dependencies

All templates include the following AppFactory modules:

### AppFactoryCore
- Networking
- Persistence
- Logging
- Keychain
- Analytics
- DI

### AppFactoryUI
- DesignSystem
- Components
- ImageLoader
- Router

### AppFactoryDebug
- DebugPanel
- NetworkInspector
- PerformanceMonitor

## Requirements

- Xcode 15.0+
- iOS 15.0+
- Swift 5.9+
- xcodegen (for generating Xcode projects from templates)

## Installing xcodegen

```bash
brew install xcodegen
```

## Customization

### Modifying Templates

Templates are located in the `Templates/` directory. Each template has:
- `project.yml` - XcodeGen project configuration
- Source files in `PROJECT_NAME/` directory

The `create-project.sh` script replaces `PROJECT_NAME` placeholder with your actual project name.

### Adding New Templates

1. Create a new directory in `Templates/`
2. Add `project.yml` configuration
3. Add source files with `PROJECT_NAME` placeholders
4. Update `create-project.sh` to support the new template

## Troubleshooting

### "xcodegen: command not found"

Install xcodegen:
```bash
brew install xcodegen
```

### Build errors about missing modules

Ensure you're building from the workspace file (`.xcworkspace`), not the project file (`.xcodeproj`).

### Template not found

Check that you're using the correct template name: `basic`, `tabbar`, or `navigation`.

## License

This project is part of the AppFactory framework.
