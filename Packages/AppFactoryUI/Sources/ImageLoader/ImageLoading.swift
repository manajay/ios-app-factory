#if canImport(UIKit)
import UIKit

/// A token returned from an image load task, used to cancel the operation.
public protocol ImageLoadToken {
    func cancel()
}

/// Abstract image loader used to fetch remote images.
public protocol ImageLoading {
    func loadImage(
        url: URL,
        placeholder: UIImage?,
        completion: @escaping (UIImage?, Error?) -> Void
    ) -> ImageLoadToken
}
#endif
