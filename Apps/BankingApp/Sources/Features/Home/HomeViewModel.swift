import Foundation
import Combine

/// Home view model — account overview data.
final class HomeViewModel {

    struct AccountInfo {
        let accountNumber: String  // masked: ****1234
        let balance: Double
        let accountName: String
    }

    @Published var accounts: [AccountInfo] = []
    @Published var isLoading = false

    func loadAccounts() {
        isLoading = true
        // In production: fetch via APIService with signed request
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            self.accounts = [
                AccountInfo(accountNumber: "****1234", balance: 52380.50, accountName: "Savings"),
                AccountInfo(accountNumber: "****5678", balance: 12450.00, accountName: "Checking"),
            ]
            self.isLoading = false
        }
    }
}
