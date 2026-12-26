import MapKit
import Planner
import SwiftUI

struct EventDetailLocationSection: View {
    let location: EventLocation

    @Environment(\.openURL) private var openURL

    var body: some View {
        Section {
            Label {
                VStack(alignment: .leading, spacing: 2) {
                    Text(location.title)
                    if let address = location.address {
                        Text(address)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .textSelection(.enabled)
            } icon: {
                Image(systemName: "mappin.and.ellipse")
            }
            if let coordinate = location.coordinate {
                EventDetailMapSnapshotView(coordinate: coordinate)
                    .frame(height: 180)
                    #if os(macOS)
                    .clipShape(.rect(cornerRadius: 8))
                    #endif
                    .allowsHitTesting(false)
                    .overlay {
                        Button {
                            open(DirectionsSettings().placeURL(for:))
                        } label: {
                            Color.clear
                                .contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(String(localized: "Event.Location.OpenInMaps", table: "Calendar"))
                    }
                    #if os(iOS)
                    .listRowInsets(EdgeInsets())
                    #endif
            }
            if destination != nil {
                Button {
                    open { DirectionsSettings().url(for: DirectionsRequest(destination: $0)) }
                } label: {
                    Label(
                        String(localized: "Event.Location.Directions", table: "Calendar"),
                        systemImage: "arrow.triangle.turn.up.right.diamond"
                    )
                }
                .accessibilityIdentifier("EventLocationDirectionsButton")
            }
        }
    }

    private var destination: DirectionsDestination? {
        DirectionsDestination(
            name: location.title,
            coordinate: location.coordinate.map { PlannerCoordinate(latitude: $0.latitude, longitude: $0.longitude) }
        )
    }

    private func open(_ link: (DirectionsDestination) -> URL?) {
        guard let url = destination.flatMap(link) else { return }
        openURL(url)
    }
}

private struct EventDetailMapSnapshotView: View {
    let coordinate: PlannerCoordinate
    @Environment(\.colorScheme) private var colorScheme
    @State private var snapshot: Image?
    @State private var size: CGSize = .zero

    private struct SnapshotRequest: Hashable {
        let coordinate: PlannerCoordinate
        let colorScheme: ColorScheme
        let width: Int
        let height: Int
    }

    var body: some View {
        ZStack {
            if let snapshot {
                snapshot
                    .resizable()
                    .scaledToFill()
            } else {
                Rectangle()
                    .fill(.quaternary)
            }
            Circle()
                .fill(.red)
                .stroke(.white, lineWidth: 2.5)
                .frame(width: 16, height: 16)
                .shadow(radius: 2)
        }
        .clipped()
        .onGeometryChange(for: CGSize.self) { $0.size } action: { size = $0 }
        .task(id: SnapshotRequest(
            coordinate: coordinate,
            colorScheme: colorScheme,
            width: Int(size.width.rounded()),
            height: Int(size.height.rounded())
        )) {
            guard size.width > 0, size.height > 0 else { return }
            snapshot = await MapSnapshotImage.make(
                at: coordinate,
                size: size,
                colorScheme: colorScheme,
                spanMeters: 800
            )
        }
    }
}
