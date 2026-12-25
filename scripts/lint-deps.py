#!/usr/bin/env python3
"""
ios-app-factory 依赖规则检查工具

检查 Packages/ 下所有 Swift Package 的 target 依赖规则：
1. target 间不能有循环依赖
2. 每个 target 只声明实际使用的依赖（检测未使用的依赖声明）
3. 检测未声明的 import（源码 import 了但 Package.swift 没声明）

用法：
    python3 scripts/lint-deps.py
    python3 scripts/lint-deps.py --json
    python3 scripts/lint-deps.py --package Core
"""

import re
import sys
import json
import argparse
from pathlib import Path
from typing import Set, Dict, List, Tuple, Optional
from dataclasses import dataclass, field


@dataclass
class TargetInfo:
    """一个 target 的信息"""
    name: str
    package: str  # 所属 Package 名称
    path: str  # 源码路径
    dependencies: Set[str] = field(default_factory=set)  # 声明的依赖（内部 target 名）
    external_deps: Set[str] = field(default_factory=set)  # 外部依赖（第三方库）
    is_test: bool = False


@dataclass
class Violation:
    """违规记录"""
    level: str  # "error" | "warning"
    rule: str  # 规则名
    target: str
    message: str


# 系统框架和标准库（不需要声明依赖）
SYSTEM_MODULES = {
    'Foundation', 'UIKit', 'SwiftUI', 'Combine', 'CoreData',
    'CoreGraphics', 'CoreLocation', 'Security', 'Network',
    'SystemConfiguration', 'WebKit', 'SafariServices',
    'MessageUI', 'MapKit', 'AVFoundation', 'AVKit',
    'AudioToolbox', 'CoreAudio', 'CoreMedia', 'CoreVideo',
    'CoreImage', 'CoreText', 'ImageIO', 'MobileCoreServices',
    'UniformTypeIdentifiers', 'LocalAuthentication',
    'CryptoKit', 'Crypto', 'UserNotifications',
    'NotificationCenter', 'EventKit', 'EventKitUI',
    'Contacts', 'ContactsUI', 'AddressBook', 'AddressBookUI',
    'Photos', 'PhotosUI', 'CameraKit', 'MediaPlayer',
    'StoreKit', 'StoreKitUI', 'PassKit', 'HealthKit',
    'HomeKit', 'CoreBluetooth', 'CoreMotion', 'CoreNFC',
    'CoreSpotlight', 'CoreTelephony', 'CoreWLAN',
    'MultipeerConnectivity', 'NearbyInteraction',
    'NaturalLanguage', 'Speech', 'Vision', 'CreateML',
    'CreateMLComponents', 'Metal', 'MetalKit', 'MetalPerformanceShaders',
    'SceneKit', 'SpriteKit', 'GameplayKit', 'RealityKit',
    'ARKit', 'VRKit', 'GameController', 'GameCenter',
    'ReplayKit', 'CloudKit', 'FileProvider', 'FileProviderUI',
    'QuickLook', 'QuickLookUI', 'PDFKit', 'PencilKit',
    'BackgroundTasks', 'AuthenticationServices',
    'DeviceCheck', 'AppTrackingTransparency', 'AdSupport',
    'BusinessChat', 'CallKit', 'Intents', 'IntentsUI',
    'LinkPresentation', 'NetworkExtension', 'PushKit',
    'SiriKit', 'WidgetKit', 'AppClip', 'AppIntents',
    'Swift', 'SwiftUI', 'Observation', 'RegexBuilder',
    'Dispatch', 'os', 'ObjectiveC', 'XCTest',
    'XCTAutomationSupport', 'Testing',
    # C/ObjC 模块
    'Darwin', 'Glibc', 'SwiftOnoneSupport',
    '_Concurrency', '_StringProcessing',
}


