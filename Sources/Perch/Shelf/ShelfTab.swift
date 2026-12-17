import SwiftUI

struct ShelfTab: View {
    @ObservedObject var shelf: Shelf

    var body: some View {
        if shelf.files.isEmpty {
            VStack(spacing: 8) {
                AirDropIcon(size: 44)
                Text("Drop files here").font(.system(size: 13, weight: .medium)).foregroundStyle(.white)
                Text("Keep them here or send them with AirDrop").font(.system(size: 11))
            }
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(.white.opacity(0.2), style: StrokeStyle(lineWidth: 1.5, dash: [6, 5]))
            }
        } else {
            VStack(spacing: 8) {
                ScrollView(.horizontal) {
                    LazyHStack(spacing: 12) {
                        ForEach(shelf.files, id: \.self) { url in
                            ShelfItem(url: url) { shelf.remove(url) }
                        }
                    }
                }
                .scrollIndicators(.never)
                HStack {
                    Text("\(shelf.files.count) files").foregroundStyle(.secondary)
                    Spacer()
                    Button("Clear", action: shelf.clear)
                    Button(action: shelf.airDrop) {
                        Label {
                            Text("AirDrop")
                        } icon: {
                            AirDropIcon(size: 14)
                        }
                    }
                }
                .font(.system(size: 12))
                .controlSize(.small)
            }
        }
    }
}

private struct AirDropIcon: View {
    let size: CGFloat

    var body: some View {
        if let icon = Shelf.airDropIcon {
            Image(nsImage: icon).resizable().frame(width: size, height: size)
        }
    }
}

private struct ShelfItem: View {
    let url: URL
    let remove: () -> Void

    var body: some View {
        VStack(spacing: 4) {
            Image(nsImage: NSWorkspace.shared.icon(forFile: url.path)).resizable().frame(width: 52, height: 52)
            Text(url.lastPathComponent).font(.system(size: 10)).lineLimit(1).truncationMode(.middle)
        }
        .frame(width: 78)
        .foregroundStyle(.white)
        .onDrag { NSItemProvider(contentsOf: url) ?? NSItemProvider() }
        .overlay(alignment: .topTrailing) {
            IconButton(symbol: "xmark.circle.fill", label: "Remove from shelf", size: 12, action: remove)
                .foregroundStyle(.secondary)
        }
    }
}
