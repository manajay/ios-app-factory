import Foundation
import JavaScriptCore
import FlexRuntime

#if canImport(UIKit)
import UIKit
#endif

/// Errors that can occur during UI operations.
public enum UIBridgeError: Error, Sendable {
    case invalidComponent(String)
    case renderFailed(String)
}

/// Bridge API for UI operations.
///
/// Provides JavaScript-callable methods for rendering components, showing toasts, and alerts.
///
/// TypeScript interface:
/// ```typescript
/// interface UIAPI {
///   render(component: ComponentConfig): void;
///   showToast(message: string): void;
///   showAlert(title: string, message: string): Promise<boolean>;
/// }
/// ```
public final class UIBridge: @unchecked Sendable {
    #if canImport(UIKit)
    /// The view controller to present UI from.
    private weak var viewController: UIViewController?
    #endif

    /// Handler for render events.
    public var renderHandler: (([String: Any]) -> Void)?

    /// Creates a new UIBridge.
    public init() {}

    #if canImport(UIKit)
    /// Creates a new UIBridge with a view controller.
    ///
    /// - Parameter viewController: The view controller to present UI from.
    public init(viewController: UIViewController?) {
        self.viewController = viewController
    }

    /// Sets the view controller to present UI from.
    ///
    /// - Parameter viewController: The view controller.
    public func setViewController(_ viewController: UIViewController?) {
        self.viewController = viewController
    }
    #endif

    /// Renders a component configuration.
    ///
    /// - Parameter component: The component configuration dictionary.
    public func render(component: [String: Any]) {
        // Dispatch to main thread for UI updates
        DispatchQueue.main.async { [weak self] in
            self?.renderHandler?(component)
        }
    }

    #if canImport(UIKit)
    /// Shows a toast message.
    ///
    /// - Parameter message: The message to display.
    public func showToast(message: String) {
        DispatchQueue.main.async { [weak self] in
            guard let viewController = self?.viewController ?? self?.topViewController() else {
                print("[UIBridge] No view controller available for toast")
                return
            }

            let toastLabel = UILabel()
            toastLabel.backgroundColor = UIColor.black.withAlphaComponent(0.7)
            toastLabel.textColor = .white
            toastLabel.textAlignment = .center
            toastLabel.font = .systemFont(ofSize: 14)
            toastLabel.text = message
            toastLabel.alpha = 0
            toastLabel.layer.cornerRadius = 10
            toastLabel.clipsToBounds = true
            toastLabel.numberOfLines = 0

            let padding: CGFloat = 16
            let maxWidth = viewController.view.bounds.width - 2 * padding
            let expectedSize = toastLabel.sizeThatFits(CGSize(width: maxWidth, height: .greatestFiniteMagnitude))
            toastLabel.frame = CGRect(
                x: (viewController.view.bounds.width - expectedSize.width) / 2,
                y: viewController.view.bounds.height - 100,
                width: expectedSize.width,
                height: expectedSize.height + 16
            )

            viewController.view.addSubview(toastLabel)

            UIView.animate(withDuration: 0.3, animations: {
                toastLabel.alpha = 1
            }) { _ in
                UIView.animate(withDuration: 0.3, delay: 2.0, options: .curveEaseOut, animations: {
                    toastLabel.alpha = 0
                }) { _ in
                    toastLabel.removeFromSuperview()
                }
            }
        }
    }

    /// Shows an alert with the given title and message.
    ///
    /// - Parameters:
    ///   - title: The alert title.
    ///   - message: The alert message.
    /// - Returns: True if the user tapped OK, false if cancelled.
    public func showAlert(title: String, message: String) async throws -> Bool {
        return await withCheckedContinuation { continuation in
            DispatchQueue.main.async { [weak self] in
                guard let viewController = self?.viewController ?? self?.topViewController() else {
                    print("[UIBridge] No view controller available for alert")
                    continuation.resume(returning: false)
                    return
                }

                let alert = UIAlertController(title: title, message: message, preferredStyle: .alert)

                alert.addAction(UIAlertAction(title: "OK", style: .default) { _ in
                    continuation.resume(returning: true)
                })

                alert.addAction(UIAlertAction(title: "Cancel", style: .cancel) { _ in
                    continuation.resume(returning: false)
                })

                viewController.present(alert, animated: true)
            }
        }
    }

    private func topViewController() -> UIViewController? {
        #if os(iOS)
        guard let windowScene = UIApplication.shared.connectedScenes
            .first(where: { $0.activationState == .foregroundActive }) as? UIWindowScene,
              let rootViewController = windowScene.windows.first?.rootViewController else {
            return nil
        }
        return findTopViewController(rootViewController)
        #else
        return nil
        #endif
    }

    private func findTopViewController(_ viewController: UIViewController) -> UIViewController {
        if let presented = viewController.presentedViewController {
            return findTopViewController(presented)
        }
        if let nav = viewController as? UINavigationController,
           let visible = nav.visibleViewController {
            return findTopViewController(visible)
        }
        if let tab = viewController as? UITabBarController,
           let selected = tab.selectedViewController {
            return findTopViewController(selected)
        }
        return viewController
    }
    #endif

    /// Registers the UI bridge with the FlexRuntime.
    ///
    /// - Parameter runtime: The FlexRuntime to register with.
    public func register(with runtime: FlexRuntime) {
        // FlexKit.UI.render(component)
        runtime.register(at: "FlexKit.UI.render") { [weak self] args in
            guard let self = self, let args = args else { return nil }
            let component = args[0] as? [String: Any] ?? [:]
            self.render(component: component)
            return nil
        }

        // FlexKit.UI.showToast(message)
        runtime.register(at: "FlexKit.UI.showToast") { [weak self] args in
            guard let self = self, let args = args else { return nil }
            let message = args[0] as? String ?? ""
            #if canImport(UIKit)
            self.showToast(message: message)
            #else
            print("[UIBridge] Toast: \(message)")
            #endif
            return nil
        }

        // FlexKit.UI.showAlert(title, message)
        runtime.register(at: "FlexKit.UI.showAlert") { [weak self] args in
            guard let self = self, let args = args else { return nil }
            let title = args[0] as? String ?? ""
            let message = args[1] as? String ?? ""

            return self.createPromise(in: runtime.jsContext) { resolve, reject in
                Task {
                    do {
                        #if canImport(UIKit)
                        let result = try await self.showAlert(title: title, message: message)
                        resolve(result)
                        #else
                        print("[UIBridge] Alert: \(title) - \(message)")
                        resolve(true)
                        #endif
                    } catch {
                        reject(error.localizedDescription)
                    }
                }
            }
        }
    }

    // MARK: - Private

    private func createPromise(
        in context: JSContext,
        executor: @escaping (@escaping (Any?) -> Void, @escaping (String) -> Void) -> Void
    ) -> JSValue {
        let promiseConstructor = context.objectForKeyedSubscript("Promise")
        let executorBlock: @convention(block) (JSValue, JSValue) -> Void = { resolve, reject in
            executor(
                { value in
                    if let value = value {
                        _ = resolve.call(withArguments: [JSValue.from(value, in: context)])
                    } else {
                        _ = resolve.call(withArguments: [JSValue(nullIn: context)])
                    }
                },
                { error in
                    _ = reject.call(withArguments: [JSValue(object: error, in: context)])
                }
            )
        }
        return promiseConstructor?.construct(withArguments: [executorBlock]) ?? JSValue(nullIn: context)
    }
}
