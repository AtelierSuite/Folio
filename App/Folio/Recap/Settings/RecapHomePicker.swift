import Planner
import SwiftUI

struct RecapHomePicker: View {
    @Environment(RecapCenter.self) private var recap
    @State private var isChoosingHome = false

    var body: some View {
        LabeledContent(String(localized: "Settings.Home", table: "Recap")) {
            Button(recap.place?.name ?? String(localized: "Settings.Home.None", table: "Recap")) {
                isChoosingHome = true
            }
            .accessibilityIdentifier("RecapHome")
        }
        .sheet(isPresented: $isChoosingHome) {
            RecapHomePickerSheet()
        }
    }
}
