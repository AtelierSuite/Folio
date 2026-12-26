import Planner
import SwiftUI

struct NotificationStylePicker: View {
    @Environment(NotificationScheduler.self) private var scheduler
    @Environment(PermissionCenter.self) private var permissionCenter
    let kind: CalendarItemKind
    let selection: NotificationAlertStyle?
    let inheritedStyle: NotificationAlertStyle
    let onSelect: (NotificationAlertStyle?) async -> Void

    var body: some View {
        Picker(selection: Binding(get: { selection?.option }, set: select)) {
            Text(inheritedTitle(inheritedStyle))
                .tag(NotificationAlertStyle?.none)
            ForEach(scheduler.styleOptions(for: kind)) { style in
                Label(style.title, systemImage: style.systemImage)
                    .tag(Optional(style))
            }
        } label: {
            Text(String(localized: "Row.Title", table: "NotificationStyles"))
        } currentValueLabel: {
            Text(currentTitle)
        }
    }

    private var currentTitle: String {
        selection?.title ?? inheritedTitle(inheritedStyle)
    }

    private func inheritedTitle(_ style: NotificationAlertStyle) -> String {
        String(localized: "Style.Inherited \(style.title)", table: "NotificationStyles")
    }

    private func select(_ style: NotificationAlertStyle?) {
        guard style != selection?.option else { return }
        Task {
            if style == .alarm {
                await permissionCenter.request(.alarms)
            }
            await onSelect(style?.picked(on: scheduler.capabilities))
        }
    }
}
