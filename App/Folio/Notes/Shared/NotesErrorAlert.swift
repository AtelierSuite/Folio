import SwiftUI

extension View {
    func notesErrorAlert(message: Binding<String?>) -> some View {
        alert(
            String(localized: "Error.Title", table: "Notes"),
            isPresented: isPresented(message)
        ) {
            Button(String(localized: "Action.OK", table: "Notes")) {}
        } message: {
            Text(message.wrappedValue ?? "")
        }
    }
}
