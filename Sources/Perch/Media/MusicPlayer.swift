import SwiftUI

struct MusicPlayer: View {
    @ObservedObject var media: Media

    var body: some View {
        HStack(spacing: 18) {
            CoverImage(media: media, size: 108, cornerRadius: 16)
                .background {
                    CoverImage(media: media, size: 108, cornerRadius: 16)
                        .blur(radius: 22)
                        .opacity(media.isPlaying ? 0.55 : 0)
                }
                .scaleEffect(media.isPlaying ? 1 : 0.92)
                .animation(.spring(duration: 0.35), value: media.isPlaying)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 0) {
                Text(media.title.isEmpty ? String(localized: "Nothing playing") : media.title)
                    .font(.system(size: 15, weight: .semibold)).foregroundStyle(.white)
                Text(media.artist).font(.system(size: 13)).foregroundStyle(Color(nsColor: media.tint))
                Spacer(minLength: 4)
                if media.duration > 0 { ProgressRow(media: media) }
                Spacer(minLength: 2)
                HStack(spacing: 14) {
                    IconButton(symbol: "backward.fill", label: "Previous", size: 17, action: media.previous)
                    IconButton(symbol: media.isPlaying ? "pause.fill" : "play.fill",
                               label: media.isPlaying ? "Pause" : "Play", size: 25,
                               action: media.playPause)
                    IconButton(symbol: "forward.fill", label: "Next", size: 17, action: media.next)
                }
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
            }
            .lineLimit(1)
        }
        .frame(height: 112)
    }
}

private struct ProgressRow: View {
    @ObservedObject var media: Media
    @State private var dragFraction: Double?

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let fraction = dragFraction ?? media.progress(at: context.date)
            VStack(spacing: 3) {
                GeometryReader { geometry in
                    ZStack(alignment: .leading) {
                        Capsule().fill(.white.opacity(0.2))
                        Capsule().fill(Color(nsColor: media.tint))
                            .frame(width: geometry.size.width * fraction)
                    }
                    .frame(height: 5)
                    .frame(maxHeight: .infinity)
                    .contentShape(Rectangle())
                    .gesture(DragGesture(minimumDistance: 0)
                        .onChanged { dragFraction = min(max($0.location.x / geometry.size.width, 0), 1) }
                        .onEnded { _ in
                            if let dragFraction { media.seek(to: dragFraction * media.duration) }
                            dragFraction = nil
                        })
                }
                .frame(height: 10)
                HStack {
                    Text(format(fraction * media.duration))
                    Spacer()
                    Text(format(media.duration))
                }
                .font(.system(size: 10, weight: .medium))
                .monospacedDigit()
                .foregroundStyle(.secondary)
            }
        }
        .accessibilityElement()
        .accessibilityLabel("Playback position")
    }

    private func format(_ seconds: TimeInterval) -> String {
        Duration.seconds(seconds.rounded(.down)).formatted(.time(pattern: .minuteSecond))
    }
}
