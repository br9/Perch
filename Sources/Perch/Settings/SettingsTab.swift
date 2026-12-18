import SwiftUI

struct SettingsTab: View {
    @ObservedObject var model: NotchModel
    @ObservedObject var space: MenuBarSpace

    var body: some View {
        VStack(spacing: 14) {
            row("Start at login") {
                Toggle("Start at login", isOn: Binding(
                    get: { model.launchesAtLogin }, set: model.setLaunchesAtLogin))
                    .labelsHidden().toggleStyle(.switch)
            }
            row("Adjust to app menus") {
                if space.isAllowed {
                    Label("On", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
                } else {
                    Button("Allow") {
                        space.requestAccess()
                        openPermissionSettings()
                    }
                }
            }
            row("Perch") { Button("Quit") { NSApp.terminate(nil) } }
        }
        .font(.system(size: 13))
        .foregroundStyle(.white)
        .controlSize(.small)
        .onAppear(perform: space.measure)
    }

    private func row(_ title: LocalizedStringKey, @ViewBuilder control: () -> some View) -> some View {
        HStack {
            Text(title)
            Spacer()
            control()
        }
    }

    private func openPermissionSettings() {
        let address = "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"
        if let url = URL(string: address) { NSWorkspace.shared.open(url) }
    }
}
