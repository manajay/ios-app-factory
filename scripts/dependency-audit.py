#!/usr/bin/env python3
"""
依赖审计工具 - 分析模块依赖关系，提供拆分建议

分析维度：
1. 依赖图（谁依赖谁）
2. 模块耦合度（被依赖次数）
3. 依赖深度
4. 拆分建议
"""

import re
import sys
import json
from pathlib import Path
from typing import Set, Dict, List, Tuple
from collections import defaultdict
from dataclasses import dataclass, field


@dataclass
class TargetInfo:
    """一个 target 的信息"""
    name: str
    package: str
    dependencies: Set[str] = field(default_factory=set)
    is_test: bool = False


def parse_package_swift(package_path: Path) -> Tuple[str, List[TargetInfo]]:
    """解析 Package.swift，提取 target 信息"""
    content = package_path.read_text()
    
    # 提取包名
    name_match = re.search(r'name:\s*"([^"]+)"', content)
    package_name = name_match.group(1) if name_match else package_path.parent.name
    
    # 提取 targets
    targets = []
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
        
        # 提取 dependencies
        deps_match = re.search(r'dependencies:\s*\[(.*?)\]', target_block, re.DOTALL)
        internal_deps = set()
        
        if deps_match:
            deps_str = deps_match.group(1)
            # 简单字符串依赖
            for dep_match in re.finditer(r'"([^"]+)"', deps_str):
                internal_deps.add(dep_match.group(1))
        
        targets.append(TargetInfo(
            name=target_name,
            package=package_name,
            dependencies=internal_deps,
            is_test=is_test
        ))
    
    return package_name, targets


def analyze_dependencies(project_root: Path) -> Dict:
    """分析所有依赖关系"""
    packages_dir = project_root / 'Packages'
    
    all_targets = []
    
    # 解析所有 Package.swift
    for package_dir in sorted(packages_dir.iterdir()):
        if not package_dir.is_dir():
            continue
        
        package_swift = package_dir / 'Package.swift'
        if not package_swift.exists():
            continue
        
        package_name, targets = parse_package_swift(package_swift)
        all_targets.extend(targets)
    
    # 过滤掉 test targets
    non_test_targets = [t for t in all_targets if not t.is_test]
    target_names = {t.name for t in non_test_targets}
    
    # 构建依赖图
    dependency_graph = {}
    for t in non_test_targets:
        # 只保留内部依赖
        internal_deps = t.dependencies & target_names
        dependency_graph[t.name] = {
            'package': t.package,
            'dependencies': list(internal_deps)
        }
    
    # 计算被依赖次数（入度）
    in_degree = defaultdict(int)
    for t_name, info in dependency_graph.items():
        for dep in info['dependencies']:
            in_degree[dep] += 1
    
    # 计算依赖深度（BFS）
    def calc_depth(target_name, visited=None):
        if visited is None:
            visited = set()
        if target_name in visited:
            return 0  # 循环依赖
        visited.add(target_name)
        
        deps = dependency_graph.get(target_name, {}).get('dependencies', [])
        if not deps:
            return 0
        return 1 + max(calc_depth(dep, visited.copy()) for dep in deps)
    
    depths = {name: calc_depth(name) for name in dependency_graph}
    
    # 按被依赖次数排序
    sorted_by_in_degree = sorted(
        dependency_graph.keys(),
        key=lambda x: in_degree.get(x, 0),
        reverse=True
    )
    
    return {
        'graph': dependency_graph,
        'in_degree': dict(in_degree),
        'depths': depths,
        'sorted_by_in_degree': sorted_by_in_degree,
        'total_targets': len(non_test_targets),
        'total_packages': len(set(t.package for t in non_test_targets))
    }


