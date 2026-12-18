import Combine
import SwiftUI

private final class NotchPanel: NSPanel {
    // By default AppKit pushes windows below the menu bar.
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect { frameRect }
}

private final class HostingView: NSHostingView<NotchView> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

private final class HoverView: NSView {
    var onMouseEntered: () -> Void = {}
    var onDragEntered: () -> Void = {}
    var onDrop: ([URL]) -> Void = { _ in }

    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
        // Ignore files dragged out of the shelf itself.
        guard sender.draggingSource == nil else { return [] }
        onDragEntered()
        return .copy
    }

    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        let options: [NSPasteboard.ReadingOptionKey: Any] = [.urlReadingFileURLsOnly: true]
        let urls = sender.draggingPasteboard.readObjects(forClasses: [NSURL.self], options: options) as? [URL] ?? []
        onDrop(urls)
        return !urls.isEmpty
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach(removeTrackingArea)
        addTrackingArea(NSTrackingArea(
            rect: .zero, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect],
            owner: self))
    }

    override func mouseEntered(with event: NSEvent) {
        super.mouseEntered(with: event)
        onMouseEntered()
    }
}

@MainActor
final class NotchWindowController {
    private static let animationDuration = 0.18
    /// Passing over the notch on the way to a menu should not open the panel.
    private static let openDelay = 0.06

    private let model: NotchModel
    private let panel: NotchPanel
    private let content: HostingView
    /// Holds the content at a fixed place on screen; its mask decides what is visible.
    private let stage = NSView()
    private let reveal = CAShapeLayer()
    private var notchRect = NSRect.zero
    private var targetFrame = NSRect.zero
    private var shrink: DispatchWorkItem?
    private var mouseCheck: Timer?
    private var cancellables: Set<AnyCancellable> = []

    init(model: NotchModel) {
        self.model = model
        panel = NotchPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
                           backing: .buffered, defer: false)
        content = HostingView(rootView: NotchView(model: model))
        panel.level = .statusBar + 2
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = false
        panel.hidesOnDeactivate = false

        content.safeAreaRegions = []
        content.sizingOptions = []
        content.setFrameSize(NotchModel.openSize)
        stage.frame.size = NotchModel.openSize
        stage.wantsLayer = true
        stage.addSubview(content)
        reveal.frame = stage.bounds
        stage.layer?.mask = reveal
        let hoverView = HoverView()
        hoverView.autoresizesSubviews = false
        hoverView.onMouseEntered = { [weak self] in self?.scheduleOpen() }
        hoverView.onDragEntered = { [weak self] in
            self?.model.tab = .shelf
            self?.open()
        }
        hoverView.onDrop = { [weak self] in self?.model.shelf.add($0) }
        hoverView.registerForDraggedTypes([.fileURL])
        hoverView.addSubview(stage)
        panel.contentView = hoverView

