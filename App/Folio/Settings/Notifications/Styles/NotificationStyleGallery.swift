import Planner
import SwiftUI

struct NotificationStyleGallery: View {
    @Environment(NotificationScheduler.self) private var scheduler
    @Environment(PermissionCenter.self) private var permissionCenter
    let kind: CalendarItemKind
    let selection: NotificationAlertStyle
    let onSelect: (NotificationAlertStyle) async -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            ForEach(scheduler.styleOptions(for: kind)) { style in
                NotificationStyleOption(style: style, isSelected: style == selection.option) {
                    select(style)
                }
                .frame(maxWidth: .infinity)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(.vertical, 8)
    }

    private func select(_ style: NotificationAlertStyle) {
        guard style != selection.option else { return }
        Task {
            if style == .alarm {
                await permissionCenter.request(.alarms)
            }
            await onSelect(style.picked(on: scheduler.capabilities))
        }
    }
}
