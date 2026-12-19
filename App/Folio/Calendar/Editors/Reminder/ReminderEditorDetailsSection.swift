import Planner
import SwiftUI

struct ReminderEditorDetailsSection: View {
    @Binding var draft: ReminderDraft
    @Binding var urlText: String
    let isNew: Bool

    var body: some View {
        Section {
            if isNew {
                TextField(String(localized: "Field.Title", table: "ReminderEditor"), text: $draft.title)
                    .focusedOnAppear(true)
            }
            TextField(String(localized: "Field.Notes", table: "ReminderEditor"), text: $draft.notes, axis: .vertical)
                .lineLimit(2...8)
            TextField(String(localized: "Field.URL", table: "ReminderEditor"), text: $urlText)
                .autocorrectionDisabled()
                #if os(iOS)
                .keyboardType(.URL)
                .textInputAutocapitalization(.never)
                #endif
        }
    }
}
