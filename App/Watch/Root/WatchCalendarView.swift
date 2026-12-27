import Combine
import Planner
import SwiftUI

struct WatchCalendarView: View {
    @AppStorage("WatchViewMode") private var mode = WatchViewMode.timeline
    @State private var firstDay = Calendar.current.startOfDay(for: WatchCalendarModel.displayTime(.now))
    @State private var isPickingMode = false
    @State private var today = Calendar.current.startOfDay(for: .now)
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        NavigationStack {
            content
                .navigationTitle(title)
                .navigationDestination(for: CalendarEvent.self) { event in
                    WatchEventDetailView(event: event)
                }
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        Button {
                            isPickingMode = true
                        } label: {
                            Label(mode.title, systemImage: mode.systemImage)
                        }
                    }
                    if mode != .timeline {
                        WatchDayPagerToolbar(firstDay: $firstDay, step: mode.dayCount)
                    }
                }
                .sheet(isPresented: $isPickingMode) {
                    WatchViewModePicker(mode: $mode)
                }
        }
        .onOpenURL(perform: open)
        .onChange(of: scenePhase) {
            if scenePhase == .active {
                followToday()
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged).receive(on: RunLoop.main)) { _ in
            followToday()
        }
    }

    @ViewBuilder
    private var content: some View {
        switch mode {
        case .timeline:
            WatchTimelineView()
        case .day, .twoDays:
            WatchDayGridScreen(firstDay: firstDay, dayCount: mode.dayCount)
        }
    }

    private var title: String {
        switch mode {
        case .timeline: mode.title
        case .day: firstDay.formatted(.dateTime.weekday(.abbreviated).day())
        case .twoDays: firstDay.formatted(.dateTime.month(.abbreviated).day())
        }
    }

    private func followToday() {
        let newToday = Calendar.current.startOfDay(for: .now)
        if firstDay == today {
            firstDay = newToday
        }
        today = newToday
    }

    private func open(_ url: URL) {
        guard case .calendarDay(let date, _) = CalendarDeepLink.destination(from: url) else { return }
        firstDay = Calendar.current.startOfDay(for: date)
        if mode == .timeline {
            mode = .day
        }
    }
}
