import SwiftUI

struct PhotoThumbnail: View {
    let url: URL
    @State private var image: UIImage?

    var body: some View {
        Color.clear
            .overlay {
                if let image {
                    Image(uiImage: image).resizable().scaledToFill()
                } else {
                    Theme.surface
                }
            }
            .clipped()
            .task(id: url) { image = await ImageLoader.image(at: url, maxPixels: 400) }
    }
}
