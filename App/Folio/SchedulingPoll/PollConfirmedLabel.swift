import SwiftUI

struct PollConfirmedLabel: View {
    let date: Date

    var body: some View {
        Label {
            VStack(alignment: .leading, spacing: 2) {
                Text(String(localized: "Confirmed.Title", table: "SchedulingPoll"))
                    .font(.headline)
                Text(date.formatted(date: .complete, time: .shortened))
                    .foregroundStyle(.secondary)
            }
        } icon: {
            Image(systemName: "checkmark.circle.fill")
                .foregroundStyle(.green)
        }
    }
}
