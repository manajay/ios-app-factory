import Foundation

/// Loads resources from the app's main bundle or a specified bundle.
public struct BundleResourceLoader: ResourceLoader {
    private let bundle: Bundle
    private let subdirectory: String?

    public init(bundle: Bundle = .main, subdirectory: String? = nil) {
        self.bundle = bundle
        self.subdirectory = subdirectory
    }

    public func load(from url: URL) async throws -> LoadedResource {
        // For file URLs, read directly
        if url.isFileURL {
            let data = try Data(contentsOf: url)
            return LoadedResource(data: data, url: url, mimeType: url.mimeType)
        }
        // For remote URLs, fall back to network loading
        let (data, response) = try await URLSession.shared.data(from: url)
        let mimeType = (response as? HTTPURLResponse)?.mimeType
        return LoadedResource(data: data, url: url, mimeType: mimeType)
    }

    public func load(named name: String, extension ext: String?) async throws -> LoadedResource {
        guard let url = bundle.url(forResource: name, withExtension: ext, subdirectory: subdirectory) else {
            throw ResourceLoaderError.resourceNotFound("\(name)\(ext.map { ".\($0)" } ?? "")")
        }
        let data = try Data(contentsOf: url)
        return LoadedResource(data: data, url: url, mimeType: url.mimeType)
    }
}

extension URL {
    var mimeType: String? {
        let ext = pathExtension.lowercased()
        switch ext {
        case "json": return "application/json"
        case "html", "htm": return "text/html"
        case "xml": return "application/xml"
        case "txt": return "text/plain"
        case "png": return "image/png"
        case "jpg", "jpeg": return "image/jpeg"
        case "gif": return "image/gif"
        case "svg": return "image/svg+xml"
        case "pdf": return "application/pdf"
        case "mp3": return "audio/mpeg"
        case "mp4": return "video/mp4"
        case "zip": return "application/zip"
        default: return nil
        }
    }
}
