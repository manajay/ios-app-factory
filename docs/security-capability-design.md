# App 工厂安全能力设计 — Signal iOS + 中国银行双方向融合

> 综合 Signal iOS (端到端加密通信) 和中国银行 App (金融安全) 的安全架构，
> 设计 App 工厂的模块化安全能力层。

---

## 一、两大方向安全策略对比

| 维度 | Signal iOS | 中国银行 App | App 工厂策略 |
|------|-----------|-------------|-------------|
| **加密存储** | SQLCipher + 每附件独立 AES-256 | 加密存储 + 敏感数据脱敏 | ✅ 采用 Signal 方案 |
| **网络传输** | TLS 信任锚替换 + SPKI 拒绝名单 | SSL Pinning (证书固定) + 国密 | ✅ 融合两者 |
| **密钥管理** | 48字节随机Key → Keychain, 无KDF | 安全SDK + 设备注册分发 | ✅ Signal 方案 + 可选KDF |
| **认证** | Face ID/TouchID (系统原生), 无自定义PIN | MFA + 生物识别 + 蓝牙Key + OTP | ✅ 融合: 生物识别 + 可选PIN |
| **越狱检测** | ❌ 不做 | ✅ 必做 | 🔧 可选模块 |
| **安全键盘** | ❌ 不做 (用系统安全输入) | ✅ 随机安全键盘 | 🔧 可选模块 (银行需要) |
| **防截屏** | iOS 27+ UITextField hack | ✅ 防截屏/录屏 | ✅ 采用两者 |
| **请求签名** | ❌ 不做 | ✅ RSA/HMAC + 防重放 | 🔧 可选模块 |
| **反调试** | ❌ 不做 | ✅ 反调试 | 🔧 可选模块 |
| **启动安全** | ReadyFlag + 严格初始化顺序 | 安全SDK先行初始化 | ✅ 采用 Signal 方案 |
| **输入净化** | StringSanitizer (防zalgo) | 输入验证 | ✅ 采用 Signal 方案 |

---

## 二、安全模块架构

```
Packages/Core/Sources/SecurityKit/        ← 新增安全包
├── Crypto/
│   ├── CryptoProvider.swift              # 加密协议抽象
│   ├── AESCryptoProvider.swift           # AES-256-CBC/GCM 实现
│   ├── HMACProvider.swift                # HMAC-SHA256
│   └── SMcryptoProvider.swift            # 国密 SM2/SM3/SM4 (可选)
├── Storage/
│   ├── EncryptedDatabase.swift           # SQLCipher 加密数据库 (借鉴 Signal)
│   ├── EncryptedFileStore.swift          # 文件级加密 (借鉴 Signal 附件加密)
│   └── KeychainManager.swift             # 增强 Keychain (密钥分层)
├── Network/
│   ├── SSLPinningDelegate.swift          # SSL Pinning (信任锚替换, 借鉴 Signal)
│   ├── SPKIRejection.swift               # SPKI 拒绝名单 (借鉴 Signal)
│   ├── RequestSigner.swift               # 请求签名 (借鉴银行)
│   └── DeviceFingerprint.swift           # 设备指纹 (借鉴银行)
├── Auth/
│   ├── BiometricAuth.swift               # 生物识别 (借鉴 Signal)
│   ├── ScreenLock.swift                  # 屏幕锁 (借鉴 Signal)
│   └── SessionManager.swift              # 会话管理 + 自动过期
├── Input/
│   ├── SecureTextField.swift             # 安全输入框 (防AutoFill, 借鉴 Signal)
│   ├── SecurityKeyboard.swift            # 随机安全键盘 (借鉴银行)
│   └── StringSanitizer.swift             # 输入净化 (借鉴 Signal)
├── Protection/
│   ├── ScreenshotBlocker.swift           # 防截屏 (iOS 27+ UITextField hack, 借鉴 Signal)
│   ├── JailbreakDetector.swift           # 越狱检测 (借鉴银行)
│   └── AntiDebugger.swift               # 反调试 (借鉴银行)
├── Form/
│   ├── FormValidator.swift               # 表单验证引擎
│   ├── FormField.swift                   # 字段定义 + 规则
│   └── FormViewController.swift          # 动态表单 UI
└── Lifecycle/
    ├── SecurityBootstrapper.swift         # 安全初始化顺序 (借鉴 Signal AppReadiness)
    └── ReadyFlag.swift                   # 线程安全一次性回调队列 (借鉴 Signal)
```

