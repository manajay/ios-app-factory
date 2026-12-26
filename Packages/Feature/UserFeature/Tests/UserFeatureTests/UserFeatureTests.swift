import XCTest
@testable import UserImpl
@testable import UserInterface

final class UserFeatureTests: XCTestCase {
    
    var userService: UserServiceProtocol!
    
    override func setUp() {
        super.setUp()
        userService = UserServiceImpl()
    }
    
    override func tearDown() {
        userService = nil
        super.tearDown()
    }
    
    func testGetUser() async throws {
        let user = try await userService.getUser(id: "123")
        
        XCTAssertEqual(user.id, "123")
        XCTAssertEqual(user.nickname, "User_123")
        XCTAssertNotNil(user.avatarURL)
    }
    
    func testUpdateUser() async throws {
        let originalUser = try await userService.getUser(id: "123")
        
        var updatedUser = originalUser
        updatedUser = UserDTO(id: "123", nickname: "NewName", avatarURL: originalUser.avatarURL)
        
        try await userService.updateUser(updatedUser)
        
        let currentUser = try await userService.getCurrentUser()
        XCTAssertEqual(currentUser?.nickname, "NewName")
    }
    
    func testLogout() async throws {
        let user = try await userService.getUser(id: "123")
        try await userService.updateUser(user)
        
        var currentUser = try await userService.getCurrentUser()
        XCTAssertNotNil(currentUser)
        
        await userService.logout()
        
        currentUser = try await userService.getCurrentUser()
        XCTAssertNil(currentUser)
    }
}
