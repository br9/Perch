import AppKit
import Testing
@testable import Perch

@MainActor
struct MenuBarRoomTests {
    private let notch = NSRect(x: 663.5, y: 950, width: 185, height: 32)

    @Test func noMenusLeaveUnlimitedRoom() {
        #expect(MenuBarSpace.room(edges: [], notch: notch) == .infinity)
    }

    @Test func theNearestMenuOnTheLeftCounts() {
        let edges: [CGFloat] = [10, 44, 500, 560, 580, 640]
        #expect(MenuBarSpace.room(edges: edges, notch: notch) == 23.5)
    }

    @Test func menusRightOfTheNotchAreIgnored() {
        let edges: [CGFloat] = [500, 560, 858, 896]
        #expect(MenuBarSpace.room(edges: edges, notch: notch) == 103.5)
    }

    @Test func anUnpairedEdgeIsIgnored() {
        #expect(MenuBarSpace.room(edges: [500], notch: notch) == .infinity)
    }
}
