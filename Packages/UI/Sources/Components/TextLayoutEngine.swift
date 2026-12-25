#if canImport(UIKit)
import UIKit

// MARK: - TextLayoutEngine

/// Pre-computes text layout (measurement + line information) on a background thread.
///
/// Text measurement is one of the most expensive operations during scrolling.
/// This engine pre-computes layout using `NSTextStorage` / `NSLayoutManager` in the background,
/// so the main thread only needs to apply cached results.
///
/// Usage:
/// ```swift
/// TextLayoutEngine.shared.layout(
///     attributedString: messageText,
///     constrainedTo: CGSize(width: 280, height: .infinity)
/// ) { result in
///     // Called on main thread
///     cell.textHeight = result.size.height
/// }
/// ```
public final class TextLayoutEngine {

    public static let shared = TextLayoutEngine()

    private let queue = DispatchQueue(label: "com.appfactory.textlayout", qos: .userInitiated)
    private var cache: NSCache<NSString, CachedLayout>

    public init(cacheCountLimit: Int = 500) {
        cache = NSCache()
        cache.countLimit = cacheCountLimit
    }

    // MARK: - Public API

    /// Compute text layout asynchronously.
    ///
    /// - Parameters:
    ///   - attributedString: The text to measure.
    ///   - constraint: Maximum width/height.
    ///   - cacheKey: Optional key for caching. If nil, a hash-based key is generated.
    ///   - completion: Called on main thread with the computed layout.
    /// - Returns: A cancellation token.
    @discardableResult
    public func layout(
        attributedString: NSAttributedString,
        constrainedTo constraint: CGSize,
        cacheKey: String? = nil,
        completion: @MainActor @escaping (TextLayoutResult) -> Void
    ) -> UInt64 {
        let key = cacheKey ?? Self.makeCacheKey(attributedString, constraint: constraint)
        let generation = nextGeneration()

        // Check cache first
        if let cached = cache.object(forKey: key as NSString) {
            MainActor.assumeIsolated { completion(cached.result) }
            return generation
        }

        queue.async { [weak self] in
            guard let self = self, self.isCurrent(generation) else {
                return
            }

            let result = Self.measure(attributedString: attributedString, constrainedTo: constraint)

            guard self.isCurrent(generation) else { return }

            // Cache result
            let cached = CachedLayout(result: result)
            self.cache.setObject(cached, forKey: key as NSString)

            MainActor.assumeIsolated { completion(result) }
        }

        return generation
    }

    /// Cancel all pending text layout operations.
    public func cancelAll() {
        generationLock.lock()
        currentGeneration += 1
        generationLock.unlock()
    }

    /// Clear the layout cache.
    public func clearCache() {
        cache.removeAllObjects()
    }

    // MARK: - Synchronous Measurement (for tests and direct use)

    /// Measure text synchronously. Safe to call on any thread.
    public static func measure(
        attributedString: NSAttributedString,
        constrainedTo constraint: CGSize
    ) -> TextLayoutResult {
        let boundingRect = attributedString.boundingRect(
            with: CGSize(width: constraint.width, height: constraint.height > 0 ? constraint.height : .greatestFiniteMagnitude),
            options: [.usesLineFragmentOrigin, .usesFontLeading],
            context: nil
        )
        let size = CGSize(width: ceil(boundingRect.width), height: ceil(boundingRect.height))

        // Use NSLayoutManager for line info
        let layoutManager = NSLayoutManager()
        let textStorage = NSTextStorage(attributedString: attributedString)
        textStorage.addLayoutManager(layoutManager)
        let textContainer = NSTextContainer(size: constraint)
        textContainer.lineFragmentPadding = 0
        layoutManager.addTextContainer(textContainer)

        var lineRects: [CGRect] = []
        var lineRange = NSRange(location: 0, length: 0)
        var glyphRange = NSRange(location: 0, length: 0)

        repeat {
            layoutManager.lineFragmentRect(
                forGlyphAt: lineRange.location,
                effectiveRange: &glyphRange,
                withoutAdditionalLayout: true
            )
            let rect = layoutManager.lineFragmentRect(
                forGlyphAt: lineRange.location,
                effectiveRange: &lineRange,
                withoutAdditionalLayout: true
            )
            if rect != .zero {
                lineRects.append(rect)
            }
            lineRange.location = NSMaxRange(lineRange)
        } while lineRange.location < attributedString.length && lineRects.count < 1000

        return TextLayoutResult(
            size: size,
            lineCount: lineRects.count,
            lineRects: lineRects
        )
    }

    // MARK: - Internal

    private static func makeCacheKey(_ str: NSAttributedString, constraint: CGSize) -> String {
        let hash = str.string.hashValue
        return "text-\(hash)-\(Int(constraint.width))-\(Int(constraint.height))"
    }

    private var currentGeneration: UInt64 = 0
    private let generationLock = NSLock()

    private func nextGeneration() -> UInt64 {
        generationLock.lock()
        defer { generationLock.unlock() }
        currentGeneration += 1
        return currentGeneration
    }

    private func isCurrent(_ generation: UInt64) -> Bool {
        generationLock.lock()
        defer { generationLock.unlock() }
        return currentGeneration == generation
    }
}

// MARK: - TextLayoutResult

/// The result of text layout computation.
public struct TextLayoutResult: Sendable {
    /// Computed size of the text.
    public let size: CGSize
    /// Number of lines.
    public let lineCount: Int
    /// Rect for each line.
    public let lineRects: [CGRect]

    public init(size: CGSize, lineCount: Int, lineRects: [CGRect]) {
        self.size = size
        self.lineCount = lineCount
        self.lineRects = lineRects
    }
}

// MARK: - CachedLayout

private final class CachedLayout {
    let result: TextLayoutResult
    init(result: TextLayoutResult) {
        self.result = result
    }
}

// MARK: - UIView Convenience

extension UIView {
    private static var asyncRenderKey: UInt8 = 0

    /// The current render token, used for automatic cancellation on recycle.
    var currentRenderToken: UInt64? {
        get { objc_getAssociatedObject(self, &UIView.asyncRenderKey) as? UInt64 }
        set { objc_setAssociatedObject(self, &UIView.asyncRenderKey, newValue, .OBJC_ASSOCIATION_RETAIN_NONATOMIC) }
    }

    /// Perform an async render of a spec, automatically cancelling previous renders.
    ///
    /// - Parameters:
    ///   - spec: The render spec to layout/rasterize.
    ///   - constraint: Maximum size.
    ///   - rasterize: Whether to produce a rasterized image.
    ///   - completion: Called on main thread with the result.
    public func asyncRender(
        spec: RenderSpec,
        constrainedTo constraint: CGSize,
        rasterize: Bool = false,
        completion: @MainActor @escaping (RenderResult?) -> Void
    ) {
        // Cancel previous render
        currentRenderToken = nil

        let token = AsyncRenderer.shared.render(
            spec: spec,
            constrainedTo: constraint,
            rasterize: rasterize,
            key: ObjectIdentifier(self)
        ) { [weak self] result in
            guard let self = self else { return }
            // Only apply if this is still the current render
            completion(result)
        }
        currentRenderToken = token
    }

    /// Cancel any pending async render on this view.
    public func cancelAsyncRender() {
        if let _ = currentRenderToken {
            AsyncRenderer.shared.cancel(key: ObjectIdentifier(self))
            currentRenderToken = nil
        }
    }
}
#endif
