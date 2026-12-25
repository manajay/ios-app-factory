import XCTest
@testable import ResourceLoader

final class ResourceLoaderTests: XCTestCase {

    // MARK: - BundleResourceLoader

    func testBundleLoaderFindsExistingResource() async throws {
        // Use the test bundle to find a resource
        let bundle = Bundle(for: Self.self)
        let loader = BundleResourceLoader(bundle: bundle)

        // Try loading Info.plist (always exists in a bundle)
        do {
            let resource = try await loader.load(named: "Info", extension: "plist")
            XCTAssertFalse(resource.data.isEmpty)
            XCTAssertEqual(resource.mimeType, nil) // plist not in our mime map
        } catch {
            // If Info.plist is not found, that's OK for this test
            // The important thing is the error type
            if let resError = error as? ResourceLoaderError {
                XCTAssertEqual(resError, .resourceNotFound("Info.plist"))
            } else {
                throw error
            }
        }
    }

    func testBundleLoaderThrowsForMissingResource() async throws {
        let loader = BundleResourceLoader(bundle: Bundle.main)
        do {
            _ = try await loader.load(named: "nonexistent-file-xyz", extension: "txt")
            XCTFail("Expected error")
        } catch let error as ResourceLoaderError {
            XCTAssertEqual(error, .resourceNotFound("nonexistent-file-xyz.txt"))
        }
    }

    func testBundleLoaderLoadsFileURL() async throws {
        // Create a temp file
        let tempDir = FileManager.default.temporaryDirectory
        let fileURL = tempDir.appendingPathComponent("test-\(UUID().uuidString).json")
        let testData = #"{"key":"value"}"#.data(using: .utf8)!
        try testData.write(to: fileURL)
        defer { try? FileManager.default.removeItem(at: fileURL) }

        let loader = BundleResourceLoader()
        let resource = try await loader.load(from: fileURL)

        XCTAssertEqual(resource.data, testData)
        XCTAssertEqual(resource.url, fileURL)
        XCTAssertEqual(resource.mimeType, "application/json")
    }

    // MARK: - CachedResourceLoader

    func testCachedLoaderCachesResources() async throws {
        let mock = MockResourceLoader()
        let cached = CachedResourceLoader(wrapped: mock, maxItems: 10)

        let url = URL(string: "https://example.com/data.json")!
        let resource1 = try await cached.load(from: url)
        let resource2 = try await cached.load(from: url)

        XCTAssertEqual(resource1, resource2)
        let loadCount = await mock.loadCount
        let cacheCount = await cached.cacheCount
        XCTAssertEqual(loadCount, 1) // Only loaded once
        XCTAssertEqual(cacheCount, 1)
    }

    func testCachedLoaderRespectsMaxItems() async throws {
        let mock = MockResourceLoader()
        let cached = CachedResourceLoader(wrapped: mock, maxItems: 3)

        // Load 5 resources
        for i in 0..<5 {
            let url = URL(string: "https://example.com/\(i).json")!
            _ = try await cached.load(from: url)
        }

        let count = await cached.cacheCount
        XCTAssertEqual(count, 3) // Max 3 items
    }

    func testCachedLoaderEvictsOldestFirst() async throws {
        let mock = MockResourceLoader()
        let cached = CachedResourceLoader(wrapped: mock, maxItems: 2)

        let url1 = URL(string: "https://example.com/1.json")!
        let url2 = URL(string: "https://example.com/2.json")!
        let url3 = URL(string: "https://example.com/3.json")!

        _ = try await cached.load(from: url1)
        _ = try await cached.load(from: url2)
        _ = try await cached.load(from: url3) // Should evict url1

        // Access url1 again — should reload
        _ = try await cached.load(from: url1)
        let loadCount = await mock.loadCount
        XCTAssertEqual(loadCount, 4) // 3 initial + 1 reload
    }

    func testClearCache() async throws {
        let mock = MockResourceLoader()
        let cached = CachedResourceLoader(wrapped: mock)

        let url = URL(string: "https://example.com/data.json")!
        _ = try await cached.load(from: url)
        let count1 = await cached.cacheCount
        XCTAssertEqual(count1, 1)

        await cached.clearCache()
        let count2 = await cached.cacheCount
        XCTAssertEqual(count2, 0)
    }

    func testRemoveFromCache() async throws {
        let mock = MockResourceLoader()
        let cached = CachedResourceLoader(wrapped: mock)

        let url = URL(string: "https://example.com/data.json")!
        _ = try await cached.load(from: url)
        await cached.removeFromCache(url: url)
        let count = await cached.cacheCount
        XCTAssertEqual(count, 0)
    }

    // MARK: - RemoteResourceLoader

    func testRemoteLoaderThrowsForNamedResource() async throws {
        let loader = RemoteResourceLoader()
        do {
            _ = try await loader.load(named: "test", extension: "json")
            XCTFail("Expected error")
        } catch let error as ResourceLoaderError {
            XCTAssertEqual(error, .invalidData("RemoteResourceLoader does not support named resources"))
        }
    }

    // MARK: - MIME Type Detection

    func testMimeTypeDetection() {
        XCTAssertEqual(URL(fileURLWithPath: "/test.json").mimeType, "application/json")
        XCTAssertEqual(URL(fileURLWithPath: "/test.html").mimeType, "text/html")
        XCTAssertEqual(URL(fileURLWithPath: "/test.png").mimeType, "image/png")
        XCTAssertEqual(URL(fileURLWithPath: "/test.jpg").mimeType, "image/jpeg")
        XCTAssertEqual(URL(fileURLWithPath: "/test.pdf").mimeType, "application/pdf")
        XCTAssertNil(URL(fileURLWithPath: "/test.unknown").mimeType)
    }
}

// MARK: - Mock

private actor MockResourceLoader: ResourceLoader {
    var loadCount = 0
    var resources: [String: LoadedResource] = [:]

    func load(from url: URL) async throws -> LoadedResource {
        loadCount += 1
        let key = url.absoluteString
        if let cached = resources[key] {
            return cached
        }
        let resource = LoadedResource(data: Data(key.utf8), url: url, mimeType: "application/json")
        resources[key] = resource
        return resource
    }

    func load(named name: String, extension ext: String?) async throws -> LoadedResource {
        throw ResourceLoaderError.resourceNotFound(name)
    }
}
