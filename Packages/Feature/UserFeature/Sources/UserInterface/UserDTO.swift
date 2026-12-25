import Foundation

/// 用户 DTO - 最小投影，避免胖接口
///
/// 只包含其他模块需要的字段，不包含完整 Entity。
/// 这样修改 User Entity 的其他字段不会导致全量重编。
public struct UserDTO: Codable, Sendable, Equatable {
    public let id: String
    public let nickname: String
    public let avatarURL: String?
    
    public init(id: String, nickname: String, avatarURL: String? = nil) {
        self.id = id
        self.nickname = nickname
        self.avatarURL = avatarURL
    }
}

/// 用户服务错误
public enum UserServiceError: Error, Sendable {
    case userNotFound
    case networkError(String)
    case unauthorized
}
