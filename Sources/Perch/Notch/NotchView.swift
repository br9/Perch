import SwiftUI

struct NotchView: View {
    static let animation = Animation.spring(duration: 0.28, bounce: 0.12)

    @ObservedObject var model: NotchModel

    var body: some View {
        ZStack(alignment: .topLeading) {
            UnevenRoundedRectangle(
                bottomLeadingRadius: model.isOpen ? 24 : 10,
                bottomTrailingRadius: model.isOpen ? 24 : 10,
                style: .continuous)
                .fill(.black)
            if model.isOpen {
                OpenPanel(model: model)
                    .transition(.opacity)
            } else {
                ClosedWings(model: model)
                    .frame(width: model.size.width, height: model.notchSize.height)
                    .transition(.opacity)
            }
        }
        .frame(width: model.size.width, height: model.size.height)
        .clipped()
        .offset(x: model.isOpen ? 0 : (model.wings.right - model.wings.left) / 2)
        .animation(Self.animation, value: model.size)
        .frame(width: NotchModel.openSize.width, height: NotchModel.openSize.height, alignment: .top)
        .environment(\.colorScheme, .dark)
    }
}

private struct ClosedWings: View {
    @ObservedObject var model: NotchModel

    var body: some View {
        let wings = model.wings
        HStack(spacing: 0) {
            if wings.left > 0 {
                HStack(spacing: 4) {
                    leading
                    if wings.right == 0 { trailing }
                }
                .frame(width: wings.left)
            }
            Spacer(minLength: 0)
            if wings.right > 0 {
                HStack(spacing: 4) {
                    if wings.left == 0 { leading }
                    trailing
                }
                .frame(width: wings.right)
            }
        }
        .font(.system(size: 12, weight: .semibold))
        .lineLimit(1)
    }

    @ViewBuilder private var leading: some View {
        switch model.activity {
        case .none: EmptyView()
        case .music: CoverImage(media: model.media, size: 20, cornerRadius: 5)
        case .countdown: Image(systemName: "timer").foregroundStyle(.orange)
        case .finished: Image(systemName: "bell.fill").foregroundStyle(.orange)
        }
    }

    @ViewBuilder private var trailing: some View {
        switch model.activity {
        case .none: EmptyView()
        case .music: PlayingBars(color: model.media.tint).frame(width: 16, height: 13)
        case .countdown: if let end = model.countdown.endDate { RemainingTime(end: end) }
        case .finished: Text("Done").foregroundStyle(.orange)
        }
    }
}
