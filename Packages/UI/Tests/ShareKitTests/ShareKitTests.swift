import XCTest
@testable import ShareKit

// MARK: - ShareContent Tests

final class ShareContentTests: XCTestCase {

    func testTextContent() {
        let content = ShareContent.text("Hello")
        XCTAssertEqual(content.text, "Hello")
        XCTAssertNil(content.url)
        XCTAssertFalse(content.isImage)
        XCTAssertFalse(content.isVideo)
    }

    func testURLContent() {
        let url = URL(string: "https://example.com")!
        let content = ShareContent.url(url)
        XCTAssertNil(content.text)
        XCTAssertEqual(content.url, url)
        XCTAssertFalse(content.isImage)
        XCTAssertFalse(content.isVideo)
    }

    func testImageURLContent() {
        let url = URL(string: "https://example.com/image.jpg")!
        let content = ShareContent.imageURL(url)
        XCTAssertTrue(content.isImage)
        XCTAssertEqual(content.url, url)
    }

    func testImageDataContent() {
        let data = Data([0xFF, 0xD8, 0xFF])
        let content = ShareContent.image(data: data, filename: "test.jpg")
        XCTAssertTrue(content.isImage)
    }

    func testVideoContent() {
        let url = URL(string: "https://example.com/video.mp4")!
        let content = ShareContent.video(url)
        XCTAssertTrue(content.isVideo)
        XCTAssertEqual(content.url, url)
    }

    func testFileContent() {
        let url = URL(fileURLWithPath: "/tmp/document.pdf")
        let content = ShareContent.file(url)
        XCTAssertEqual(content.url, url)
    }

    func testItemsContent() {
        let url1 = URL(string: "https://example.com/1")!
        let url2 = URL(string: "https://example.com/2")!
        let content = ShareContent.items([.url(url1), .url(url2)])
        XCTAssertEqual(content.allURLs.count, 2)
    }

    func testAllURLs() {
        let url = URL(string: "https://example.com")!
        let content = ShareContent.url(url)
        XCTAssertEqual(content.allURLs, [url])
    }

    func testAllURLsForText() {
        let content = ShareContent.text("Hello")
        XCTAssertTrue(content.allURLs.isEmpty)
    }
}

// MARK: - ShareResult Tests

final class ShareResultTests: XCTestCase {

    func testResultEquality() {
        XCTAssertEqual(ShareResult.completed, ShareResult.completed)
        XCTAssertEqual(ShareResult.cancelled, ShareResult.cancelled)
        XCTAssertEqual(ShareResult.notSupported, ShareResult.notSupported)
    }
}

// MARK: - SharePlatform Tests

final class SharePlatformTests: XCTestCase {

    func testAllPlatforms() {
        XCTAssertTrue(SharePlatform.allCases.count > 0)
    }

    func testPlatformDisplayNames() {
        for platform in SharePlatform.allCases {
            XCTAssertFalse(platform.displayName.isEmpty, "\(platform) should have a display name")
        }
    }

    func testSocialPlatforms() {
        let socialPlatforms: [SharePlatform] = [.weChat, .weChatMoments, .qq, .qzone, .weibo]
        for platform in socialPlatforms {
            XCTAssertFalse(platform.displayName.isEmpty)
        }
    }
}

// MARK: - ShareManager Tests

final class ShareManagerTests: XCTestCase {

    func testSharedInstance() {
        let manager = ShareManager.shared
        XCTAssertNotNil(manager)
    }

    func testDefaultProviders() {
        let manager = ShareManager.shared
        let platforms = manager.registeredPlatforms

        // CopyToClipboardProvider is always registered
        XCTAssertTrue(platforms.contains(.copyToClipboard))

        // SystemShareProvider is only on UIKit
        #if canImport(UIKit)
        XCTAssertTrue(platforms.contains(.system))
        #endif
    }

    func testRegisterProvider() {
        let manager = ShareManager()
        let mockProvider = MockShareProvider(platform: .line)
        manager.register(provider: mockProvider)

        XCTAssertTrue(manager.registeredPlatforms.contains(.line))
    }

    func testUnregisterProvider() {
        let manager = ShareManager()
        let mockProvider = MockShareProvider(platform: .line)
        manager.register(provider: mockProvider)
        manager.unregister(platform: .line)

        XCTAssertFalse(manager.registeredPlatforms.contains(.line))
    }

