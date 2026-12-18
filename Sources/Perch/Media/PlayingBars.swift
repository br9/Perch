import SwiftUI

/// Uses Core Animation; a continuous SwiftUI animation would waste CPU.
struct PlayingBars: NSViewRepresentable {
    let color: NSColor

    func makeNSView(context: Context) -> BarsView { BarsView() }
    func updateNSView(_ view: BarsView, context: Context) { view.color = color }

    final class BarsView: NSView {
        var color = NSColor.systemGreen {
            didSet { bars.forEach { $0.backgroundColor = color.cgColor } }
        }

        private let bars = (0..<4).map { _ in CALayer() }

        init() {
            super.init(frame: .zero)
            wantsLayer = true
            for bar in bars {
                bar.cornerRadius = 1.25
                layer?.addSublayer(bar)
            }
        }

        required init?(coder: NSCoder) { nil }

        override func layout() {
            super.layout()
            for (index, bar) in bars.enumerated() {
                bar.bounds = CGRect(x: 0, y: 0, width: 2.5, height: bounds.height)
                bar.position = CGPoint(x: 2 + CGFloat(index) * 4, y: bounds.midY)
            }
        }

        // Layers lose their animations when they leave a window. Six discrete frames
        // a second wake the GPU far less than a continuous animation. No frame rate range:
        // macOS deferred such low-priority animations while switching apps, so the bars froze.
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            guard window != nil else { return }
            let heights: [[Double]] = [
                [0.3, 0.7, 1, 0.6, 0.4, 0.8], [0.9, 0.5, 0.3, 0.8, 1, 0.4],
                [0.5, 1, 0.6, 0.3, 0.7, 0.9], [0.7, 0.3, 0.8, 1, 0.5, 0.3],
            ]
            for (bar, values) in zip(bars, heights) {
                let animation = CAKeyframeAnimation(keyPath: "transform.scale.y")
                animation.values = values
                animation.calculationMode = .discrete
                animation.duration = 1
                animation.repeatCount = .infinity
                bar.add(animation, forKey: "bounce")
            }
        }
    }
}
