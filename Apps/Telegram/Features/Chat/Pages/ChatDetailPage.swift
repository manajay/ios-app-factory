import Foundation
import DI
import ReactiveKit

/// View model for the chat detail page
final class ChatDetailViewModel {
    private let service: ChatService
    private let chatId: String

    // Observable state
    let messages = Observable<[Message]>([])
    let conversation = Observable<Conversation?>(nil)
    let isLoading = Observable<Bool>(false)
    let isSending = Observable<Bool>(false)
    let errorMessage = Observable<String?>(nil)
    let inputText = Observable<String>("")

    init(chatId: String, service: ChatService) {
        self.chatId = chatId
        self.service = service
    }

    /// Load messages for this chat
    func loadMessages() {
        isLoading.value = true
        errorMessage.value = nil

        Task {
            do {
                let result = try await service.loadMessages(conversationId: chatId, before: nil)
                await MainActor.run {
                    messages.value = result
                    isLoading.value = false
                }
                // Mark as read
                try? await service.markAsRead(conversationId: chatId)
            } catch {
                await MainActor.run {
                    errorMessage.value = error.localizedDescription
                    isLoading.value = false
                }
            }
        }
    }

    /// Load more messages (for pagination)
    func loadMoreMessages() async {
        guard let oldestMessage = messages.value.first else { return }

        do {
            let olderMessages = try await service.loadMessages(
                conversationId: chatId,
                before: oldestMessage.timestamp
            )
            await MainActor.run {
                messages.value = olderMessages + messages.value
            }
        } catch {
            await MainActor.run {
                errorMessage.value = error.localizedDescription
            }
        }
    }

    /// Send a message
    func sendMessage() {
        let text = inputText.value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }

        isSending.value = true
        inputText.value = ""

        Task {
            do {
                let message = try await service.sendMessage(conversationId: chatId, text: text)
                await MainActor.run {
                    messages.value.append(message)
                    isSending.value = false
                }
            } catch {
                await MainActor.run {
                    errorMessage.value = error.localizedDescription
                    isSending.value = false
                    inputText.value = text // Restore text on failure
                }
            }
        }
    }
}
