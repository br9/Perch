import SwiftUI

struct OpenPanel: View {
    @ObservedObject var model: NotchModel

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                TabBar(tab: $model.tab)
                Spacer()
                IconButton(symbol: "gearshape.fill", label: "Settings", size: 13) { model.tab = .settings }
                    .foregroundStyle(model.tab == .settings ? .white : .secondary)
            }
            .padding(.horizontal, 16)
            .frame(height: model.notchSize.height)
            Group {
                switch model.tab {
                case .home: HomeTab(media: model.media, agenda: model.agenda)
                case .shelf: ShelfTab(shelf: model.shelf)
                case .countdown: CountdownTab(countdown: model.countdown)
                case .system: SystemTab(stats: model.stats)
                case .settings: SettingsTab(model: model, space: model.space)
                }
            }
            .padding(.horizontal, 22)
            .padding(.top, 10)
            .padding(.bottom, 6)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            if let name = model.frontApp?.localizedName {
                CompactToggle(appName: name, isOn: Binding(
                    get: { model.isFrontAppCompact }, set: model.setFrontAppCompact))
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .padding(.horizontal, 22)
                    .padding(.bottom, 12)
            }
        }
    }
}

private struct CompactToggle: View {
    let appName: String
    @Binding var isOn: Bool

    var body: some View {
        Toggle("Shrink in \(appName)", isOn: $isOn)
            .toggleStyle(.switch)
            .controlSize(.mini)
            .font(.system(size: 11))
            .foregroundStyle(.secondary)
            .lineLimit(1)
            .frame(height: 18)
    }
}

private struct TabBar: View {
    @Binding var tab: NotchModel.Tab

    private let items: [(tab: NotchModel.Tab, symbol: String, label: LocalizedStringKey)] = [
        (.home, "house.fill", "Home"), (.shelf, "tray.fill", "Shelf"),
        (.countdown, "timer", "Timer"), (.system, "chart.bar.fill", "System"),
    ]

    var body: some View {
        HStack(spacing: 4) {
            ForEach(items, id: \.tab) { item in
                IconButton(symbol: item.symbol, label: item.label, size: 13) { tab = item.tab }
                    .foregroundStyle(tab == item.tab ? .white : .secondary)
                    .background(tab == item.tab ? .white.opacity(0.16) : .clear, in: Capsule())
            }
        }
    }
}
