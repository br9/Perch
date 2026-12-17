import EventKit

@MainActor
final class Agenda: ObservableObject {
    @Published var day = Calendar.current.startOfDay(for: .now) { didSet { reload() } }
    @Published private(set) var events: [EKEvent] = []
    @Published private(set) var status = EKEventStore.authorizationStatus(for: .event)

    private let store = EKEventStore()

    init() {
        NotificationCenter.default.addObserver(
            self, selector: #selector(reload), name: .EKEventStoreChanged, object: store)
    }

    func requestAccess() {
        Task {
            do { _ = try await store.requestFullAccessToEvents() } catch { NSLog("Calendar access request failed: \(error)") }
            reload()
        }
    }

    @objc func reload() {
        status = EKEventStore.authorizationStatus(for: .event)
        guard status == .fullAccess,
              let end = Calendar.current.date(byAdding: .day, value: 1, to: day) else { return }
        events = store.events(matching: store.predicateForEvents(withStart: day, end: end, calendars: nil))
            .sorted { $0.startDate < $1.startDate }
    }
}
