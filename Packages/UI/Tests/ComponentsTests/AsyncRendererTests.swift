import XCTest
@testable import Components

// MARK: - AsyncRenderer Tests

#if canImport(UIKit)
import UIKit

final class AsyncRendererTests: XCTestCase {

    // MARK: - Layout Computation (pure function, testable)

    func testSpacerLayout() {
        let spec = RenderSpec.spacer(CGSize(width: 100, height: 50))
        let result = AsyncRenderer.computeLayout(spec: spec, constrainedTo: CGSize(width: 200, height: 200))
        XCTAssertEqual(result.size.width, 100)
        XCTAssertEqual(result.size.height, 50)
    }

    func testSpacerClampsToConstraint() {
        let spec = RenderSpec.spacer(CGSize(width: 300, height: 300))
        let result = AsyncRenderer.computeLayout(spec: spec, constrainedTo: CGSize(width: 200, height: 200))
        XCTAssertEqual(result.size.width, 200)
        XCTAssertEqual(result.size.height, 200)
    }

    func testTextLayout() {
        let spec = RenderSpec.text(TextSpec(text: "Hello, World!", font: .systemFont(ofSize: 17)))
        let result = AsyncRenderer.computeLayout(spec: spec, constrainedTo: CGSize(width: 300, height: 1000))
        XCTAssertGreaterThan(result.size.width, 0)
        XCTAssertGreaterThan(result.size.height, 0)
    }

    func testBlockLayoutWithFixedSize() {
        let spec = RenderSpec.block(BlockSpec(color: .red, size: CGSize(width: 50, height: 50)))
        let result = AsyncRenderer.computeLayout(spec: spec, constrainedTo: CGSize(width: 200, height: 200))
        XCTAssertEqual(result.size.width, 50)
        XCTAssertEqual(result.size.height, 50)
    }

    func testBlockLayoutFillsConstraint() {
        let spec = RenderSpec.block(BlockSpec(color: .blue))
        let result = AsyncRenderer.computeLayout(spec: spec, constrainedTo: CGSize(width: 100, height: 100))
        XCTAssertEqual(result.size.width, 100)
        XCTAssertEqual(result.size.height, 100)
    }

    func testVerticalStackLayout() {
        let spec = RenderSpec.stack(StackSpec(
            axis: .vertical,
            spacing: 10,
            children: [
                .block(BlockSpec(color: .red, size: CGSize(width: 100, height: 40))),
                .block(BlockSpec(color: .blue, size: CGSize(width: 100, height: 40)))
            ]
        ))
        let result = AsyncRenderer.computeLayout(spec: spec, constrainedTo: CGSize(width: 200, height: 200))
        XCTAssertEqual(result.size.width, 100)
        XCTAssertEqual(result.size.height, 90) // 40 + 10 spacing + 40
    }

    func testHorizontalStackLayout() {
        let spec = RenderSpec.stack(StackSpec(
            axis: .horizontal,
            spacing: 5,
            children: [
                .block(BlockSpec(color: .red, size: CGSize(width: 40, height: 40))),
                .block(BlockSpec(color: .blue, size: CGSize(width: 40, height: 40)))
            ]
        ))
        let result = AsyncRenderer.computeLayout(spec: spec, constrainedTo: CGSize(width: 200, height: 200))
        XCTAssertEqual(result.size.width, 85) // 40 + 5 + 40
        XCTAssertEqual(result.size.height, 40)
    }

    func testPaddingLayout() {
        let spec = RenderSpec.padding(PaddingSpec(
            insets: UIEdgeInsets(top: 10, left: 10, bottom: 10, right: 10),
            child: .block(BlockSpec(color: .red, size: CGSize(width: 50, height: 50)))
        ))
        let result = AsyncRenderer.computeLayout(spec: spec, constrainedTo: CGSize(width: 200, height: 200))
        XCTAssertEqual(result.size.width, 70) // 50 + 10 + 10
        XCTAssertEqual(result.size.height, 70) // 50 + 10 + 10
    }

    func testEmptyStackReturnsZeroSize() {
        let spec = RenderSpec.stack(StackSpec(axis: .vertical, children: []))
        let result = AsyncRenderer.computeLayout(spec: spec, constrainedTo: CGSize(width: 200, height: 200))
        XCTAssertEqual(result.size, .zero)
    }

