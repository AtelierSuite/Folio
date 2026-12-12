import Observation
import Planner
import SwiftUI

@MainActor
@Observable
final class TimelineZoomController {
    @ObservationIgnored private let zoom = TimelineZoom()
    @ObservationIgnored private let storageKey: String?
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private var loadedInitialLevel: TimelineZoomLevel?
    private var storedLevel: TimelineZoomLevel?
    private(set) var fittingHourHeight: CGFloat?
    var isPinching = false

    init(storageKey: String?, defaults: UserDefaults = .standard) {
        self.storageKey = storageKey
        self.defaults = defaults
    }

    var level: TimelineZoomLevel {
        if let storedLevel {
            return storedLevel
        }
        if let loadedInitialLevel {
            return loadedInitialLevel
        }
        let storedValue = storageKey.flatMap { key in
            defaults.object(forKey: key).map { _ in defaults.double(forKey: key) }
        }
        let resolved = storedValue.map(TimelineZoomLevel.init(storedValue:)) ?? .hourHeight(zoom.defaultHourHeight)
        loadedInitialLevel = resolved
        return resolved
    }

    var hourHeight: CGFloat {
        if let fittingHourHeight {
            return zoom.hourHeight(for: level, fitting: fittingHourHeight)
        }
        guard case .hourHeight(let hourHeight) = level else { return zoom.defaultHourHeight }
        return min(hourHeight, zoom.maximumHourHeight)
    }

    var canZoomIn: Bool {
        zoom.canZoomIn(from: hourHeight)
    }

    var canZoomOut: Bool {
        guard let fittingHourHeight else { return level != .fitsWholeDay }
        return zoom.canZoomOut(from: hourHeight, fitting: fittingHourHeight)
    }

    func clamped(_ hourHeight: CGFloat) -> CGFloat {
        zoom.clamped(hourHeight, fitting: fittingHourHeight ?? 1)
    }

    func detailStep(for hourHeight: CGFloat) -> Int {
        zoom.detailStep(for: hourHeight)
    }

    func setHourHeight(_ hourHeight: CGFloat, persist: Bool = true) {
        store(zoom.level(for: clamped(hourHeight), fitting: fittingHourHeight ?? 0), persist: persist)
    }

    func zoomIn() {
        setHourHeight(zoom.zoomedIn(from: hourHeight, fitting: fittingHourHeight ?? 1))
    }

    func zoomOut() {
        setHourHeight(zoom.zoomedOut(from: hourHeight, fitting: fittingHourHeight ?? 1))
    }

    func fitWholeDay() {
        store(.fitsWholeDay)
    }

    func updateViewport(height: CGFloat, verticalInset: CGFloat) {
        guard height > 0 else { return }
        let fitting = zoom.fittingHourHeight(viewportHeight: height, verticalInset: verticalInset)
        if fitting != fittingHourHeight {
            fittingHourHeight = fitting
        }
    }

    private func store(_ newLevel: TimelineZoomLevel, persist: Bool = true) {
        if newLevel != level {
            storedLevel = newLevel
        }
        if persist, let storageKey {
            defaults.set(newLevel.storedValue, forKey: storageKey)
        }
    }
}
