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


def show_architecture(project_root: Path, as_json: bool = False):
    """显示项目架构概览"""
    packages_dir = project_root / 'Packages'
    apps_dir = project_root / 'Apps'
    
    all_targets = []
    
    # 解析 Packages/
    if packages_dir.exists():
        for package_dir in sorted(packages_dir.iterdir()):
            if not package_dir.is_dir():
                continue
            package_swift = package_dir / 'Package.swift'
            if not package_swift.exists():
                continue
            package_name, targets, _ = parse_package_swift(package_swift)
            all_targets.extend(targets)
    
    # 解析 Apps/
    if apps_dir.exists():
        for app_dir in sorted(apps_dir.iterdir()):
            if not app_dir.is_dir():
                continue
            # Apps 下可能是 .xcodeproj，暂时跳过
            pass
    
    # 分类模块
    categories = {
        'Foundation': [],  # 纯工具，无 UI
        'Core': [],        # 核心业务逻辑
        'Shared': [],      # 跨功能共享
        'Feature': [],     # 具体功能
        'Debug': [],       # 调试工具
        'Test': [],        # 测试目标
    }
    
    for t in all_targets:
        if t.is_test:
            categories['Test'].append(t.name)
        elif 'Debug' in t.name or 'Inspector' in t.name:
            categories['Debug'].append(t.name)
        elif t.name.endswith('Utils') or t.name.endswith('Helpers'):
            categories['Foundation'].append(t.name)
        elif t.name.endswith('Core') or t.name.endswith('Kit'):
            categories['Core'].append(t.name)
        elif t.name.startswith('Shared'):
            categories['Shared'].append(t.name)
        else:
            categories['Feature'].append(t.name)
    
    # 构建依赖图
    dep_graph = {}
    all_names = {t.name for t in all_targets}
    for t in all_targets:
        if not t.is_test:
            dep_graph[t.name] = sorted(t.dependencies & all_names)
    
    if as_json:
        output = {
            'categories': categories,
            'dependency_graph': dep_graph,
            'stats': {
                'total_modules': len(all_targets),
                'by_category': {k: len(v) for k, v in categories.items()}
            }
        }
        print(json.dumps(output, indent=2))
    else:
        print("=" * 60)
        print("iOS App Factory - 架构概览")
        print("=" * 60)
        print()
        
        for category, modules in categories.items():
            if modules:
                print(f"📦 {category} ({len(modules)})")
                for m in sorted(modules):
                    print(f"   • {m}")
                print()
        
        print("=" * 60)
        print("依赖关系图")
        print("=" * 60)
        print()
        
        for module, deps in sorted(dep_graph.items()):
            if deps:
                print(f"{module} → {', '.join(deps)}")
        
        print()
        print(f"总计: {len(all_targets)} 个模块")


