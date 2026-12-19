import Planner
import SwiftUI

struct RecapNotificationView: View {
    let title: String
    let summary: RecapSummary

    var body: some View {
        let recap = summary.recap
        VStack(alignment: .leading, spacing: 12) {
            Text(title).font(.headline)
            if !recap.completedReminders.isEmpty {
                row("checkmark.circle.fill", .green, RecapNotificationText.completed(recap.completedReminders.count),
                    recap.completedReminders.reversed().prefix(2).map(\.title).formatted())
            }
            if !recap.openReminders.isEmpty {
                row("circle.dashed", .orange, RecapNotificationText.open(recap.openReminders.count),
                    recap.openReminders.prefix(2).map(\.title).formatted())
            }
            if !recap.events.isEmpty {
                row("calendar", .blue, RecapNotificationText.events(recap.events.count),
                    summary.highlights.map(\.title).formatted())
            }
            if let event = summary.firstAppointment {
                Divider()
                let time = event.startDate.formatted(date: .omitted, time: .shortened)
                row("sunrise.fill", .orange, RecapNotificationText.firstEvent, "\(time)  \(event.title)")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .fixedSize(horizontal: false, vertical: true)
        .padding(16)
    }

    private func row(_ icon: String, _ color: Color, _ label: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Image(systemName: icon).foregroundStyle(color).frame(width: 22)
            VStack(alignment: .leading, spacing: 3) {
                Text(label).fontWeight(.semibold)
                Text(value).foregroundStyle(.secondary).lineLimit(2)
            }
        }
        .font(.subheadline)
    }
}
