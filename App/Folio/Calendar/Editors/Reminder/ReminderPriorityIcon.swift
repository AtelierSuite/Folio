import Planner
import SwiftUI

extension ReminderPriority {
    var tint: Color {
        switch self {
        case .none: .clear
        case .low: .yellow
        case .medium: .orange
        case .high: .red
        }
    }
}

struct ReminderPriorityIcon: View {
    let priority: ReminderPriority
    var foreground: Color?

    var body: some View {
        if let symbol = priority.symbol {
            Image(systemName: symbol)
                .fontWeight(.bold)
                .foregroundStyle(foreground ?? priority.tint)
                .fixedSize()
                .accessibilityLabel(String(localized: "Field.Priority", table: "ReminderEditor"))
                .accessibilityValue(priority.title)
        }
    }
}
