import Foundation
import DI
import ReactiveKit

/// View model for the chat list page
final class ChatListViewModel {
    private let service: ChatService

    // Observable state
    let conversations = Observable<[Conversation]>([])
    let isLoading = Observable<Bool>(false)
    let errorMessage = Observable<String?>(nil)
    let searchQuery = Observable<String>("")

    init(service: ChatService) {
        self.service = service
    }

    /// Load all conversations
    func loadConversations() {
        isLoading.value = true
        errorMessage.value = nil

        Task {
            do {
                let result = try await service.loadConversations()
                await MainActor.run {
                    conversations.value = result
                    isLoading.value = false
                }
            } catch {
                await MainActor.run {
                    errorMessage.value = error.localizedDescription
                    isLoading.value = false
                }
            }
        }
    }

    /// Search conversations
    func search(query: String) {
        searchQuery.value = query

        guard !query.isEmpty else {
            loadConversations()
            return
        }

        Task {
            do {
                let result = try await service.searchConversations(query: query)
                await MainActor.run {
                    conversations.value = result
                }
            } catch {
                await MainActor.run {
                    errorMessage.value = error.localizedDescription
                }
            }
        }
    }

    /// Refresh conversations (pull-to-refresh)
    func refresh() async {
        do {
            let result = try await service.loadConversations()
            await MainActor.run {
                conversations.value = result
            }
        } catch {
            await MainActor.run {
                errorMessage.value = error.localizedDescription
            }
        }
    }
}
