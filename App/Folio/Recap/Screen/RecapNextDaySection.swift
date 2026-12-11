import Planner
import SwiftUI

struct RecapNextDaySection: View {
    static let eventLimit = 3
    let recap: RecapDay

    var body: some View {
        Section {
            if recap.nextDayEvents.isEmpty && recap.nextDayReminders.isEmpty {
                Text(String(localized: "NextDay.Empty", table: "Recap"))
                    .foregroundStyle(.secondary)
            }
            ForEach(recap.nextDayEvents.prefix(Self.eventLimit)) { event in
                AgendaEventRow(event: event)
            }
            if recap.nextDayEvents.count > Self.eventLimit {
                Text(String(localized: "NextDay.More \(recap.nextDayEvents.count - Self.eventLimit)", table: "Recap"))
                    .foregroundStyle(.secondary)
            }
            if !recap.nextDayReminders.isEmpty {
                Label(
                    String(localized: "NextDay.Reminders \(recap.nextDayReminders.count)", table: "Recap"),
                    systemImage: "checklist"
                )
                .foregroundStyle(.secondary)
            }
        } header: {
            Text(String(localized: "Section.NextDay", table: "Recap"))
        }
    }
}
