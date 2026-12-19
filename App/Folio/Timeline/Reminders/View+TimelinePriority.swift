import Planner
import SwiftUI

extension View {
    @ViewBuilder
    func timelinePriority(_ priority: ReminderPriority, titleFont: Font = .caption) -> some View {
        if priority == .none {
            self
        } else {
            modifier(TimelinePrioritySymbol(priority: priority, titleFont: titleFont))
        }
    }

    @ViewBuilder
    func timelinePriorityTint(_ priority: ReminderPriority, overBar: Bool = false) -> some View {
        if priority == .none {
            self
        } else {
            let gradient = LinearGradient(
                colors: [.clear, .clear, priority.tint.opacity(overBar ? 0.55 : 0.18)],
                startPoint: .leading, endPoint: .trailing
            )
            if overBar {
                overlay { gradient.allowsHitTesting(false) }
            } else {
                background { gradient }
            }
        }
    }
}

extension TimelineEntry {
    var reminderAccessibilityTitle: String {
        [title, priorityDescription].compactMap { $0 }.joined(separator: ", ")
    }

    var priorityDescription: String? {
        guard reminderPriority != .none else { return nil }
        let field = String(localized: "Field.Priority", table: "ReminderEditor")
        return [field, reminderPriority.title].joined(separator: ", ")
    }
}

private struct TimelinePrioritySymbol: ViewModifier {
    let priority: ReminderPriority
    let titleFont: Font
    @State private var fits = false

    func body(content: Content) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 2) {
            content.frame(maxWidth: .infinity, alignment: .leading)
            if fits {
                ReminderPriorityIcon(priority: priority, foreground: .primary)
                    .font(titleFont)
                    .imageScale(.small)
                    .padding(.trailing, 3)
            }
        }
        .onGeometryChange(for: Bool.self) { geometry in
            geometry.size.width >= 64 && geometry.size.height >= 12
        } action: { fits = $0 }
    }
}
