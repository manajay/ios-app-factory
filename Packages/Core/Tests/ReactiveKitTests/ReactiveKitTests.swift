import XCTest
@testable import ReactiveKit

final class ReactiveKitTests: XCTestCase {

    // MARK: - Observable

    func testObservableInitialValue() {
        let observable = Observable(42)
        XCTAssertEqual(observable.value, 42)
    }

    func testObservableNotifiesOnValueChange() {
        let observable = Observable(0)
        var received: [Int] = []

        _ = observable.subscribe { received.append($0) }
        observable.value = 1
        observable.value = 2

        XCTAssertEqual(received, [0, 1, 2])
    }

    func testObservableEmitsCurrentOnSubscribe() {
        let observable = Observable("hello")
        var received: [String] = []

        _ = observable.subscribe { received.append($0) }

        XCTAssertEqual(received, ["hello"])
    }

    func testDisposableStopsNotifications() {
        let observable = Observable(0)
        var received: [Int] = []

        let disposable = observable.subscribe { received.append($0) }
        observable.value = 1
        disposable.dispose()
        observable.value = 2

        XCTAssertEqual(received, [0, 1])
    }

    // MARK: - CompositeDisposable

    func testCompositeDisposable() {
        let observable1 = Observable(0)
        let observable2 = Observable(0)
        var received1: [Int] = []
        var received2: [Int] = []

        let composite = CompositeDisposable()
        composite.add(observable1.subscribe { received1.append($0) })
        composite.add(observable2.subscribe { received2.append($0) })

        observable1.value = 1
        observable2.value = 1

        composite.dispose()

        observable1.value = 2
        observable2.value = 2

        XCTAssertEqual(received1, [0, 1])
        XCTAssertEqual(received2, [0, 1])
    }

    // MARK: - Signal

    func testSignalEmitAndSubscribe() {
        let signal = Signal<String>()
        var received: [String] = []

        _ = signal.subscribe { received.append($0) }
        signal.emit("a")
        signal.emit("b")

        XCTAssertEqual(received, ["a", "b"])
    }

    func testSignalNoInitialValue() {
        let signal = Signal<Int>()
        var received: [Int] = []

        _ = signal.subscribe { received.append($0) }

        XCTAssertTrue(received.isEmpty)
    }

    // MARK: - Binder

    func testBindSourceToTarget() {
        let source = Observable(10)
        let target = Observable(0)

        let disposable = ReactiveKit.bind(source, to: target)

        XCTAssertEqual(target.value, 10) // initial sync

        source.value = 20
        XCTAssertEqual(target.value, 20)

        source.value = 30
        XCTAssertEqual(target.value, 30)

        disposable.dispose()
        source.value = 40
        XCTAssertEqual(target.value, 30) // no longer bound
    }
}