def show_module_detail(project_root: Path, module_name: str, as_json: bool = False):
    """显示模块详情"""
    packages_dir = project_root / 'Packages'
    
    all_targets = []
    
    # 解析所有 Package.swift
    if packages_dir.exists():
        for package_dir in sorted(packages_dir.iterdir()):
            if not package_dir.is_dir():
                continue
            package_swift = package_dir / 'Package.swift'
            if not package_swift.exists():
                continue
            package_name, targets, _ = parse_package_swift(package_swift)
            all_targets.extend(targets)
    
    # 查找目标模块
    target = None
    for t in all_targets:
        if t.name == module_name:
            target = t
            break
    
    if not target:
        print(f"❌ 模块 '{module_name}' 未找到")
        sys.exit(1)
    
    # 查找被哪些模块依赖
    all_names = {t.name for t in all_targets}
    depended_by = []
    for t in all_targets:
        if not t.is_test and target.name in t.dependencies:
            depended_by.append(t.name)
    
    # 查找模块的 README 或描述
    package_dir = packages_dir / target.package
    readme_path = package_dir / 'README.md'
    description = ""
    if readme_path.exists():
        try:
            content = readme_path.read_text()
            # 提取第一行非空非标题文本
            for line in content.split('\n'):
                line = line.strip()
                if line and not line.startswith('#'):
                    description = line
                    break
        except Exception:
            pass
    
    if as_json:
        output = {
            'name': target.name,
            'package': target.package,
            'path': target.path,
            'description': description,
            'dependencies': sorted(target.dependencies & all_names),
            'external_deps': sorted(target.external_deps),
            'depended_by': sorted(depended_by),
            'is_test': target.is_test
        }
        print(json.dumps(output, indent=2))
    else:
        print("=" * 60)
        print(f"模块详情: {target.name}")
        print("=" * 60)
        print()
        
        if description:
            print(f"📝 描述: {description}")
            print()
        
        print(f"📦 所属包: {target.package}")
        print(f"📂 路径: {target.path}")
        print()
        
        deps = sorted(target.dependencies & all_names)
        if deps:
            print(f"🔗 依赖 ({len(deps)}):")
            for d in deps:
                print(f"   • {d}")
        else:
            print("🔗 依赖: 无")
        print()
        
        ext_deps = sorted(target.external_deps)
        if ext_deps:
            print(f"📚 外部依赖 ({len(ext_deps)}):")
            for d in ext_deps:
                print(f"   • {d}")
            print()
        
        if depended_by:
            print(f"👆 被依赖 ({len(depended_by)}):")
            for d in sorted(depended_by):
                print(f"   • {d}")
        else:
            print("👆 被依赖: 无")


