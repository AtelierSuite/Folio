import Planner
import SwiftUI

struct RecapHomePicker: View {
    @Environment(RecapCenter.self) private var recap
    @State private var isLocating = false

    var body: some View {
        LabeledContent(String(localized: "Settings.Home", table: "Recap")) {
            Menu {
                Button(String(localized: "Settings.Home.Current", table: "Recap"), systemImage: "location") {
                    Task { await useCurrentLocation() }
                }
                let saved = savedPlaces
                if !saved.isEmpty {
                    Section {
                        ForEach(saved, id: \.self) { place in
                            Button(place.name, systemImage: "mappin") {
                                Task { await recap.setPlace(place) }
                            }
                        }
                    }
                }
                if recap.place != nil {
                    Button(String(localized: "Settings.Home.Clear", table: "Recap"), role: .destructive) {
                        Task { await recap.setPlace(nil) }
                    }
                }
            } label: {
                if isLocating {
                    ProgressView()
                } else {
                    Text(recap.place?.name ?? String(localized: "Settings.Home.None", table: "Recap"))
                }
            }
            .fixedSize()
            .accessibilityIdentifier("RecapHome")
        }
    }

    private var savedPlaces: [RecapPlace] {
        EventLocationSettings().savedLocations.compactMap { saved in
            saved.location.coordinate.map {
                RecapPlace(
                    name: saved.name, coordinate: PlannerCoordinate(latitude: $0.latitude, longitude: $0.longitude)
                )
            }
        }
    }

    private func useCurrentLocation() async {
        isLocating = true
        defer { isLocating = false }
        let coordinate = await CurrentLocationProvider.shared.currentCoordinate() ?? recap.lastKnownCoordinate
        guard let coordinate else { return }
        await recap.setPlace(RecapPlace(
            name: String(localized: "Settings.Home.Here", table: "Recap"), coordinate: coordinate
        ))
    }
}
