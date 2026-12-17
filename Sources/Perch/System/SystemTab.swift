import SwiftUI

struct SystemTab: View {
    @ObservedObject var stats: SystemStats

    var body: some View {
        HStack(spacing: 0) {
            Meter(label: "CPU", value: stats.cpu, color: .blue)
            Meter(label: "Memory", value: stats.memory, color: .purple)
            Meter(label: "Disk", value: stats.disk, color: .orange)
            if let battery = stats.battery { Meter(label: "Battery", value: battery, color: .green) }
        }
        .onAppear(perform: stats.start)
        .onDisappear(perform: stats.stop)
    }
}

private struct Meter: View {
    let label: LocalizedStringKey
    let value: Double
    let color: Color

    var body: some View {
        VStack(spacing: 8) {
            ZStack {
                Circle().stroke(.white.opacity(0.14), lineWidth: 7)
                Circle().trim(from: 0, to: min(max(value, 0), 1))
                    .stroke(color, style: StrokeStyle(lineWidth: 7, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                Text(value.formatted(.percent.precision(.fractionLength(0))))
                    .font(.system(size: 15, weight: .semibold, design: .rounded)).foregroundStyle(.white)
            }
            .frame(width: 76, height: 76)
            Text(label).font(.system(size: 12)).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}
