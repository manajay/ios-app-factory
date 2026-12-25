import Alamofire
import Foundation

/// Retries transient HTTP status codes and URL loading errors up to a fixed
/// total number of attempts. The default delay is constant; callers can
/// subclass or provide another interceptor for exponential backoff.
public struct RetryInterceptor: NetworkInterceptor {
    public let maxAttempts: Int
    public let delay: TimeInterval
    public let retryableStatusCodes: Set<Int>
    public let retryableURLErrorCodes: Set<URLError.Code>

    public init(
        maxAttempts: Int = 3,
        delay: TimeInterval = 0.5,
        retryableStatusCodes: Set<Int> = [408, 429, 500, 502, 503, 504],
        retryableURLErrorCodes: Set<URLError.Code> = [
            .timedOut,
            .networkConnectionLost,
            .notConnectedToInternet,
            .cannotConnectToHost
        ]
    ) {
        self.maxAttempts = max(1, maxAttempts)
        self.delay = max(0, delay)
        self.retryableStatusCodes = retryableStatusCodes
        self.retryableURLErrorCodes = retryableURLErrorCodes
    }

    public func shouldRetry(
        response: HTTPURLResponse?,
        data: Data?,
        error: Error?,
        attempt: Int
    ) async -> Bool {
        guard attempt < maxAttempts else { return false }

        if let statusCode = response?.statusCode,
           retryableStatusCodes.contains(statusCode) {
            return true
        }

        let urlError = (error as? URLError)
            ?? (error as? AFError)?.underlyingError as? URLError
        if let code = urlError?.code {
            return retryableURLErrorCodes.contains(code)
        }
        return false
    }

    public func retryDelay(attempt: Int) async -> TimeInterval { delay }
}