    func testNestedStackLayout() {
        let spec = RenderSpec.stack(StackSpec(
            axis: .vertical,
            spacing: 0,
            children: [
                .stack(StackSpec(
                    axis: .horizontal,
                    spacing: 0,
                    children: [
                        .block(BlockSpec(color: .red, size: CGSize(width: 50, height: 50))),
                        .block(BlockSpec(color: .green, size: CGSize(width: 50, height: 50)))
                    ]
                )),
                .block(BlockSpec(color: .blue, size: CGSize(width: 100, height: 30)))
            ]
        ))
        let result = AsyncRenderer.computeLayout(spec: spec, constrainedTo: CGSize(width: 200, height: 200))
        XCTAssertEqual(result.size.width, 100) // 50 + 50
        XCTAssertEqual(result.size.height, 80) // 50 + 30
    }

    // MARK: - Async Render

    func testAsyncRenderCallsCompletion() {
        let expectation = expectation(description: "completion called")
        let spec = RenderSpec.block(BlockSpec(color: .red, size: CGSize(width: 100, height: 100)))

        AsyncRenderer.shared.render(spec: spec, constrainedTo: CGSize(width: 200, height: 200)) { result in
            XCTAssertNotNil(result)
            XCTAssertEqual(result?.layout.size.width, 100)
            XCTAssertEqual(result?.layout.size.height, 100)
            expectation.fulfill()
        }

        wait(for: [expectation], timeout: 5.0)
    }

    func testAsyncRenderWithRasterization() {
        let expectation = expectation(description: "completion called")
        let spec = RenderSpec.block(BlockSpec(color: .red, cornerRadius: 8, size: CGSize(width: 100, height: 100)))

        AsyncRenderer.shared.render(
            spec: spec,
            constrainedTo: CGSize(width: 200, height: 200),
            rasterize: true
        ) { result in
            XCTAssertNotNil(result)
            XCTAssertNotNil(result?.rasterizedImage)
            let imageSize = result?.rasterizedImage?.size
            XCTAssertNotNil(imageSize)
            expectation.fulfill()
        }

        wait(for: [expectation], timeout: 5.0)
    }

    func testCancelPreventsCompletion() {
        let expectation = expectation(description: "completion called")
        expectation.isInverted = true
        let key = "test-cancel"
        let spec = RenderSpec.block(BlockSpec(color: .red, size: CGSize(width: 100, height: 100)))

        let renderer = AsyncRenderer()
        renderer.render(spec: spec, constrainedTo: CGSize(width: 200, height: 200), key: key) { _ in
            expectation.fulfill()
        }
        renderer.cancel(key: key)

        wait(for: [expectation], timeout: 1.0)
    }

    // MARK: - TextLayoutEngine

    func testTextLayoutEngineMeasure() {
        let attrStr = NSAttributedString(string: "Hello, World!", attributes: [.font: UIFont.systemFont(ofSize: 17)])
        let result = TextLayoutEngine.measure(attributedString: attrStr, constrainedTo: CGSize(width: 300, height: 1000))
        XCTAssertGreaterThan(result.size.width, 0)
        XCTAssertGreaterThan(result.size.height, 0)
        XCTAssertGreaterThan(result.lineCount, 0)
    }

    func testTextLayoutEngineAsync() {
        let expectation = expectation(description: "completion called")
        let attrStr = NSAttributedString(string: "Hello async text!", attributes: [.font: UIFont.systemFont(ofSize: 17)])

        TextLayoutEngine.shared.layout(
            attributedString: attrStr,
            constrainedTo: CGSize(width: 200, height: 1000)
        ) { result in
            XCTAssertGreaterThan(result.size.width, 0)
            XCTAssertGreaterThan(result.lineCount, 0)
            expectation.fulfill()
        }

        wait(for: [expectation], timeout: 5.0)
    }

    func testCancelAll() {
        let engine = TextLayoutEngine()
        engine.cancelAll()
        // Should not crash, just verify it runs
    }

    func testClearCache() {
        TextLayoutEngine.shared.clearCache()
        // Should not crash
    }
}
#else

// macOS fallback — verify types compile
final class AsyncRendererTests: XCTestCase {
    func testPlaceholder() {
        // UIKit-only tests — skipped on macOS
    }
}
#endif