def parse_package_swift(package_path: Path) -> Tuple[str, List[TargetInfo], Dict[str, str]]:
    """
    解析 Package.swift，提取 target 信息
    
    返回: (package_name, targets, external_packages)
    external_packages: {package_key: product_name} 用于映射外部依赖
    """
    content = package_path.read_text()
    
    # 提取包名
    name_match = re.search(r'name:\s*"([^"]+)"', content)
    package_name = name_match.group(1) if name_match else package_path.parent.name
    
    # 提取外部包依赖
    # .package(url: "https://github.com/Alamofire/Alamofire.git", from: "5.9.0")
    # .package(path: "../Core")
    external_packages = {}
    for match in re.finditer(r'\.package\s*\(\s*(?:url:\s*"([^"]+)"|path:\s*"([^"]+)")', content):
        url = match.group(1) or ''
        path = match.group(2) or ''
        if url:
            # 从 URL 提取包名
            pkg_name = url.rstrip('/').split('/')[-1].replace('.git', '')
            external_packages[pkg_name] = pkg_name
        elif path:
            # 本地包
            local_name = Path(path).name
            external_packages[local_name] = local_name
    
    # 提取 targets
    targets = []
    
    # 匹配 .target(...) 和 .testTarget(...)
    # 需要处理嵌套括号
    target_pattern = r'\.(target|testTarget)\s*\('
    
    for match in re.finditer(target_pattern, content):
        is_test = match.group(1) == 'testTarget'
        start = match.end()
        
        # 找到匹配的右括号
        depth = 1
        pos = start
        while pos < len(content) and depth > 0:
            if content[pos] == '(':
                depth += 1
            elif content[pos] == ')':
                depth -= 1
            pos += 1
        
        target_block = content[start:pos-1]
        
        # 提取 name
        name_match = re.search(r'name:\s*"([^"]+)"', target_block)
        if not name_match:
            continue
        target_name = name_match.group(1)
        
        # 提取 path
        path_match = re.search(r'path:\s*"([^"]+)"', target_block)
        target_path = path_match.group(1) if path_match else f'Sources/{target_name}'
        
        # 提取 dependencies
        deps_match = re.search(r'dependencies:\s*\[(.*?)\]', target_block, re.DOTALL)
        internal_deps = set()
        external_deps = set()
        
        if deps_match:
            deps_str = deps_match.group(1)
            
            # 简单字符串依赖: "ReactiveKit"
            for dep_match in re.finditer(r'"([^"]+)"', deps_str):
                dep_name = dep_match.group(1)
                internal_deps.add(dep_name)
            
            # .product(name: "xxx", package: "yyy") - 外部依赖
            for dep_match in re.finditer(r'\.product\s*\(\s*name:\s*"([^"]+)"\s*,\s*package:\s*"([^"]+)"', deps_str):
                product_name = dep_match.group(1)
                package_key = dep_match.group(2)
                external_deps.add(product_name)
                # 移除 internal_deps 中可能误加的
                internal_deps.discard(product_name)
        
        targets.append(TargetInfo(
            name=target_name,
            package=package_name,
            path=target_path,
            dependencies=internal_deps,
            external_deps=external_deps,
            is_test=is_test
        ))
    
    return package_name, targets, external_packages


def find_actual_imports(sources_dir: Path, target_path: str) -> Set[str]:
    """扫描 target 的源代码，提取实际 import 的模块"""
    full_path = sources_dir.parent / target_path
    if not full_path.exists():
        return set()
    
    imports = set()
    for swift_file in full_path.rglob('*.swift'):
        try:
            content = swift_file.read_text(encoding='utf-8', errors='ignore')
            for match in re.finditer(r'^import\s+(\w+)', content, re.MULTILINE):
                imports.add(match.group(1))
        except Exception:
            pass
    
    return imports


def detect_cycles(non_test_targets: List[TargetInfo]) -> List[List[str]]:
    """检测循环依赖"""
    # 构建邻接表
    graph = {}
    all_names = {t.name for t in non_test_targets}
    
    for t in non_test_targets:
        graph[t.name] = t.dependencies & all_names  # 只保留内部依赖
    
    cycles = []
    visited = set()
    rec_stack = set()
    
    def dfs(node, path):
        visited.add(node)
        rec_stack.add(node)
        path.append(node)
        
        for neighbor in graph.get(node, set()):
            if neighbor not in visited:
                dfs(neighbor, path)
            elif neighbor in rec_stack:
                cycle_start = path.index(neighbor)
                cycle = path[cycle_start:] + [neighbor]
                cycles.append(cycle)
        
        path.pop()
        rec_stack.remove(node)
    
    for target in graph:
        if target not in visited:
            dfs(target, [])
    
    return cycles


def check_undeclared_imports(
    non_test_targets: List[TargetInfo],
    package_dir: Path
) -> List[Violation]:
    """检查未声明的 import"""
    violations = []
    all_target_names = {t.name for t in non_test_targets}
    
    for target in non_test_targets:
        sources_dir = package_dir / target.path
        actual_imports = find_actual_imports(package_dir, target.path)
        
        for imp in actual_imports:
            # 跳过系统模块
            if imp in SYSTEM_MODULES:
                continue
            # 跳过第三方库（外部依赖）
            if imp in target.external_deps:
                continue
            # 检查是否是内部 target 但未声明
            if imp in all_target_names and imp not in target.dependencies and imp != target.name:
                violations.append(Violation(
                    level='error',
                    rule='undeclared_import',
                    target=target.name,
                    message=f"imports '{imp}' but not declared in dependencies"
                ))
    
    return violations


