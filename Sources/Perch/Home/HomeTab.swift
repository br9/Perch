import SwiftUI

struct HomeTab: View {
    let media: Media
    let agenda: Agenda

    var body: some View {
        HStack(spacing: 22) {
            MusicPlayer(media: media)
            AgendaView(agenda: agenda).frame(width: 196)
        }
    }
}
