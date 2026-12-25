import XCTest
@testable import ImageLoader

#if canImport(UIKit)
import UIKit

private final class StubLoadToken: ImageLoadToken {
    var cancelCount = 0
    func cancel() { cancelCount += 1 }
}

private final class StubLoader: ImageLoading {
    var lastURL: URL?
    var imageToReturn: UIImage?
    var errorToReturn: Error?
    var tokens: [StubLoadToken] = []

    func loadImage(
        url: URL,
        placeholder: UIImage?,
        completion: @escaping (UIImage?, Error?) -> Void
    ) -> ImageLoadToken {
        lastURL = url
        let token = StubLoadToken()
        tokens.append(token)
        completion(imageToReturn, errorToReturn)
        return token
    }
}

@MainActor
final class ImageLoaderTests: XCTestCase {

    func testCancelPreviousTokenWhenLoadingAgain() {
        let imageView = UIImageView()
        let loader = StubLoader()
        loader.imageToReturn = nil

        imageView.loadImage(url: URL(string: "https://example.com/a.png"), loader: loader)
        imageView.loadImage(url: URL(string: "https://example.com/b.png"), loader: loader)

        XCTAssertEqual(loader.tokens.count, 2)
        XCTAssertEqual(loader.tokens.first?.cancelCount, 1)
        XCTAssertEqual(loader.lastURL?.absoluteString, "https://example.com/b.png")
    }

    func testNilURLClearsImageAndReturnsNoToken() {
        let imageView = UIImageView()
        imageView.image = UIImage()
        let loader = StubLoader()

        let token = imageView.loadImage(url: nil, loader: loader)

        XCTAssertNil(token)
        XCTAssertNil(imageView.image)
        XCTAssertEqual(loader.tokens.count, 0)
    }

    func testCacheClearDoesNotThrow() {
        ImageLoaderCache.clearMemory()
        ImageLoaderCache.clearDisk()
    }
}
#endif
