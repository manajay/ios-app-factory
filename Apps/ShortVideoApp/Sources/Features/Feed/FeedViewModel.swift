import Foundation
import Combine

/// Feed view model — manages video feed data and preloading.
final class FeedViewModel {

    struct VideoItem: Identifiable {
        let id: String
        let videoURL: URL
        let thumbnailURL: URL?
        let author: String
        let description: String
        let likeCount: Int
    }

    @Published var videos: [VideoItem] = []
    @Published var isLoading = false

    private let videoService: VideoService

    init(videoService: VideoService) {
        self.videoService = videoService
    }

    func loadFeed() {
        isLoading = true
        // Demo data — in production: fetch from API
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in
            self?.videos = (0..<10).map { i in
                VideoItem(
                    id: "video-\(i)",
                    videoURL: URL(string: "https://cdn.example.com/video/\(i).mp4")!,
                    thumbnailURL: URL(string: "https://cdn.example.com/thumb/\(i).jpg"),
                    author: "Creator \(i)",
                    description: "Video #\(i) description",
                    likeCount: Int.random(in: 100...99999)
                )
            }
            self?.isLoading = false

            // Preload first batch of videos
            let urls = self?.videos.map(\.videoURL) ?? []
            self?.videoService.preload(urls: urls)
        }
    }

    func loadMore() {
        // Pagination — load next batch
        let start = videos.count
        let more = (0..<10).map { i in
            VideoItem(
                id: "video-\(start + i)",
                videoURL: URL(string: "https://cdn.example.com/video/\(start + i).mp4")!,
                thumbnailURL: URL(string: "https://cdn.example.com/thumb/\(start + i).jpg"),
                author: "Creator \(start + i)",
                description: "Video #\(start + i) description",
                likeCount: Int.random(in: 100...99999)
            )
        }
        videos.append(contentsOf: more)

        // Preload the new batch
        let urls = more.map(\.videoURL)
        videoService.preload(urls: urls)
    }
}
