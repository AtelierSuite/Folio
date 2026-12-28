#if DEBUG && ATELIER_SCREENSHOTS && (targetEnvironment(simulator) || os(macOS))
import Planner
import SwiftUI

@main
struct ScreenshotApp: App {
    private let calendarStore: CalendarStore
    private let notes: NotesLibrary
    private let time = SystemTimeObserver()
    private let navigator = NoteNavigator()
    private let undo: UndoCoordinator

    init() {
        #if DEBUG && ATELIER_SCREENSHOTS && os(macOS)
        ScreenshotWindow.listen()
        #endif
        precondition(Bundle.main.object(forInfoDictionaryKey: "AtelierScreenshotBuild") as? Bool == true)
        precondition(ScreenshotStage.requested != nil)
        let settings = NotesStorageSettings()
        settings.mode = .onMyDevice
        calendarStore = CalendarStore(source: SchedulingTestSource(screenshot: ()))
        notes = NotesLibrary(settings: settings)
        undo = UndoCoordinator(store: calendarStore, library: notes)
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(calendarStore)
                .environment(notes)
                .environment(time)
                .environment(navigator)
                .environment(undo)
                .environment(\.platformCapabilities, .current)
                .allowsHitTesting(false)
                #if os(macOS)
                .padding(.top, 38)
                #endif
        }
        #if os(macOS)
        .defaultSize(width: 1100, height: 760)
        #endif
    }
}

extension ScreenshotSamples.SampleCalendar {
    var color: PlannerColor {
        PlannerColor(
            red: Double((colorHex >> 16) & 255) / 255,
            green: Double((colorHex >> 8) & 255) / 255,
            blue: Double(colorHex & 255) / 255
        )
    }
}
#endif
