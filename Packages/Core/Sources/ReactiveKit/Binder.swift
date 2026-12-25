import Foundation
import Combine

/// Bind an Observable's value to another Observable.
public func bind<T>(_ source: Observable<T>, to target: Observable<T>) -> AnyCancellable {
    source.publisher
        .sink { target.value = $0 }
}

/// Bind a Combine Publisher to an Observable.
public func bind<T, P: Publisher>(_ publisher: P, to target: Observable<T>) -> AnyCancellable where P.Output == T, P.Failure == Never {
    publisher
        .sink { target.value = $0 }
}
