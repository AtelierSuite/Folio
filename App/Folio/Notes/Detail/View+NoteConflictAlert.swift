import Planner
import SwiftUI

extension View {
    func noteConflictAlert(for session: NoteEditingSession) -> some View {
        alert(
            String(localized: "Conflict.Title", table: "Notes"),
            isPresented: Binding(
                get: { session.conflictedCopyURL != nil },
                set: { isPresented in
                    if !isPresented {
                        session.conflictedCopyURL = nil
                    }
                }
            )
        ) {
            Button(String(localized: "Action.OK", table: "Notes")) {}
        } message: {
            Text(String(localized: "Conflict.Message", table: "Notes"))
        }
    }
}
