import Planner
import SwiftUI

extension View {
    /// Shows the Recap sheet for `.recap` destinations. Needs the scene's `AppRouter` in the environment.
    func presentsRecap() -> some View {
        modifier(RecapPresenter())
    }
}

private struct RecapPresenter: ViewModifier {
    @State private var request: RecapRequest?

    func body(content: Content) -> some View {
        content
            .handlesAppDestinations { destination in
                guard case .recap(let date) = destination else {
                    if destination.tab != nil {
                        request = nil
                    }
                    return false
                }
                request = RecapRequest(date: date)
                return true
            }
            .sheet(item: $request) { request in
                RecapView(date: request.date)
            }
    }
}

private struct RecapRequest: Identifiable {
    let id = UUID()
    let date: Date
}
