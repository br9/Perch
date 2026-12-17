import AppKit

@MainActor
final class Countdown: ObservableObject {
    @Published private(set) var endDate: Date?
    @Published private(set) var isFinished = false

    private var timer: Timer?

    func start(minutes: Int) {
        let end = Date().addingTimeInterval(TimeInterval(minutes * 60))
        isFinished = false
        endDate = end
        timer?.invalidate()
        let timer = Timer(fire: end, interval: 0, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated { self?.finish() }
        }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    func clear() {
        timer?.invalidate()
        timer = nil
        endDate = nil
        isFinished = false
    }

    private func finish() {
        endDate = nil
        isFinished = true
        for delay in [0.0, 1.5, 3.0] {
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                NSSound(named: "Glass")?.play()
            }
        }
    }
}
