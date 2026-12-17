import EventKit
import SwiftUI

struct AgendaView: View {
    @ObservedObject var agenda: Agenda

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 0) {
                ForEach(0..<7, id: \.self) { offset in
                    if let day = Calendar.current.date(byAdding: .day, value: offset, to: today) {
                        DayButton(day: day, isSelected: day == agenda.day) { agenda.day = day }
                    }
                }
            }
            content.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
    }

    private var today: Date { Calendar.current.startOfDay(for: .now) }

    @ViewBuilder private var content: some View {
        if agenda.status == .notDetermined {
            Button("Show calendar", action: agenda.requestAccess).controlSize(.small)
        } else if agenda.status != .fullAccess {
            Text("Calendar access is off").font(.system(size: 12)).foregroundStyle(.secondary)
        } else if agenda.events.isEmpty {
            Text("No events").font(.system(size: 12)).foregroundStyle(.secondary)
        } else {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 6) {
                    ForEach(agenda.events, id: \.self) { EventRow(event: $0) }
                }
            }
            .scrollIndicators(.never)
        }
    }
}

private struct DayButton: View {
    let day: Date
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 2) {
                Text(day.formatted(.dateTime.weekday(.short)))
                    .font(.system(size: 9, weight: .medium)).foregroundStyle(.secondary)
                Text(day.formatted(.dateTime.day()))
                    .font(.system(size: 13, weight: .semibold))
                    .frame(width: 24, height: 24)
                    .background(isSelected ? Color.accentColor : .clear, in: Circle())
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(.white)
    }
}

private struct EventRow: View {
    let event: EKEvent

    var body: some View {
        HStack(spacing: 7) {
            Capsule().fill(Color(cgColor: event.calendar.cgColor)).frame(width: 3, height: 26)
            VStack(alignment: .leading, spacing: 1) {
                Text(event.title ?? String(localized: "Untitled")).font(.system(size: 12, weight: .medium)).foregroundStyle(.white)
                Text(event.isAllDay ? String(localized: "All day") : event.startDate.formatted(date: .omitted, time: .shortened))
                    .font(.system(size: 10)).foregroundStyle(.secondary)
            }
            .lineLimit(1)
        }
    }
}
