import Foundation
#if canImport(UIKit)
import UIKit
#endif

// MARK: - Social Share Provider Stubs
// These are protocol-only implementations. Actual SDK integration requires
// registering with each platform and including their SDKs.

/// Base class for social share providers.
public class SocialShareProvider: ShareProvider {

    public let platform: SharePlatform

    public init(platform: SharePlatform) {
        self.platform = platform
    }

    /// Whether the target app is installed.
    /// Override in subclasses to check actual app availability.
    public var isAppInstalled: Bool {
        // Stub: return false as SDK not integrated
        return false
    }

    public var isAvailable: Bool {
        return isAppInstalled
    }

    public func canShare(_ content: ShareContent) -> Bool {
        // Most social platforms support text and URLs
        switch content {
        case .text, .url, .image, .imageURL, .video:
            return true
        default:
            return false
        }
    }

    public func share(_ content: ShareContent, completion: @escaping (ShareResult) -> Void) {
        // Stub: SDK not integrated
        completion(.notSupported)
    }
}

// MARK: - WeChat

/// WeChat share provider stub.
/// Requires WeChat SDK integration and App ID registration.
public final class WeChatShareProvider: SocialShareProvider {

    /// WeChat App ID (register at https://open.weixin.qq.com)
    public var appID: String?

    public init() {
        super.init(platform: .weChat)
    }

    /// Share to WeChat chat (friend or group).
    public override var isAppInstalled: Bool {
        // Check if WeChat is installed via URL scheme
        #if canImport(UIKit)
        guard let url = URL(string: "weixin://") else { return false }
        return UIApplication.shared.canOpenURL(url)
        #else
        return false
        #endif
    }

    /// Register WeChat SDK.
    public func register(appID: String) {
        self.appID = appID
        // WXApi.registerApp(appID, universalLink: universalLink)
    }
}

/// WeChat Moments share provider stub.
public final class WeChatMomentsShareProvider: SocialShareProvider {

    public var appID: String?

    public init() {
        super.init(platform: .weChatMoments)
    }

    public override var isAppInstalled: Bool {
        #if canImport(UIKit)
        guard let url = URL(string: "weixin://") else { return false }
        return UIApplication.shared.canOpenURL(url)
        #else
        return false
        #endif
    }

    public func register(appID: String) {
        self.appID = appID
    }
}

// MARK: - QQ

/// QQ share provider stub.
/// Requires QQ SDK integration and App ID registration.
public final class QQShareProvider: SocialShareProvider {

    public var appID: String?

    public init() {
        super.init(platform: .qq)
    }

    public override var isAppInstalled: Bool {
        #if canImport(UIKit)
        guard let url = URL(string: "mqq://") else { return false }
        return UIApplication.shared.canOpenURL(url)
        #else
        return false
        #endif
    }

    public func register(appID: String) {
        self.appID = appID
    }
}

/// QZone share provider stub.
public final class QZoneShareProvider: SocialShareProvider {

    public var appID: String?

    public init() {
        super.init(platform: .qzone)
    }

    public override var isAppInstalled: Bool {
        #if canImport(UIKit)
        guard let url = URL(string: "mqq://") else { return false }
        return UIApplication.shared.canOpenURL(url)
        #else
        return false
        #endif
    }

    public func register(appID: String) {
        self.appID = appID
    }
}

// MARK: - Weibo

/// Weibo share provider stub.
/// Requires Weibo SDK integration and App Key registration.
public final class WeiboShareProvider: SocialShareProvider {

    public var appKey: String?

    public init() {
        super.init(platform: .weibo)
    }

    public override var isAppInstalled: Bool {
        #if canImport(UIKit)
        guard let url = URL(string: "sinaweibo://") else { return false }
        return UIApplication.shared.canOpenURL(url)
        #else
        return false
        #endif
    }

    public func register(appKey: String) {
        self.appKey = appKey
    }
}

// MARK: - ShareConfiguration

/// Configuration for social share SDKs.
public struct ShareConfiguration: Sendable {
    /// WeChat App ID.
    public var weChatAppID: String?

    /// QQ App ID.
    public var qqAppID: String?

    /// Weibo App Key.
    public var weiboAppKey: String?

    /// WeChat Universal Link (required for iOS 14+).
    public var weChatUniversalLink: String?

    public init() {}
}

// MARK: - ShareKit Extension

extension ShareManager {

    /// Configure social share providers.
    @available(iOS 15.0, *)
    public func configureSocial(configuration: ShareConfiguration) {
        if let weChatAppID = configuration.weChatAppID {
            let provider = WeChatShareProvider()
            provider.register(appID: weChatAppID)
            register(provider: provider)

            let momentsProvider = WeChatMomentsShareProvider()
            momentsProvider.register(appID: weChatAppID)
            register(provider: momentsProvider)
        }

        if let qqAppID = configuration.qqAppID {
            let provider = QQShareProvider()
            provider.register(appID: qqAppID)
            register(provider: provider)

            let qzoneProvider = QZoneShareProvider()
            qzoneProvider.register(appID: qqAppID)
            register(provider: qzoneProvider)
        }

        if let weiboAppKey = configuration.weiboAppKey {
            let provider = WeiboShareProvider()
            provider.register(appKey: weiboAppKey)
            register(provider: provider)
        }
    }
}
