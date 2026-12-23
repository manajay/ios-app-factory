import Foundation

/// Errors exposed by the networking layer.
public enum NetworkError: Error {
    case invalidURL(String)
    case noData
    case http(statusCode: Int, data: Data)
    case decodingFailed(Error, Data)
    case underlying(Error)
}
