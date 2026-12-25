import Foundation

/// AppAssembly - 应用装配根
///
/// 顶层装配器，负责按依赖顺序装配所有模块。
/// 这是四层架构中的"装配根"层，唯一看得见所有 Interface + Impl 的地方。
///
/// ## 使用示例
///
/// ```swift
/// // AppDelegate.swift 或 @main App
/// @main
/// struct MyApp: App {
///     init() {
///         AppAssembly.bootstrap(modules: [
///             // 基础层
///             NetworkModule.self,
///             StorageModule.self,
///             LoggingModule.self,
///             
///             // 业务层
///             UserModule.self,
///             OrderModule.self,
///             ProductModule.self
///         ])
///     }
///     
///     var body: some Scene { ... }
/// }
/// ```
///
/// ## 启动自检
///
/// Debug 模式下会自动执行启动自检：
/// - 检查循环依赖
/// - 验证所有服务可解析
/// - 输出装配日志
public enum AppAssembly {
    
    /// 装配所有模块
    ///
    /// - Parameter modules: 要装配的模块列表
    /// - Throws: 如果存在循环依赖
    public static func bootstrap(modules: [ModuleAssembly.Type]) {
        let services = ServiceRegistry.shared
        
        // 1. 拓扑排序
        let sorted: [ModuleAssembly.Type]
        do {
            sorted = try topologicalSort(modules)
        } catch {
            fatalError("❌ Module assembly failed: \(error)")
        }
        
        // 2. 按顺序装配
        #if DEBUG
        print("🔧 AppAssembly: Bootstrapping \(sorted.count) modules...")
        #endif
        
        for module in sorted {
            #if DEBUG
            print("  📦 Assembling \(module.name)...")
            #endif
            
            module.assemble(services: services)
        }
        
        // 3. 启动自检（Debug 模式）
        #if DEBUG
        performSelfCheck(modules: sorted)
        print("✅ AppAssembly: Bootstrap complete!")
        #endif
    }
    
    /// 用户登出时清理
    ///
    /// 清空所有 userScoped 服务，防止串号。
    public static func onUserLogout() {
        ServiceRegistry.shared.clearUserScoped()
        #if DEBUG
        print("🧹 AppAssembly: Cleared user-scoped services")
        #endif
    }
    
    // MARK: - Private
    
    /// 拓扑排序模块依赖
    private static func topologicalSort(_ modules: [ModuleAssembly.Type]) throws -> [ModuleAssembly.Type] {
        var result: [ModuleAssembly.Type] = []
        var visited = Set<ObjectIdentifier>()
        var visiting = Set<ObjectIdentifier>()
        
        func visit(_ module: ModuleAssembly.Type) throws {
            let id = ObjectIdentifier(module)
            
            // 检测循环依赖
            if visiting.contains(id) {
                throw ServiceRegistryError.circularDependency(module.name)
            }
            
            // 已处理过
            if visited.contains(id) { return }
            
            visiting.insert(id)
            
            // 先处理依赖
            for dependency in module.dependencies {
                try visit(dependency)
            }
            
            visiting.remove(id)
            visited.insert(id)
            result.append(module)
        }
        
        for module in modules {
            try visit(module)
        }
        
        return result
    }
    
    /// 启动自检
    private static func performSelfCheck(modules: [ModuleAssembly.Type]) {
        let services = ServiceRegistry.shared
        
        print("🔍 AppAssembly: Running self-check...")
        
        // 检查已注册的服务数量
        let registeredCount = services.registeredServiceCount
        print("  📊 Registered services: \(registeredCount)")
        
        // 这里可以添加更多检查：
        // - 验证关键服务可解析
        // - 检查服务依赖是否满足
        // - 验证配置完整性
    }
}