---

## 三、核心设计 (借鉴 Signal iOS)

### 3.1 分层加密 — 数据库 + 文件双层防护

```
Signal 方案:
  iOS Keychain (48字节随机Key)
       ↓
  SQLCipher 数据库 (AES-256 全库加密)
       ↓  内层
  附件独立加密 (AES-256-CBC + HMAC-SHA256, 每文件 64 字节密钥)

App 工厂实现:
  KeychainManager.generateDatabaseKey() → 48 bytes → Keychain
       ↓
  EncryptedDatabase.open() → PRAGMA key → GRDB + SQLCipher
       ↓
  EncryptedFileStore.save(data:) → AES-256-GCM → 磁盘
```

**关键设计决策 (来自 Signal)**:
- 数据库密钥: 48字节随机数, 不用 KDF (安全性完全依赖 Keychain)
- Keychain 属性: `AfterFirstUnlockThisDeviceOnly` (不iCloud同步)
- 附件密钥: 存在加密数据库内 (层叠防御)
- 文件加密: AES-256-GCM + 随机 IV + bucket padding (隐藏文件大小)

### 3.2 网络安全 — 信任锚替换 + SPKI 拒绝

```swift
// 借鉴 Signal 的 HttpSecurityPolicy, 不用传统 hash pinning
public final class SSLPinningDelegate: NSObject, URLSessionDelegate {
    private let pinnedCertificates: [SecCertificate]
    private let rejectedSPKIs: Set<Data>  // SHA-256 of SubjectPublicKeyInfo

    public func urlSession(
        _ session: URLSession,
        didReceive challenge: URLAuthenticationChallenge,
        completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void
    ) {
        guard challenge.protectionSpace.authenticationMethod == NSURLAuthenticationMethodServerTrust,
              let trust = challenge.protectionSpace.serverTrust else {
            completionHandler(.cancelAuthenticationChallenge, nil); return
        }
        // 1. 替换信任锚 (Signal 方案)
        SecTrustSetAnchorCertificates(trust, pinnedCertificates as CFArray)
        // 2. 标准证书链验证
        guard SecTrustEvaluateWithError(trust, nil) else {
            completionHandler(.cancelAuthenticationChallenge, nil); return
        }
        // 3. 检查 SPKI 拒绝名单 (Signal 方案)
        // ... 提取公钥 → SHA-256 → 比对拒绝名单
        completionHandler(.useCredential, URLCredential(trust: trust))
    }
}
```

### 3.3 防截屏 — iOS 27+ UITextField Hack

```swift
// 直接借鉴 Signal 的 ScreenshotBlocking
public enum ScreenshotBlocker {
    /// 对任意 UIView 启用截屏防护 (iOS 27+)
    /// 原理: 利用 UITextField.isSecureTextEntry 的内容涂黑机制
    @available(iOS 27.0, *)
    public static func setBlocksScreenshots(_ blocks: Bool, on view: UIView) {
        let textField = UITextField()
        // 找到 UITextField 内部的 TextLayoutCanvasView
        // 将目标 view 的 layer 替换进去
        // 切换 isSecureTextEntry 触发 redact 标记
        // 恢复原始 layer
    }
}
```

### 3.4 ReadyFlag — 安全启动顺序

```swift
// 直接借鉴 Signal 的 ReadyFlag
public final class ReadyFlag {
    private let lock = NSLock()
    private var isSet = false
    private var tasks: [() -> Void] = []

    public func set() {
        lock.lock()
        guard !isSet else { lock.unlock(); return }
        isSet = true
        let drained = tasks; tasks = []
        lock.unlock()
        // 25ms 间隔调度, 防止主线程 stampede (Signal 设计)
        for (i, task) in drained.enumerated() {
            DispatchQueue.main.asyncAfter(deadline: .now() + Double(i) * 0.025) { task() }
        }
    }

    public func runNowOrWhenReady(_ task: @escaping () -> Void) {
        lock.lock()
        if isSet { lock.unlock(); task(); return }
        tasks.append(task)
        lock.unlock()
    }
}
```

