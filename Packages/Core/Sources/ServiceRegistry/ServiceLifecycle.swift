/// ServiceLifecycle - 服务生命周期管理
///
/// 定义服务在 ServiceRegistry 中的生命周期策略。
///
/// ## 生命周期类型
///
/// ### singleton
/// 全局单例，应用启动时创建，应用结束时销毁。
/// 适用于：无状态的全局设施，如 Logger、Analytics。
///
/// ### userScoped
/// 绑定当前登录用户，登出时自动清空。
/// 适用于：与用户状态相关的服务，如 UserService、OrderService。
/// **重要**：用户登出时必须调用 `ServiceRegistry.clearUserScoped()` 防止串号。
///
/// ### transient
/// 每次解析时创建新实例。
/// 适用于：需要独立状态的服务，如 ViewModel、Request。
///
/// ## 使用示例
///
/// ```swift
/// // 注册单例服务
/// registry.register(LoggerService.self, lifecycle: .singleton) {
///     LoggerServiceImpl()
/// }
///
/// // 注册用户级服务
/// registry.register(UserService.self, lifecycle: .userScoped) {
///     UserServiceImpl(token: currentUser.token)
/// }
///
/// // 注册临时服务
/// registry.register(OrderViewModel.self, lifecycle: .transient) {
///     OrderViewModel()
/// }
/// ```
public enum ServiceLifecycle: Sendable {
    /// 全局单例，应用生命周期
    case singleton
    
    /// 绑定当前登录用户，登出时清空
    case userScoped
    
    /// 每次解析创建新实例
    case transient
}
