import Foundation
import ReactiveKit

/// Protocol for feed service
protocol FeedService {
    func loadFeed(cursor: String?) async throws -> FeedResponse
    func like(item: String) async throws
    func unlike(item: String) async throws
    func follow(user: String) async throws
}

struct FeedResponse {
    let items: [FeedItem]
    let nextCursor: String?
    let hasMore: Bool
}

/// Feed service implementation with demo data
final class FeedServiceImpl: FeedService {
    private var demoItems: [FeedItem] = []

    init() {
        seedDemoData()
    }

    func loadFeed(cursor: String?) async throws -> FeedResponse {
        try await Task.sleep(nanoseconds: 300_000_000)

        let startIndex: Int
        if let cursor = cursor, let index = demoItems.firstIndex(where: { $0.id == cursor }) {
            startIndex = index + 1
        } else {
            startIndex = 0
        }

        let endIndex = min(startIndex + 10, demoItems.count)
        let items = Array(demoItems[startIndex..<endIndex])
        let hasMore = endIndex < demoItems.count
        let nextCursor = hasMore ? items.last?.id : nil

        return FeedResponse(items: items, nextCursor: nextCursor, hasMore: hasMore)
    }

    func like(item: String) async throws {
        if let index = demoItems.firstIndex(where: { $0.id == item }) {
            demoItems[index].isLiked = true
            demoItems[index].likeCount += 1
        }
    }

    func unlike(item: String) async throws {
        if let index = demoItems.firstIndex(where: { $0.id == item }) {
            demoItems[index].isLiked = false
            demoItems[index].likeCount = max(0, demoItems[index].likeCount - 1)
        }
    }

    func follow(user: String) async throws {
        // Demo: no-op
    }

    private func seedDemoData() {
        let authors = [
            FeedAuthor(id: "u1", name: "Alice", isFollowing: true),
            FeedAuthor(id: "u2", name: "Bob", isFollowing: false),
            FeedAuthor(id: "u3", name: "Charlie", isFollowing: true),
            FeedAuthor(id: "u4", name: "Diana", isFollowing: false),
        ]

        demoItems = (0..<20).map { i in
            FeedItem(
                id: "feed_\(i)",
                author: authors[i % authors.count],
                mediaURL: URL(string: "https://example.com/video/\(i)")!,
                mediaType: i % 3 == 0 ? .image : .video,
                caption: "Check out this content #\(i) 🎉",
                likeCount: Int.random(in: 10...10000),
                commentCount: Int.random(in: 0...500),
                shareCount: Int.random(in: 0...200),
                isLiked: Bool.random(),
                createdAt: Date().addingTimeInterval(-Double(i) * 3600)
            )
        }
    }
}

/// Feed view model
final class FeedViewModel {
    private let service: FeedService

    let items = Observable<[FeedItem]>([])
    let isLoading = Observable<Bool>(false)
    let errorMessage = Observable<String?>(nil)

    private var currentCursor: String?
    private var hasMore = true

    init(service: FeedService) {
        self.service = service
    }

    func loadInitial() {
        guard items.value.isEmpty else { return }
        loadMore()
    }

    func loadMore() {
        guard !isLoading.value, hasMore else { return }
        isLoading.value = true

        Task {
            do {
                let response = try await service.loadFeed(cursor: currentCursor)
                await MainActor.run {
                    items.value.append(contentsOf: response.items)
                    currentCursor = response.nextCursor
                    hasMore = response.hasMore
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

    func refresh() async {
        currentCursor = nil
        hasMore = true

        do {
            let response = try await service.loadFeed(cursor: nil)
            await MainActor.run {
                items.value = response.items
                currentCursor = response.nextCursor
                hasMore = response.hasMore
            }
        } catch {
            await MainActor.run {
                errorMessage.value = error.localizedDescription
            }
        }
    }

    func toggleLike(for item: FeedItem) {
        Task {
            if item.isLiked {
                try? await service.unlike(item: item.id)
            } else {
                try? await service.like(item: item.id)
            }
            await MainActor.run {
                if let index = items.value.firstIndex(where: { $0.id == item.id }) {
                    items.value[index].isLiked.toggle()
                    items.value[index].likeCount += items.value[index].isLiked ? 1 : -1
                }
            }
        }
    }
}
