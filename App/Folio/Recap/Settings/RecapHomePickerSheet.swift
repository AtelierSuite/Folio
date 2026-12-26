import Planner
import SwiftUI

struct RecapHomePickerSheet: View {
    @Environment(RecapCenter.self) private var recap
    @Environment(\.dismiss) private var dismiss
    @State private var isLocating = false
    @State private var hasLocatingFailed = false

    private var currentSelection: EventLocation? {
        recap.place.map { place in
            EventLocation(
                title: place.name,
                coordinate: place.coordinate
            )
        }
    }

    var body: some View {
        LocationPickerSheet(
            title: String(localized: "Settings.Home", table: "Recap"),
            selection: currentSelection,
            allowsText: false,
            requiresCoordinate: true
        ) { location in
            Task { await choose(location) }
        } header: {
            Section {
                Button {
                    Task { await useCurrentLocation() }
                } label: {
                    HStack(spacing: 12) {
                        GradientCircleIcon(systemImage: "location.fill", color: .blue)
                            .accessibilityHidden(true)
                        Text(String(localized: "Settings.Home.Current", table: "Recap"))
                            .foregroundStyle(.primary)
                        Spacer()
                        if isLocating {
                            ProgressView()
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(isLocating)
                .accessibilityIdentifier("RecapHomeCurrentLocation")
            }
        }
        .alert(String(localized: "Settings.Home.LocatingFailed", table: "Recap"), isPresented: $hasLocatingFailed) {
            Button(role: .cancel) {}
        } message: {
            Text(String(localized: "Settings.Home.LocatingFailedMessage", table: "Recap"))
        }
    }

    private func choose(_ location: EventLocation?) async {
        guard let location else {
            await recap.setPlace(nil)
            return
        }
        guard let coordinate = location.coordinate else { return }
        await recap.setPlace(RecapPlace(
            name: location.title,
            coordinate: coordinate
        ))
    }

    private func useCurrentLocation() async {
        isLocating = true
        defer { isLocating = false }
        let coordinate = await CurrentLocationProvider.shared.currentCoordinate() ?? recap.lastKnownCoordinate
        guard let coordinate else {
            hasLocatingFailed = true
            return
        }
        await recap.setPlace(RecapPlace(
            name: String(localized: "Settings.Home.Here", table: "Recap"),
            coordinate: coordinate
        ))
        dismiss()
    }
}
