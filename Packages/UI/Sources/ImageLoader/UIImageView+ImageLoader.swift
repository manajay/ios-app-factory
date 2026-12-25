#if canImport(UIKit)
import UIKit

private var imageLoaderTokenKey: UInt8 = 0

extension UIImageView {

    /// Load an image from `url` using the given loader. A `nil` URL clears the image.
    /// Calling this again cancels any previous in-flight task.
    @discardableResult
    public func loadImage(
        url: URL?,
        placeholder: UIImage? = nil,
        loader: ImageLoading = KingfisherImageLoader.shared,
        completion: ((UIImage?, Error?) -> Void)? = nil
    ) -> ImageLoadToken? {
        currentToken?.cancel()
        currentToken = nil

        guard let url = url else {
            image = placeholder
            completion?(placeholder, nil)
            return nil
        }

        if let placeholder = placeholder {
            image = placeholder
        }

        let token = loader.loadImage(url: url, placeholder: placeholder) { [weak self] image, error in
            guard let self = self else { return }
            if let image = image {
                self.image = image
            }
            completion?(image, error)
        }
        currentToken = token
        return token
    }

    fileprivate var currentToken: ImageLoadToken? {
        get { objc_getAssociatedObject(self, &imageLoaderTokenKey) as? ImageLoadToken }
        set { objc_setAssociatedObject(self, &imageLoaderTokenKey, newValue, .OBJC_ASSOCIATION_RETAIN_NONATOMIC) }
    }
}
#endif
