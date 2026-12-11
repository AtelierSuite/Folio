import Planner
import SwiftUI

struct RecapTodayButton: View {
    @Environment(AppRouter.self) private var router

    var body: some View {
        Button(String(localized: "Toolbar.Recap", table: "Recap"), systemImage: "sun.horizon") {
            router.open(.recap(.now))
        }
        .accessibilityIdentifier("RecapTodayButton")
    }
}
