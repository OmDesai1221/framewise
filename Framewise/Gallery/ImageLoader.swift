import ImageIO
import UIKit

/// Decodes photos at the size they will be shown, so a 12-megapixel file never fills memory.
enum ImageLoader {
    private static let cache: NSCache<NSString, UIImage> = {
        let cache = NSCache<NSString, UIImage>()
        cache.countLimit = 150
        return cache
    }()

    static func image(at url: URL, maxPixels: Int) async -> UIImage? {
        let key = "\(url.lastPathComponent)-\(maxPixels)" as NSString
        if let cached = cache.object(forKey: key) { return cached }
        let image = await Task.detached(priority: .userInitiated) { decode(url, maxPixels: maxPixels) }.value
        // Only thumbnails are cached; full-screen images are too large to keep.
        if let image, maxPixels <= 600 { cache.setObject(image, forKey: key) }
        return image
    }

    private static func decode(_ url: URL, maxPixels: Int) -> UIImage? {
        let sourceOptions = [kCGImageSourceShouldCache: false] as CFDictionary
        guard let source = CGImageSourceCreateWithURL(url as CFURL, sourceOptions) else { return nil }
        let options = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixels
        ] as [CFString: Any] as CFDictionary
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options).map { UIImage(cgImage: $0) }
    }
}
