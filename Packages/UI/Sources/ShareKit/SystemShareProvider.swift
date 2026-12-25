import Foundation

#if canImport(UIKit)
import UIKit
#endif

#if canImport(UIKit)

/// System share sheet provider using UIActivityViewController.
@available(iOS 15.0, *)
public final class SystemShareProvider: NSObject, ShareProvider {

    public let platform: SharePlatform = .system

    public var isAvailable: Bool {
        return true
    }

    public func canShare(_ content: ShareContent) -> Bool {
        return true
    }

    public func share(_ content: ShareContent, completion: @escaping (ShareResult) -> Void) {
        guard let viewController = topViewController() else {
            completion(.failed("No view controller available"))
            return
        }

        let items = extractItems(from: content)
        let activityVC = UIActivityViewController(activityItems: items, applicationActivities: nil)

        activityVC.completionWithItemsHandler = { _, completed, _, error in
            if let error = error {
                completion(.failed(error.localizedDescription))
            } else if completed {
                completion(.completed)
            } else {
                completion(.cancelled)
            }
        }

        // iPad popover support
        if let popover = activityVC.popoverPresentationController {
            popover.sourceView = viewController.view
            popover.sourceRect = CGRect(x: viewController.view.bounds.midX, y: viewController.view.bounds.midY, width: 0, height: 0)
            popover.permittedArrowDirections = []
        }

        viewController.present(activityVC, animated: true)
    }

    // MARK: - Private

    private func extractItems(from content: ShareContent) -> [Any] {
        switch content {
        case .text(let text):
            return [text]
        case .url(let url):
            return [url]
        case .image(let data, _):
            if let image = UIImage(data: data) {
                return [image]
            }
            return [data]
        case .imageURL(let url):
            return [url]
        case .video(let url):
            return [url]
        case .file(let url):
            return [url]
        case .items(let items):
            return items.flatMap { extractItems(from: $0) }
        case .custom(let items):
            return items
        }
    }

    private func topViewController() -> UIViewController? {
        guard let windowScene = UIApplication.shared.connectedScenes.first(where: { $0.activationState == .foregroundActive }) as? UIWindowScene,
              let window = windowScene.windows.first(where: { $0.isKeyWindow }),
              var topController = window.rootViewController else {
            return nil
        }

        while let presented = topController.presentedViewController {
            topController = presented
        }

        return topController
    }
}

#endif

// MARK: - CopyToClipboardProvider

/// Provider that copies content to clipboard.
public final class CopyToClipboardProvider: ShareProvider {

    public let platform: SharePlatform = .copyToClipboard

    public var isAvailable: Bool {
        #if canImport(UIKit)
        return true
        #else
        return false
        #endif
    }

    public func canShare(_ content: ShareContent) -> Bool {
        switch content {
        case .text, .url, .imageURL, .video, .file:
            return true
        default:
            return false
        }
    }

    public func share(_ content: ShareContent, completion: @escaping (ShareResult) -> Void) {
        #if canImport(UIKit)
        let pasteboard = UIPasteboard.general

        switch content {
        case .text(let text):
            pasteboard.string = text
            completion(.completed)
        case .url(let url), .imageURL(let url), .video(let url), .file(let url):
            pasteboard.url = url
            completion(.completed)
        case .image(let data, _):
            if let image = UIImage(data: data) {
                pasteboard.image = image
                completion(.completed)
            } else {
                completion(.failed("Failed to create image from data"))
            }
        default:
            completion(.contentNotSupported)
        }
        #else
        completion(.notSupported)
        #endif
    }
}