    func testProviderForPlatform() {
        let manager = ShareManager()
        let mockProvider = MockShareProvider(platform: .line)
        manager.register(provider: mockProvider)

        let retrieved = manager.provider(for: .line)
        XCTAssertNotNil(retrieved)
        XCTAssertEqual(retrieved?.platform, SharePlatform.line)
    }

    func testProviderForPlatformNotFound() {
        let manager = ShareManager()
        let retrieved = manager.provider(for: .line)
        XCTAssertNil(retrieved)
    }

    func testShareWithNoProvider() {
        let manager = ShareManager()
        let content = ShareContent.text("Hello")

        let expectation = expectation(description: "share completes")
        manager.share(content, via: .line) { result in
            XCTAssertEqual(result, ShareResult.notSupported)
            expectation.fulfill()
        }
        wait(for: [expectation], timeout: 1.0)
    }
}

// MARK: - SocialShareProvider Tests

final class SocialShareProviderTests: XCTestCase {

    func testWeChatProvider() {
        let provider = WeChatShareProvider()
        XCTAssertEqual(provider.platform, .weChat)
        XCTAssertFalse(provider.isAppInstalled) // SDK not integrated
        XCTAssertFalse(provider.isAvailable)
    }

    func testQQProvider() {
        let provider = QQShareProvider()
        XCTAssertEqual(provider.platform, .qq)
        XCTAssertFalse(provider.isAppInstalled)
    }

    func testWeiboProvider() {
        let provider = WeiboShareProvider()
        XCTAssertEqual(provider.platform, .weibo)
        XCTAssertFalse(provider.isAppInstalled)
    }

    func testCanShareText() {
        let provider = WeChatShareProvider()
        XCTAssertTrue(provider.canShare(.text("Hello")))
    }

    func testCanShareURL() {
        let provider = WeChatShareProvider()
        let url = URL(string: "https://example.com")!
        XCTAssertTrue(provider.canShare(.url(url)))
    }

    func testShareReturnsNotSupported() {
        let provider = WeChatShareProvider()
        let expectation = expectation(description: "share completes")

        provider.share(.text("Hello")) { result in
            XCTAssertEqual(result, .notSupported)
            expectation.fulfill()
        }
        wait(for: [expectation], timeout: 1.0)
    }
}

// MARK: - ShareConfiguration Tests

final class ShareConfigurationTests: XCTestCase {

    func testDefaultConfiguration() {
        let config = ShareConfiguration()
        XCTAssertNil(config.weChatAppID)
        XCTAssertNil(config.qqAppID)
        XCTAssertNil(config.weiboAppKey)
        XCTAssertNil(config.weChatUniversalLink)
    }

    func testConfigurationWithValues() {
        var config = ShareConfiguration()
        config.weChatAppID = "wx123"
        config.qqAppID = "qq456"
        config.weiboAppKey = "weibo789"
        config.weChatUniversalLink = "https://example.com/universal"

        XCTAssertEqual(config.weChatAppID, "wx123")
        XCTAssertEqual(config.qqAppID, "qq456")
        XCTAssertEqual(config.weiboAppKey, "weibo789")
        XCTAssertEqual(config.weChatUniversalLink, "https://example.com/universal")
    }
}

// MARK: - Mock Provider

final class MockShareProvider: ShareProvider {
    let platform: SharePlatform
    var isAvailable: Bool = true
    var canShareResult: Bool = true

    init(platform: SharePlatform) {
        self.platform = platform
    }

    func canShare(_ content: ShareContent) -> Bool {
        return canShareResult
    }

    func share(_ content: ShareContent, completion: @escaping (ShareResult) -> Void) {
        completion(.completed)
    }
}

// MARK: - ShareError Tests

final class ShareErrorTests: XCTestCase {

    func testErrorEquality() {
        XCTAssertEqual(ShareError.providerNotFound, ShareError.providerNotFound)
        XCTAssertEqual(ShareError.providerNotAvailable, ShareError.providerNotAvailable)
        XCTAssertEqual(ShareError.contentNotSupported, ShareError.contentNotSupported)
    }
}