**安全启动顺序 (Signal 方案)**:
```
Keychain 初始化 → 清理残留传输 → 数据库密钥获取 → 数据库打开
→ Schema 迁移 → 服务构建 → 数据迁移 → 注册验证
```

---

## 四、银行特色模块 (中国银行方向)

### 4.1 随机安全键盘

```swift
// 银行方向独有 — Signal 不做这个
public final class SecurityKeyboard: UIView {
    public enum Layout { case numbers, letters, mixed }

    private var keys: [Character] = []
    private var onInput: ((String) -> Void)?

    /// 每次显示时随机打乱键位
    public func show() {
        keys = shuffleKeys()
        layoutKeys()  // 重绘键盘
    }

    private func shuffleKeys() -> [Character] {
        var arr = Array("0123456789")
        for i in stride(from: arr.count - 1, through: 1, by: -1) {
            let j = Int.random(in: 0...i)
            arr.swapAt(i, j)
        }
        return arr
    }
}
```

### 4.2 请求签名 + 防重放

```swift
// 银行方向独有 — 借鉴银行 API 安全规范
public struct RequestSigner: NetworkInterceptor {
    private let keyProvider: () -> SecKey?

    public func adapt(_ request: URLRequest) async throws -> URLRequest {
        var request = request
        // 1. 时间戳 (防重放)
        let timestamp = String(Int(Date().timeIntervalSince1970))
        request.setValue(timestamp, forHTTPHeaderField: "X-Timestamp")
        // 2. Nonce (防重放)
        let nonce = UUID().uuidString
        request.setValue(nonce, forHTTPHeaderField: "X-Nonce")
        // 3. 签名 (参数排序 → HMAC/RSA)
        let signature = try sign(request: request, timestamp: timestamp, nonce: nonce)
        request.setValue(signature, forHTTPHeaderField: "X-Signature")
        return request
    }
}
```

### 4.3 设备指纹

```swift
// 银行方向独有
public struct DeviceFingerprint {
    public static func generate() -> String {
        var components: [String] = []
        // 硬件标识
        components.append(UIDevice.current.identifierForVendor?.uuidString ?? "")
        // 设备信息
        var systemInfo = utsname()
        uname(&systemInfo)
        let model = withUnsafePointer(to: &systemInfo.machine) {
            $0.withMemoryRebound(to: CChar.self, capacity: 1) { String(cString: $0) }
        }
        components.append(model)
        // 系统版本
        components.append(UIDevice.current.systemVersion)
        // 屏幕尺寸
        let screen = UIScreen.main
        components.append("\(screen.bounds.size.width)x\(screen.bounds.size.height)")
        // 时区
        components.append(TimeZone.current.identifier)
        // Hash → 指纹
        return SHA256.hash(components.joined(separator: "|"))
    }
}
```

### 4.4 越狱检测

```swift
// 银行方向独有 — Signal 不做
public enum JailbreakDetector {
    public static func isJailbroken() -> Bool {
        #if targetEnvironment(simulator)
        return false
        #else
        // 1. 检查可疑路径
        let paths = [
            "/Applications/Cydia.app",
            "/usr/sbin/sshd",
            "/bin/bash",
            "/usr/bin/ssh",
            "/Library/MobileSubstrate/MobileSubstrate.dylib",
            "/etc/apt"
        ]
        if paths.contains(where: { FileManager.default.fileExists(atPath: $0) }) {
            return true
        }
        // 2. 检查能否打开 Cydia URL scheme
        if let url = URL(string: "cydia://"), UIApplication.shared.canOpenURL(url) {
            return true
        }
        // 3. 检查能否写入系统目录
        let testPath = "/private/jailbreak_test"
        do {
            try "test".write(toFile: testPath, atomically: true, encoding: .utf8)
            try FileManager.default.removeItem(atPath: testPath)
            return true
        } catch {
            return false
        }
        #endif
    }
}
```

---

## 五、FormKit — 动态表单 (银行核心)

```
Packages/Core/Sources/FormKit/
├── FormField.swift          # 字段类型 (text/number/date/select/etc.)
├── ValidationRule.swift     # 验证规则 (required/min/max/regex/custom)
├── FormSchema.swift         # 表单 Schema (JSON 可配置)
├── FormValidator.swift      # 验证引擎
├── FormViewController.swift # 动态表单 UI (UITableView 驱动)
└── FormFieldCell.swift      # 字段 Cell (各类输入控件)
```

