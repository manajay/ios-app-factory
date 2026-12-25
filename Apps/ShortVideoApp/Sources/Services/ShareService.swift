import Foundation
import ShareKit

/// Share service — manages social platform sharing via ShareKit.
///
/// Demonstrates:
/// - ShareManager registration of platform providers
/// - Sharing video content to WeChat, Weibo, etc.
/// - Checking platform availability before showing share sheet
final class ShareService {

    private let manager = ShareManager.shared

    init() {
        configurePlatforms()
    }

    private func configurePlatforms() {
        // Configure social platform SDKs (requires actual SDK integration)
        manager.configureSocial(configuration: ShareConfiguration(
            weChatAppID: "wx_example_app_id",
            qqAppID: "qq_example_app_id",
            weiboAppKey: "weibo_example_key",
            weChatUniversalLink: "https://example.com/universal-link/"
        ))

        // Built-in providers are auto-registered (system share, clipboard)
        print("[ShareService] Available platforms: \(manager.registeredPlatforms)")
    }

    /// Share a video to a specific platform.
    func shareVideo(url: URL, to platform: SharePlatform, completion: @escaping (ShareResult) -> Void) {
        let content = ShareContent.video(url)
        manager.share(content, via: platform, completion: completion)
    }

    /// Share with text description.
    func shareVideo(url: URL, title: String, to platform: SharePlatform, completion: @escaping (ShareResult) -> Void) {
        let content = ShareContent.items([
            .text(title),
            .video(url)
        ])
        manager.share(content, via: platform, completion: completion)
    }

    /// Get available platforms for video content.
    func availablePlatforms() -> [SharePlatform] {
        let content = ShareContent.video(URL(string: "https://example.com/dummy.mp4")!)
        return manager.availablePlatforms(for: content)
    }
}
