import Foundation

extension WidgetSnapshotRequest {
    public static func days(
        startingOn date: Date,
        count: Int,
        calendar: Calendar
    ) -> WidgetSnapshotRequest {
        WidgetSnapshotRequest(eventInterval: days(from: date, count: count, calendar: calendar))
    }
}
