import QuickLookThumbnailing
import SwiftUI

struct Thumbnail: View {
    private static let cache: NSCache<NSString, NSImage> = {
        let cache = NSCache<NSString, NSImage>()
        cache.countLimit = 384
        cache.totalCostLimit = 48 * 1024 * 1024
        return cache
    }()
    let item: Entry, size: CGFloat
    @State private var image: NSImage?
    var body: some View {
        Group {
            if let image {
                Image(nsImage: image).resizable().scaledToFit()
            } else {
                Image(systemName: item.directory ? "folder.fill" : "doc").resizable().scaledToFit()
                    .foregroundStyle(.secondary)
            }
        }.frame(width: size, height: size).task(
            id: "\(item.url.path)\n\(item.modified.timeIntervalSinceReferenceDate):\(size)"
        ) {
            image = nil
            let key = "\(item.url.path)\n\(item.modified.timeIntervalSinceReferenceDate):\(size)" as NSString
            if let cached = Self.cache.object(forKey: key) {
                image = cached
                return
            }
            guard !item.directory else { return }
            let request = QLThumbnailGenerator.Request(
                fileAt: item.url, size: CGSize(width: size, height: size), scale: 2,
                representationTypes: .thumbnail)
            let generator = QLThumbnailGenerator.shared
            do {
                let result = try await withTaskCancellationHandler(
                    operation: { try await generator.generateBestRepresentation(for: request) },
                    onCancel: { generator.cancel(request) })
                if !Task.isCancelled {
                    image = result.nsImage
                    Self.cache.setObject(
                        result.nsImage, forKey: key, cost: result.cgImage.bytesPerRow * result.cgImage.height)
                }
            } catch { image = nil }
        }
    }
}
