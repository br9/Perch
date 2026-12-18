import Testing
@testable import Perch

@MainActor
struct WingWidthTests {
    private let music = NotchModel.contentWidth(for: .music)

    @Test func nothingToShowKeepsTheNotchSize() {
        #expect(NotchModel.wingWidth(for: .none, room: nil, isCompact: false) == 0)
    }

    @Test func unknownRoomShowsTheContent() {
        #expect(NotchModel.wingWidth(for: .music, room: nil, isCompact: false) == music)
    }

    @Test func compactAppsKeepTheNotchSize() {
        #expect(NotchModel.wingWidth(for: .music, room: nil, isCompact: true) == 0)
    }

    @Test func contentThatFitsIsShown() {
        let room = music + NotchModel.gap
        #expect(NotchModel.wingWidth(for: .music, room: room, isCompact: false) == music)
    }

    @Test func contentThatDoesNotFitIsHidden() {
        let room = music + NotchModel.gap - 1
        #expect(NotchModel.wingWidth(for: .music, room: room, isCompact: false) == 0)
    }

    @Test func countdownNeedsMoreRoomThanMusic() {
        let room = music + NotchModel.gap
        #expect(NotchModel.wingWidth(for: .countdown, room: room, isCompact: false) == 0)
        #expect(NotchModel.wingWidth(for: .finished, room: nil, isCompact: false)
            == NotchModel.contentWidth(for: .finished))
    }
}