def suggest_module_location(project_root: Path, feature_description: str, as_json: bool = False):
    """建议功能放置位置"""
    packages_dir = project_root / 'Packages'
    
    all_targets = []
    
    # 解析所有 Package.swift
    if packages_dir.exists():
        for package_dir in sorted(packages_dir.iterdir()):
            if not package_dir.is_dir():
                continue
            package_swift = package_dir / 'Package.swift'
            if not package_swift.exists():
                continue
            package_name, targets, _ = parse_package_swift(package_swift)
            all_targets.extend(targets)
    
    # 分析功能描述，判断性质
    feature_lower = feature_description.lower()
    
    # 判断规则
    is_ui = any(kw in feature_lower for kw in ['界面', 'ui', 'view', '页面', '展示', '显示', '界面', '视图'])
    is_logic = any(kw in feature_lower for kw in ['逻辑', 'logic', '处理', '计算', '分析'])
    is_util = any(kw in feature_lower for kw in ['工具', 'util', 'helper', '辅助', '格式化'])
    is_debug = any(kw in feature_lower for kw in ['调试', 'debug', '测试', 'inspect', '诊断'])
    is_network = any(kw in feature_lower for kw in ['网络', 'network', 'api', 'http', '请求'])
    is_data = any(kw in feature_lower for kw in ['数据', 'data', 'model', '存储', '数据库'])
    
    # 建议逻辑
    suggestions = []
    
    if is_debug:
        # 调试功能 → Debug 包
        debug_modules = [t.name for t in all_targets if 'Debug' in t.name or 'Inspector' in t.name]
        if debug_modules:
            suggestions.append({
                'module': debug_modules[0],
                'reason': '调试/诊断功能应该放在 Debug 模块',
                'confidence': 'high'
            })
        else:
            suggestions.append({
                'module': '新建 Debug 模块',
                'reason': '未找到现有 Debug 模块，建议新建',
                'confidence': 'medium'
            })
    
    elif is_util:
        # 工具功能 → Foundation 层
        util_modules = [t.name for t in all_targets if t.name.endswith('Utils') or t.name.endswith('Helpers')]
        if util_modules:
            suggestions.append({
                'module': util_modules[0],
                'reason': '工具/辅助功能应该放在 Foundation 层',
                'confidence': 'high'
            })
        else:
            suggestions.append({
                'module': '新建 Utils 模块',
                'reason': '未找到现有工具模块，建议新建',
                'confidence': 'medium'
            })
    
    elif is_ui:
        # UI 功能 → Feature 层（独立 UI 模块）
        suggestions.append({
            'module': f'新建 {feature_description.split()[0]}UI 模块',
            'reason': 'UI 功能应该放在独立的 UI 模块，不依赖其他 UI 模块',
            'confidence': 'high'
        })
        suggestions.append({
            'module': '参考架构原则',
            'reason': 'UI 模块之间不能互相依赖，通过 Hook 实现松耦合',
            'confidence': 'info'
        })
    
    elif is_network or is_data:
        # 网络/数据功能 → Core 层
        core_modules = [t.name for t in all_targets if t.name.endswith('Core') or t.name.endswith('Kit')]
        if core_modules:
            suggestions.append({
                'module': core_modules[0],
                'reason': '网络/数据功能属于核心业务逻辑，应该放在 Core 层',
                'confidence': 'high'
            })
        else:
            suggestions.append({
                'module': '新建 Core 模块',
                'reason': '未找到现有 Core 模块，建议新建',
                'confidence': 'medium'
            })
    
    else:
        # 默认建议
        suggestions.append({
            'module': '需要进一步分析',
            'reason': '无法从描述判断功能性质，建议提供更多细节',
            'confidence': 'low'
        })
    
    # 通用建议
    suggestions.append({
        'module': '架构原则',
        'reason': '依赖方向：App → Feature → Shared → Core → Foundation',
        'confidence': 'info'
    })
    suggestions.append({
        'module': '架构原则',
        'reason': 'UI 模块之间不能互相依赖',
        'confidence': 'info'
    })
    
    if as_json:
        output = {
            'feature': feature_description,
            'analysis': {
                'is_ui': is_ui,
                'is_logic': is_logic,
                'is_util': is_util,
                'is_debug': is_debug,
                'is_network': is_network,
                'is_data': is_data
            },
            'suggestions': suggestions
        }
        print(json.dumps(output, indent=2))
    else:
        print("=" * 60)
        print(f"功能放置建议: {feature_description}")
        print("=" * 60)
        print()
        
        print("🔍 功能分析:")
        print(f"   UI 功能: {'✓' if is_ui else '✗'}")
        print(f"   业务逻辑: {'✓' if is_logic else '✗'}")
        print(f"   工具/辅助: {'✓' if is_util else '✗'}")
        print(f"   调试/诊断: {'✓' if is_debug else '✗'}")
        print(f"   网络/API: {'✓' if is_network else '✗'}")
        print(f"   数据/存储: {'✓' if is_data else '✗'}")
        print()
        
        print("💡 建议:")
        for i, s in enumerate(suggestions, 1):
            confidence_icon = {'high': '🟢', 'medium': '🟡', 'low': '🔴', 'info': 'ℹ️'}.get(s['confidence'], '⚪')
            print(f"   {i}. {confidence_icon} {s['module']}")
            print(f"      理由: {s['reason']}")
        print()


def main():
    parser = argparse.ArgumentParser(description='ios-app-factory dependency linter')
    parser.add_argument('--json', action='store_true', help='Output as JSON')
    parser.add_argument('--package', type=str, help='Only check specific package')
    parser.add_argument('--architecture', action='store_true', help='Show architecture overview')
    parser.add_argument('--module', type=str, help='Show module details')
    parser.add_argument('--suggest', type=str, help='Suggest module location for a feature')
    args = parser.parse_args()
    
    project_root = Path(__file__).parent.parent
    
    # 处理新参数
    if args.architecture:
        show_architecture(project_root, args.json)
        sys.exit(0)
    
    if args.module:
        show_module_detail(project_root, args.module, args.json)
        sys.exit(0)
    
    if args.suggest:
        suggest_module_location(project_root, args.suggest, args.json)
        sys.exit(0)
    
    # 原有的依赖检查逻辑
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