def generate_recommendations(analysis: Dict) -> List[Dict]:
    """生成拆分建议"""
    recommendations = []
    
    in_degree = analysis['in_degree']
    graph = analysis['graph']
    
    # 1. 识别 Hub 模块（被依赖次数 >= 3）
    hubs = [name for name, degree in in_degree.items() if degree >= 3]
    if hubs:
        recommendations.append({
            'type': 'hub_modules',
            'priority': 'high',
            'title': f'发现 {len(hubs)} 个 Hub 模块',
            'description': '这些模块被多个其他模块依赖，是架构的核心',
            'modules': hubs,
            'suggestion': '保持现状，这些模块应该稳定且向后兼容'
        })
    
    # 2. 识别孤立模块（无依赖且不被依赖）
    isolated = [
        name for name in graph.keys()
        if not graph[name]['dependencies'] and in_degree.get(name, 0) == 0
    ]
    if isolated:
        recommendations.append({
            'type': 'isolated_modules',
            'priority': 'low',
            'title': f'发现 {len(isolated)} 个孤立模块',
            'description': '这些模块既没有依赖也不被依赖，可能是工具类或实验性代码',
            'modules': isolated,
            'suggestion': '考虑是否需要保留，或合并到其他模块'
        })
    
    # 3. 识别深度依赖链（深度 >= 3）
    deep_chains = [name for name, depth in analysis['depths'].items() if depth >= 3]
    if deep_chains:
        recommendations.append({
            'type': 'deep_dependency_chains',
            'priority': 'medium',
            'title': f'发现 {len(deep_chains)} 个深度依赖链',
            'description': '这些模块的依赖链较深，可能影响编译时间和维护性',
            'modules': deep_chains,
            'suggestion': '考虑引入接口层或依赖注入，减少直接依赖'
        })
    
    # 4. 识别未使用的依赖声明
    unused_deps = []
    for target_name, info in graph.items():
        for dep in info['dependencies']:
            # 检查是否真的使用（这里简化处理，实际应该扫描源码）
            # 暂时不实现，由 lint-deps.py 处理
            pass
    
    # 5. 总体建议
    total_targets = analysis['total_targets']
    total_packages = analysis['total_packages']
    
    if total_targets > 30 and total_packages < 5:
        recommendations.append({
            'type': 'package_split',
            'priority': 'low',
            'title': '考虑包拆分',
            'description': f'当前 {total_packages} 个 Package 包含 {total_targets} 个 target',
            'suggestion': '当前结构可接受，等框架稳定后再考虑拆分'
        })
    
    return recommendations


def generate_report(project_root: Path) -> Dict:
    """生成完整审计报告"""
    analysis = analyze_dependencies(project_root)
    recommendations = generate_recommendations(analysis)
    
    return {
        'summary': {
            'total_packages': analysis['total_packages'],
            'total_targets': analysis['total_targets'],
            'total_dependencies': sum(len(info['dependencies']) for info in analysis['graph'].values())
        },
        'hub_modules': [
            {
                'name': name,
                'package': analysis['graph'][name]['package'],
                'in_degree': analysis['in_degree'].get(name, 0),
                'dependencies': analysis['graph'][name]['dependencies']
            }
            for name in analysis['sorted_by_in_degree'][:10]  # Top 10
        ],
        'dependency_depth': [
            {
                'name': name,
                'package': analysis['graph'][name]['package'],
                'depth': depth,
                'dependencies': analysis['graph'][name]['dependencies']
            }
            for name, depth in sorted(analysis['depths'].items(), key=lambda x: x[1], reverse=True)
            if depth > 0
        ],
        'recommendations': recommendations,
        'dependency_graph': analysis['graph']
    }


def main():
    project_root = Path(__file__).parent.parent
    report = generate_report(project_root)
    
    print("=" * 70)
    print("ios-app-factory 依赖审计报告")
    print("=" * 70)
    print()
    
    # 摘要
    print("## 摘要")
    print(f"- Package 数量: {report['summary']['total_packages']}")
    print(f"- Target 数量: {report['summary']['total_targets']}")
    print(f"- 依赖关系数量: {report['summary']['total_dependencies']}")
    print()
    
    # Hub 模块
    print("## Hub 模块（被依赖次数 Top 10）")
    for i, hub in enumerate(report['hub_modules'], 1):
        print(f"{i}. {hub['name']} ({hub['package']})")
        print(f"   被依赖 {hub['in_degree']} 次")
        if hub['dependencies']:
            print(f"   依赖: {', '.join(hub['dependencies'])}")
    print()
    
    # 依赖深度
    print("## 依赖深度（深度 > 0）")
    for item in report['dependency_depth'][:10]:
        print(f"- {item['name']} ({item['package']}): 深度 {item['depth']}")
    print()
    
    # 建议
    print("## 建议")
    for rec in report['recommendations']:
        priority_emoji = {'high': '🔴', 'medium': '🟡', 'low': '🟢'}.get(rec['priority'], '⚪')
        print(f"{priority_emoji} [{rec['priority'].upper()}] {rec['title']}")
        print(f"   {rec['description']}")
        print(f"   建议: {rec['suggestion']}")
        if 'modules' in rec:
            print(f"   模块: {', '.join(rec['modules'][:5])}")
            if len(rec['modules']) > 5:
                print(f"         ... 等 {len(rec['modules'])} 个")
        print()
    
    # 输出 JSON
    output_path = project_root / 'research' / 'dependency-audit-report.json'
    output_path.parent.mkdir(exist_ok=True)
    with open(output_path, 'w', encoding='utf-8') as f:
        json.dump(report, f, indent=2, ensure_ascii=False)
    
    print(f"详细报告已保存到: {output_path}")


if __name__ == '__main__':
    main()
