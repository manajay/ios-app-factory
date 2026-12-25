import XCTest
import Combine
@testable import ReactiveKit

final class ReactiveKitTests: XCTestCase {

    var bag = DisposeBag()

    // MARK: - Observable

    func testObservableInitialValue() {
        let observable = Observable(42)
        XCTAssertEqual(observable.value, 42)
    }

    func testObservableNotifiesOnValueChange() {
        let observable = Observable(0)
        var received: [Int] = []

        observable.observeNext { received.append($0) }.dispose(in: bag)
        observable.value = 1
        observable.value = 2

        XCTAssertEqual(received, [0, 1, 2])
    }

    func testObservableEmitsCurrentOnSubscribe() {
        let observable = Observable("hello")
        var received: [String] = []

        observable.observeNext { received.append($0) }.dispose(in: bag)

        XCTAssertEqual(received, ["hello"])
    }

    func testDisposableStopsNotifications() {
        let observable = Observable(0)
        var received: [Int] = []

        let disposable = observable.observeNext { received.append($0) }
        observable.value = 1
        disposable.dispose()
        observable.value = 2

        XCTAssertEqual(received, [0, 1])
    }

    func testObservableOnSpecificQueue() {
        let observable = Observable(0)
        var received: [Int] = []
        let expectation = self.expectation(description: "queue delivery")

        let queue = DispatchQueue(label: "test.queue")
        observable.observeNext(on: queue) { value in
            received.append(value)
            expectation.fulfill()
        }.dispose(in: bag)

        observable.value = 1
        waitForExpectations(timeout: 1.0)
        XCTAssertEqual(received, [0, 1])
    }

    // MARK: - Combine Bridge

    func testObservableAsCombinePublisher() {
        let observable = Observable(0)
        var received: [Int] = []

        observable.publisher
            .sink { received.append($0) }
            .store(in: bag)

        observable.value = 1
        observable.value = 2

        XCTAssertEqual(received, [0, 1, 2])
    }

    func testCombinePublisherToObservable() {
        let subject = PassthroughSubject<Int, Never>()
        let observable = makeObservable(subject.eraseToAnyPublisher(), initial: 0)
        var received: [Int] = []

        observable.observeNext { received.append($0) }.dispose(in: bag)

        subject.send(1)
        subject.send(2)

        XCTAssertEqual(received, [0, 1, 2])
    }

    func testCombineOperatorsOnObservable() {
        let observable = Observable(0)
        var received: [Int] = []

        observable.publisher
            .map { $0 * 10 }
            .filter { $0 > 5 }
            .sink { received.append($0) }
            .store(in: bag)

        observable.value = 1   // 10 → passes filter
        observable.value = 0   // 0  → filtered out
        observable.value = 3   // 30 → passes filter

        XCTAssertEqual(received, [10, 30])
    }

    // MARK: - DisposeBag

    func testDisposeBagCancelsAll() {
        let observable1 = Observable(0)
        let observable2 = Observable(0)
        var received1: [Int] = []
        var received2: [Int] = []

        observable1.observeNext { received1.append($0) }.dispose(in: bag)
        observable2.observeNext { received2.append($0) }.dispose(in: bag)

        observable1.value = 1
        observable2.value = 1

        bag.cancelAll()

        observable1.value = 2
        observable2.value = 2

        XCTAssertEqual(received1, [0, 1])
        XCTAssertEqual(received2, [0, 1])
    }

    func testDisposeBagStoreCancellable() {
        let subject = PassthroughSubject<String, Never>()
        var received: [String] = []

        subject.sink { received.append($0) }.store(in: bag)

        subject.send("a")
        bag.cancelAll()
        subject.send("b")

        XCTAssertEqual(received, ["a"])
    }

    // MARK: - Signal

    func testSignalSendAndObserve() {
        let signal = Signal<String>()
        var received: [String] = []

        signal.observe { received.append($0) }.dispose(in: bag)
        signal.send("a")
        signal.send("b")

        XCTAssertEqual(received, ["a", "b"])
    }

    func testSignalNoInitialValue() {
        let signal = Signal<Int>()
        var received: [Int] = []

        signal.observe { received.append($0) }.dispose(in: bag)

        XCTAssertTrue(received.isEmpty)
    }

    func testSignalMap() {
        let signal = Signal<Int>()
        let mapped = signal.map { $0 * 2 }
        var received: [Int] = []

        mapped.observe { received.append($0) }.dispose(in: bag)
        signal.send(3)
        signal.send(5)

        XCTAssertEqual(received, [6, 10])
    }

    func testSignalFilter() {
        let signal = Signal<Int>()
        let filtered = signal.filter { $0 > 2 }
        var received: [Int] = []

        filtered.observe { received.append($0) }.dispose(in: bag)
        signal.send(1)
        signal.send(3)
        signal.send(2)
        signal.send(5)

        XCTAssertEqual(received, [3, 5])
    }

    func testSignalAsCombinePublisher() {
        let signal = Signal<String>()
        var received: [String] = []

        signal.publisher
            .sink { received.append($0) }
            .store(in: bag)

        signal.send("hello")
        signal.send("world")

        XCTAssertEqual(received, ["hello", "world"])
    }

    // MARK: - Binder

    func testBindSourceToTarget() {
        let source = Observable(10)
        let target = Observable(0)

        let cancellable = ReactiveKit.bind(source, to: target)
        cancellable.store(in: bag)

        XCTAssertEqual(target.value, 10) // initial sync

        source.value = 20
        XCTAssertEqual(target.value, 20)

        source.value = 30
        XCTAssertEqual(target.value, 30)

        cancellable.cancel()
        source.value = 40
        XCTAssertEqual(target.value, 30) // no longer bound
    }
}
