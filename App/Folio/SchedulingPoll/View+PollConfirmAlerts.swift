import Planner
import SwiftUI

extension View {
    func pollConfirmAlerts(
        holdToConfirm: Binding<PollHold?>,
        errorMessage: Binding<String?>,
        onConfirm: @escaping (PollHold) -> Void
    ) -> some View {
        alert(
            String(localized: "Alert.Confirm.Title", table: "SchedulingPoll"),
            isPresented: isPresented(holdToConfirm),
            presenting: holdToConfirm.wrappedValue
        ) { hold in
            Button(role: .cancel) {}
            Button(String(localized: "Action.Confirm", table: "SchedulingPoll")) {
                onConfirm(hold)
            }
        } message: { hold in
            let formatted = hold.startDate.formatted(date: .complete, time: .shortened)
            Text(String(
                localized: "Alert.Confirm.Message",
                defaultValue: "\(formatted)\nThe other tentative holds will be removed from your calendar.",
                table: "SchedulingPoll"
            ))
        }
        .alert(
            String(localized: "Alert.ConfirmFailed", table: "SchedulingPoll"),
            isPresented: isPresented(errorMessage)
        ) {
            Button(role: .cancel) {}
        } message: {
            Text(errorMessage.wrappedValue ?? "")
        }
    }
}
