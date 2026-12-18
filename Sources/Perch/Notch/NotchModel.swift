import AppKit
import Combine
import ServiceManagement

@MainActor
final class NotchModel: ObservableObject {
    enum Activity { case none, music, countdown, finished }
    enum Tab: CaseIterable { case home, shelf, countdown, system, settings }

    static let openSize = CGSize(width: 600, height: 224)
    private static let gap: CGFloat = 4

    let media = Media()
    let countdown = Countdown()
    let space = MenuBarSpace()
    let agenda = Agenda()
    let shelf = Shelf()
    let stats = SystemStats()

    @Published var isOpen = false
    @Published var tab = Tab.home
    @Published var notchSize = CGSize.zero
    /// False while the front app shows its menus on another display.
    @Published var hasActiveMenus = true
    @Published private(set) var launchesAtLogin = SMAppService.mainApp.status == .enabled

    @Published private(set) var frontApp = NSWorkspace.shared.menuBarOwningApplication
    /// Apps in which the notch stays at its physical size. Chrome is preset because its menus reach the notch.
    @Published private var compactApps = Set(
        UserDefaults.standard.stringArray(forKey: "compactApps") ?? ["com.google.Chrome"]) {
        didSet { UserDefaults.standard.set(Array(compactApps), forKey: "compactApps") }
    }

    private var cancellables: Set<AnyCancellable> = []
    private var measureTimer: Timer?

    init() {
        media.objectWillChange.merge(with: countdown.objectWillChange, space.objectWillChange)
            .sink { [weak self] in self?.objectWillChange.send() }
            .store(in: &cancellables)
        media.$isPlaying.removeDuplicates().map { _ in }
            .merge(with: countdown.objectWillChange)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] in self?.activityChanged() }
            .store(in: &cancellables)
        NSWorkspace.shared.notificationCenter
            .publisher(for: NSWorkspace.didActivateApplicationNotification)
            .sink { [weak self] in
                self?.frontApp = $0.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
                self?.measureSoon()
            }
            .store(in: &cancellables)

        media.start()

        if !UserDefaults.standard.bool(forKey: "didFirstLaunch") {
            UserDefaults.standard.set(true, forKey: "didFirstLaunch")
            setLaunchesAtLogin(true)
            space.requestAccess()
        }
    }

    var activity: Activity {
        if countdown.isFinished { return .finished }
        if countdown.endDate != nil { return .countdown }
        return media.isPlaying ? .music : .none
    }

    /// Both sides if they fit, otherwise the right side alone, otherwise none.
    var wings: (left: CGFloat, right: CGFloat) {
        if hasActiveMenus, isFrontAppCompact { return (0, 0) }
        let (left, right): (CGFloat, CGFloat) = switch activity {
        case .none: (0, 0)
        case .music: (30, 30)
        case .countdown, .finished: (30, 48)
        }
        let room = (hasActiveMenus ? space.room : nil) ?? MenuBarSpace.Room(left: .infinity, right: .infinity)
        if room.left >= left + Self.gap, room.right >= right + Self.gap { return (left, right) }
        if room.right >= left + right + Self.gap { return (0, left + right) }
        return (0, 0)
    }

    var size: CGSize {
        isOpen ? Self.openSize
            : CGSize(width: notchSize.width + wings.left + wings.right, height: notchSize.height)
    }

    var isFrontAppCompact: Bool {
        frontApp?.bundleIdentifier.map(compactApps.contains) ?? false
    }

    func setFrontAppCompact(_ compact: Bool) {
        guard let id = frontApp?.bundleIdentifier else { return }
        if compact { compactApps.insert(id) } else { compactApps.remove(id) }
    }

    /// Apps draw their menus shortly after coming to the front.
    func measureSoon() {
        guard activity != .none else { return }
        for delay in [0.15, 0.8] {
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in self?.space.measure() }
        }
    }

    private func activityChanged() {
        guard activity != .none else {
            measureTimer?.invalidate()
            measureTimer = nil
            return
        }
        guard measureTimer == nil else { return }
        measureSoon()
        // Icons added to the menu bar later send no notification.
        let timer = Timer.scheduledTimer(withTimeInterval: 15, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.space.measure() }
        }
        timer.tolerance = 5
        measureTimer = timer
    }

    func setLaunchesAtLogin(_ enabled: Bool) {
        do {
            if enabled { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
        } catch {
            NSLog("Could not change the login item: \(error)")
        }
        launchesAtLogin = SMAppService.mainApp.status == .enabled
    }
}
