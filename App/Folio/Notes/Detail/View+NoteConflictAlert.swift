import Planner
import SwiftUI

extension View {
    func noteConflictAlert(for session: NoteEditingSession) -> some View {
        @Bindable var session = session
        return alert(
            String(localized: "Conflict.Title", table: "Notes"),
            isPresented: isPresented($session.conflictedCopyURL)
        ) {
            Button(String(localized: "Action.OK", table: "Notes")) {}
        } message: {
            Text(String(localized: "Conflict.Message", table: "Notes"))
        }
    }
}
