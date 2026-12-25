#if canImport(UIKit)
import UIKit
import Kingfisher

/// A Kingfisher-backed `ImageLoadToken` that cancels the underlying task.
private final class KingfisherLoadToken: ImageLoadToken {
    private var task: DownloadTask?

    init(task: DownloadTask?) {
        self.task = task
    }

    public func cancel() {
        task?.cancel()
    }
}

/// Default `ImageLoading` implementation backed by Kingfisher.
public final class KingfisherImageLoader: ImageLoading {

    public static let shared = KingfisherImageLoader()

    private let manager: KingfisherManager

    public init(manager: KingfisherManager = .shared) {
        self.manager = manager
    }

    public func loadImage(
        url: URL,
        placeholder: UIImage?,
        completion: @escaping (UIImage?, Error?) -> Void
    ) -> ImageLoadToken {
        let resource = ImageResource(downloadURL: url)
        let task = manager.retrieveImage(
            with: resource,
            options: [.transition(.fade(0.2))]
        ) { result in
            switch result {
            case .success(let value):
                completion(value.image, nil)
            case .failure(let error):
                completion(nil, error)
            }
        }
        return KingfisherLoadToken(task: task)
    }
}

/// Convenience helpers for clearing Kingfisher caches.
public enum ImageLoaderCache {
    public static func clearMemory() {
        ImageCache.default.clearMemoryCache()
    }

    public static func clearDisk() {
        ImageCache.default.clearDiskCache()
    }
}
#endif
