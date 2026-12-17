import SwiftUI

struct CoverImage: View {
    @ObservedObject var media: Media
    let size: CGFloat
    let cornerRadius: CGFloat

    var body: some View {
        Group {
            if let image = media.artwork ?? media.appIcon {
                Image(nsImage: image).resizable().aspectRatio(contentMode: .fill)
            } else {
                Image(systemName: "music.note")
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
    }
}
