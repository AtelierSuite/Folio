import Foundation
import os

extension RecapCenter {
    /// CLMonitor can hand over an arrival from a while ago when it relaunches Folio; older ones don't count.
    static let arrivalFreshness: TimeInterval = 30 * 60

    public func start() {
        guard arrivalObservation == nil, let homeMonitor else { return }
        let arrivals = homeMonitor.arrivals()
        arrivalObservation = Task { [weak self] in
            for await arrival in arrivals {
                guard let self else { return }
                await performBackgroundWork { await self.handleArrival(at: arrival) }
            }
        }
    }

    public func stop() {
        arrivalObservation?.cancel()
        arrivalObservation = nil
    }

    func handleArrival(at arrival: Date) async {
        let now = clock()
        guard isWatchingHome,
              now.timeIntervalSince(arrival) < Self.arrivalFreshness,
              plan.acceptsArrival(at: now) else { return }
        let dayKey = Self.dayKey(for: now, in: calendar)
        guard !ledger.isSettled(on: dayKey) else { return }
        let recap = await loader.day(now)
        guard !recap.isQuiet else { return }
        recapLog.info("Arrived home, sending the recap")
        ledger.recordNotified(on: dayKey)
        poster.removePending([RecapNotification.timedIdentifier(for: dayKey)])
        await poster.add(request(
            RecapNotification.arrivalIdentifier(for: dayKey),
            for: recap,
            dayKey: dayKey,
            trigger: .delay(RecapPlan.arrivalDelay),
            isArrival: true
        ))
    }

    #if DEBUG
    public func simulateArrival() async {
        await handleArrival(at: clock())
    }
    #endif
}
