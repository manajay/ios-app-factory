import Foundation

public func bind<T>(_ source: Observable<T>, to target: Observable<T>) -> Disposable {
    source.subscribe { value in
        target.value = value
    }
}
