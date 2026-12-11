import SwiftUI

struct CoverImageView: View {
    let url: URL?
    let title: String
    var cornerRadius: CGFloat = 12
    var isCircular: Bool = false
    var maxPixelSize: CGFloat = 240

    @State private var loadedImage: UIImage?

    var body: some View {
        // Color.clear anchors layout bounds so scaledToFill() never overflows horizontally
        Color.clear
            .overlay {
                if let loadedImage {
                    Image(uiImage: loadedImage)
                        .resizable()
                        .scaledToFill()
                } else {
                    ZStack {
                        LinearGradient(
                            colors: [Color(hex: "#27272A"), Color(hex: "#18181B")],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                        Image(systemName: "music.note")
                            .font(.system(size: 20, weight: .semibold))
                            .foregroundStyle(VelarTheme.titanium.opacity(0.6))
                    }
                }
            }
            .clipped()
            .clipShape(
                isCircular
                    ? SwiftUI.AnyShape(Circle())
                    : SwiftUI.AnyShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            )
            .task(id: url?.absoluteString) {
                loadedImage = nil
                guard let url else { return }
                let img = await ArtworkLoader.shared.image(for: url, maxPixelSize: maxPixelSize)
                if !Task.isCancelled {
                    loadedImage = img
                }
            }
    }
}
