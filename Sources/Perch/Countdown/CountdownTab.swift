import SwiftUI

struct CountdownTab: View {
    @ObservedObject var countdown: Countdown

    var body: some View {
        VStack(spacing: 14) {
            if let end = countdown.endDate {
                RemainingTime(end: end).font(.system(size: 46, weight: .semibold, design: .rounded))
                Button("Cancel", action: countdown.clear)
            } else if countdown.isFinished {
                Text("Time’s up").font(.system(size: 28, weight: .semibold)).foregroundStyle(.orange)
                Button("OK", action: countdown.clear)
            } else {
                Text("Set a timer").font(.system(size: 15, weight: .semibold)).foregroundStyle(.white)
                HStack(spacing: 10) {
                    ForEach([1, 5, 10, 15, 25, 45], id: \.self) { minutes in
                        Button { countdown.start(minutes: minutes) } label: {
                            VStack(spacing: 0) {
                                Text("\(minutes)").font(.system(size: 20, weight: .semibold, design: .rounded))
                                Text("min").font(.system(size: 10)).foregroundStyle(.secondary)
                            }
                            .frame(width: 62, height: 58)
                            .background(.white.opacity(0.12), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(.white)
                        .accessibilityLabel("\(minutes) minutes")
                    }
                }
            }
        }
    }
}

struct RemainingTime: View {
    let end: Date

    var body: some View {
        Text(timerInterval: Date()...max(end, Date()), countsDown: true)
            .monospacedDigit()
            .foregroundStyle(.orange)
    }
}