**设计要点**:
- Schema 可由后端 JSON 下发 (银行 H5 动态化思路)
- 支持条件显示 (字段 A 值=X 时显示字段 B)
- 支持字段联动 (字段 A 变化时自动填充字段 B)
- 内置银行常用字段: 银行卡号(Luhn校验)、手机号、身份证、金额

---

## 六、实施路线 (Phase F 细化)

| ID | 任务 | 来源 | 预估 | 优先级 |
|----|------|------|------|-------|
| F1a | ReadyFlag + SecurityBootstrapper | Signal | 2 天 | P0 |
| F1b | CryptoProvider (AES-256 + HMAC) | Signal | 2 天 | P0 |
| F1c | KeychainManager (密钥分层) | Signal | 1 天 | P0 |
| F1d | EncryptedDatabase (SQLCipher) | Signal | 3 天 | P0 |
| F1e | SSLPinningDelegate + SPKI 拒绝 | Signal | 2 天 | P0 |
| F1f | BiometricAuth + ScreenLock | Signal | 2 天 | P1 |
| F1g | ScreenshotBlocker (iOS 27+) | Signal | 1 天 | P1 |
| F1h | StringSanitizer + SecureTextField | Signal | 1 天 | P1 |
| F2a | SecurityKeyboard (随机键盘) | 银行 | 3 天 | P1 |
| F2b | RequestSigner (签名 + 防重放) | 银行 | 2 天 | P1 |
| F2c | DeviceFingerprint | 银行 | 2 天 | P1 |
| F2d | JailbreakDetector | 银行 | 1 天 | P1 |
| F3 | FormKit (动态表单 + 验证) | 银行 | 5 天 | P1 |
| F4 | SMcryptoProvider (国密) | 银行 | 3 天 | P2 |
| F5 | AntiDebugger | 银行 | 1 天 | P2 |

---

## 七、与现有 App 工厂集成

```
现有 Core Package                    新增 SecurityKit
┌──────────────────┐                ┌──────────────────┐
│ DI (Container)   │◄──────────────│ KeychainManager  │
│ Networking       │◄──────────────│ SSLPinning       │
│ (Interceptor)    │                │ RequestSigner    │
│ Persistence      │◄──────────────│ EncryptedDB      │
│ (GRDB)           │                │                  │
│ ReactiveKit      │                │ CryptoProvider   │
│ LaunchKit        │◄──────────────│ SecurityBootstr. │
│ Keychain         │──── 增强 ────►│                  │
│ AppState         │                │ BiometricAuth   │
│                  │                │ ScreenLock      │
└──────────────────┘                └──────────────────┘
```

**集成点**:
1. `NetworkInterceptor` ← `RequestSigner` / `SSLPinningDelegate`
2. `GRDBDatabase` ← `EncryptedDatabase` (SQLCipher 增强)
3. `KeychainStore` ← `KeychainManager` (密钥分层)
4. `LaunchKit` ← `SecurityBootstrapper` (安全初始化顺序)
5. `DI Container` ← 所有安全服务注册

---

## 八、参考资源

| 来源 | 文件/模块 | 借鉴点 |
|------|----------|--------|
| Signal iOS | `HttpSecurityPolicy.swift` | TLS 信任锚替换 + SPKI 拒绝 |
| Signal iOS | `GRDBDatabaseStorageAdapter.swift` | SQLCipher 加密数据库 |
| Signal iOS | `Cryptography.swift` | 附件级 AES-256-CBC + HMAC |
| Signal iOS | `ReadyFlag.swift` | 线程安全启动回调队列 |
| Signal iOS | `ScreenshotBlocking.swift` | iOS 27+ 防截屏 |
| Signal iOS | `LocalDeviceAuthentication.swift` | 生物识别封装 |
| Signal iOS | `StringSanitizer.swift` | 输入净化 (防 zalgo) |
| Signal iOS | `AppSetup.swift` | 安全初始化流水线 |
| 中国银行 | 安全键盘 | 随机化键盘布局 |
| 中国银行 | API 签名 | RSA/HMAC + timestamp + nonce |
| 中国银行 | 设备指纹 | 多维度设备标识 |
| 中国银行 | 越狱检测 | 路径检测 + URL Scheme |
| 中国银行 | 国密算法 | SM2/SM3/SM4 合规加密 |