def check_unused_dependencies(
    non_test_targets: List[TargetInfo],
    package_dir: Path
) -> List[Violation]:
    """检查未使用的依赖声明"""
    violations = []
    all_target_names = {t.name for t in non_test_targets}
    
    for target in non_test_targets:
        actual_imports = find_actual_imports(package_dir, target.path)
        
        for dep in target.dependencies:
            if dep in all_target_names and dep not in actual_imports and dep != target.name:
                violations.append(Violation(
                    level='warning',
                    rule='unused_dependency',
                    target=target.name,
                    message=f"declares dependency on '{dep}' but doesn't import it"
                ))
    
    return violations


def check_cross_package_rules(
    all_targets: List[TargetInfo]
) -> List[Violation]:
    """检查跨包规则"""
    violations = []
    
    # 按包分组
    packages = {}
    for t in all_targets:
        packages.setdefault(t.package, []).append(t)
    
    # 检查 UI 包是否依赖其他 UI 包（跨包）
    # 这里简化为：检查是否有不合理的跨包依赖
    # 实际项目中可以根据需要添加更多规则
    
    return violations


def run_lint(project_root: Path, package_filter: Optional[str] = None) -> Tuple[List[Violation], Dict]:
    """运行所有检查"""
    packages_dir = project_root / 'Packages'
    
    if not packages_dir.exists():
        print(f"❌ Packages directory not found: {packages_dir}")
        sys.exit(1)
    
    all_targets = []
    all_cycles = []
    stats = {'packages': 0, 'targets': 0, 'test_targets': 0}
    
    # 解析所有 Package.swift
    for package_dir in sorted(packages_dir.iterdir()):
        if not package_dir.is_dir():
            continue
        
        package_swift = package_dir / 'Package.swift'
        if not package_swift.exists():
            continue
        
        if package_filter and package_dir.name != package_filter:
            continue
        
        package_name, targets, external_packages = parse_package_swift(package_swift)
        all_targets.extend(targets)
        stats['packages'] += 1
        
        for t in targets:
            if t.is_test:
                stats['test_targets'] += 1
            else:
                stats['targets'] += 1
    
    all_violations = []
    
    # 按包分别检查
    packages = {}
    for t in all_targets:
        packages.setdefault(t.package, []).append(t)
    
    for package_name, targets in packages.items():
        non_test = [t for t in targets if not t.is_test]
        package_dir = packages_dir / package_name
        
        # 1. 检测循环依赖
        cycles = detect_cycles(non_test)
        for cycle in cycles:
            all_violations.append(Violation(
                level='error',
                rule='circular_dependency',
                target=' -> '.join(cycle),
                message=f"circular dependency: {' -> '.join(cycle)}"
            ))
        
        # 2. 检查未声明的 import
        undeclared = check_undeclared_imports(non_test, package_dir)
        all_violations.extend(undeclared)
        
        # 3. 检查未使用的依赖
        unused = check_unused_dependencies(non_test, package_dir)
        all_violations.extend(unused)
    
    # 4. 跨包规则检查
    cross_pkg = check_cross_package_rules(all_targets)
    all_violations.extend(cross_pkg)
    
    return all_violations, stats


def main():
    parser = argparse.ArgumentParser(description='ios-app-factory dependency linter')
    parser.add_argument('--json', action='store_true', help='Output as JSON')
    parser.add_argument('--package', type=str, help='Only check specific package')
    args = parser.parse_args()
    
    project_root = Path(__file__).parent.parent
    violations, stats = run_lint(project_root, args.package)
    
    if args.json:
        output = {
            'stats': stats,
            'violations': [
                {
                    'level': v.level,
                    'rule': v.rule,
                    'target': v.target,
                    'message': v.message
                }
                for v in violations
            ]
        }
        print(json.dumps(output, indent=2))
    else:
        print("=" * 60)
        print("ios-app-factory Dependency Linter")
        print("=" * 60)
        print()
        print(f"Packages: {stats['packages']}")
        print(f"Targets: {stats['targets']} (+ {stats['test_targets']} test targets)")
        print()
        
        errors = [v for v in violations if v.level == 'error']
        warnings = [v for v in violations if v.level == 'warning']
        
        if errors:
            print(f"❌ Errors ({len(errors)}):")
            for v in errors:
                print(f"   [{v.rule}] {v.target}: {v.message}")
            print()
        
        if warnings:
            print(f"⚠️  Warnings ({len(warnings)}):")
            for v in warnings:
                print(f"   [{v.rule}] {v.target}: {v.message}")
            print()
        
        if not violations:
            print("✅ All dependency rules passed")
        else:
            print(f"Total: {len(errors)} errors, {len(warnings)} warnings")
    
    # 有 error 级别违规时退出码为 1
    has_errors = any(v.level == 'error' for v in violations)
    sys.exit(1 if has_errors else 0)


if __name__ == '__main__':
    main()