        NotificationCenter.default
            .publisher(for: NSApplication.didChangeScreenParametersNotification)
            .sink { [weak self] _ in self?.locateNotch() }
            .store(in: &cancellables)
        // Undocumented, but the only notice when focus moves between windows of the same app
        // on two displays. Other cases are covered by the app activation.
        let activeDisplayDidChange = Notification.Name("NSWorkspaceActiveDisplayDidChangeNotification")
        let workspace = NSWorkspace.shared.notificationCenter
        workspace.publisher(for: activeDisplayDidChange)
            .merge(with: workspace.publisher(for: NSWorkspace.didActivateApplicationNotification))
            .sink { [weak self] _ in self?.updateActiveMenus() }
            .store(in: &cancellables)
        // objectWillChange fires before the change; read the new value on the next turn.
        model.objectWillChange
            .receive(on: DispatchQueue.main)
            .sink { [weak self] in self?.updateFrame() }
            .store(in: &cancellables)
        locateNotch()
    }

    private var notchScreen: NSScreen? {
        NSScreen.screens.first { $0.safeAreaInsets.top > 0 }
    }

    /// Without separate Spaces only the primary display has a menu bar.
    private func updateActiveMenus() {
        let menuScreen = NSScreen.screensHaveSeparateSpaces ? NSScreen.main : NSScreen.screens.first
        let isActive = menuScreen == notchScreen
        if model.hasActiveMenus != isActive { model.hasActiveMenus = isActive }
    }

    private func locateNotch() {
        guard let screen = notchScreen,
              let left = screen.auxiliaryTopLeftArea, let right = screen.auxiliaryTopRightArea
        else {
            panel.orderOut(nil)
            return
        }
        let height = screen.safeAreaInsets.top
        notchRect = NSRect(x: screen.frame.minX + left.width, y: screen.frame.maxY - height,
                           width: screen.frame.width - left.width - right.width, height: height)
        model.notchSize = notchRect.size
        updateActiveMenus()
        // Measurements use a top-left origin; the x axis is shared.
        model.space.notch = notchRect
        model.space.measure()
        targetFrame = currentFrame
        setPanelFrame(targetFrame)
        revealFrame(targetFrame, animated: false)
        panel.orderFrontRegardless()
    }

    private var openFrame: NSRect {
        let size = NotchModel.openSize
        return NSRect(x: notchRect.midX - size.width / 2, y: notchRect.maxY - size.height,
                      width: size.width, height: size.height)
    }

    private var currentFrame: NSRect {
        guard !model.isOpen else { return openFrame }
        return NSRect(x: notchRect.minX - model.wing, y: notchRect.minY,
                      width: notchRect.width + model.wing, height: notchRect.height)
    }

    /// The content stays fixed on screen; the window only changes which part is visible.
    private func setPanelFrame(_ frame: NSRect) {
        // AppKit rounds window frames to whole points, but some displays report a fractional
        // notch height. Without this the content would sit slightly below the screen edge.
        let frame = frame.integral
        stage.setFrameOrigin(NSPoint(x: openFrame.minX - frame.minX, y: openFrame.minY - frame.minY))
        panel.setFrame(frame, display: true)
    }

    /// Grows at once but shrinks after the animation, so content is never clipped and
    /// the closed window does not block clicks on menus.
    private func updateFrame() {
        let target = currentFrame
        guard target != targetFrame, notchRect.width > 0 else { return }
        targetFrame = target
        revealFrame(target, animated: true)
        shrink?.cancel()
        setPanelFrame(panel.frame.union(target))
        let work = DispatchWorkItem { [weak self] in self?.setPanelFrame(target) }
        shrink = work
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.animationDuration + 0.1, execute: work)
    }

    /// Animates the visible part of the content to `frame`, given in screen coordinates.
    ///
    /// Core Animation runs this in the window server. A SwiftUI animation needs a new frame from
    /// Perch for every step, and macOS delays those while another app comes to the front, so
    /// the notch froze and then jumped.
    private func revealFrame(_ frame: NSRect, animated: Bool) {
        let rect = frame.offsetBy(dx: -openFrame.minX, dy: -openFrame.minY)
        let path = Self.notchPath(rect, radius: model.isOpen ? 24 : 10)
        let from = reveal.presentation()?.path ?? reveal.path
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        reveal.path = path
        CATransaction.commit()
        guard animated, let from else { return }
        let animation = CABasicAnimation(keyPath: "path")
        animation.fromValue = from
        animation.toValue = path
        animation.duration = Self.animationDuration
        animation.timingFunction = CAMediaTimingFunction(controlPoints: 0.2, 0.9, 0.3, 1)
        reveal.add(animation, forKey: "path")
    }

    /// A rectangle with rounded bottom corners, built the same way every time so that
    /// Core Animation can interpolate between any two of them.
    private static func notchPath(_ rect: NSRect, radius: CGFloat) -> CGPath {
        let radius = min(radius, rect.width / 2, rect.height)
        let path = CGMutablePath()
        path.move(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.minY + radius))
        path.addArc(tangent1End: CGPoint(x: rect.minX, y: rect.minY),
                    tangent2End: CGPoint(x: rect.minX + radius, y: rect.minY), radius: radius)
        path.addLine(to: CGPoint(x: rect.maxX - radius, y: rect.minY))
        path.addArc(tangent1End: CGPoint(x: rect.maxX, y: rect.minY),
                    tangent2End: CGPoint(x: rect.maxX, y: rect.minY + radius), radius: radius)
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.closeSubpath()
        return path
    }

    private func scheduleOpen() {
        guard !model.isOpen else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.openDelay) { [weak self] in
            guard let self, !model.isOpen, isMouseInside else { return }
            open()
        }
    }

    private func open() {
        guard !model.isOpen else { return }
        model.agenda.day = Calendar.current.startOfDay(for: .now)
        withAnimation(NotchView.animation) { model.isOpen = true }
        mouseCheck = Timer.scheduledTimer(withTimeInterval: 0.2, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, !self.isMouseInside else { return }
                self.close()
            }
        }
    }

    private func close() {
        mouseCheck?.invalidate()
        mouseCheck = nil
        withAnimation(NotchView.animation) { model.isOpen = false }
    }

    private var isMouseInside: Bool {
        currentFrame.insetBy(dx: -4, dy: -4).contains(NSEvent.mouseLocation)
    }
}
