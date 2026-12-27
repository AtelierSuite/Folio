import Planner
import SwiftUI

struct RootView: View {
    @Environment(NoteNavigator.self) private var noteNavigator
    @SceneStorage("RootView.selectedTab") private var selectedTab: AppTab = .calendar
    @State private var router = AppRouter()

    var body: some View {
        TabView(selection: tabSelection) {
            Tab(String(localized: "Tab.Schedule", table: "Root"), systemImage: "calendar", value: AppTab.calendar) {
                #if DEBUG && ATELIER_SCREENSHOTS && (targetEnvironment(simulator) || os(macOS))
                ScreenshotWeek()
                #else
                CalendarView()
                #endif
            }
            Tab(String(localized: "Tab.Lists", table: "Root"), systemImage: "checklist", value: AppTab.lists) {
                #if DEBUG && ATELIER_SCREENSHOTS && (targetEnvironment(simulator) || os(macOS))
                ScreenshotLists()
                #else
                ListsView()
                #endif
            }
            Tab(String(localized: "Tab.Notes", table: "Root"), image: "steno", value: AppTab.notes) {
                #if DEBUG && ATELIER_SCREENSHOTS && (targetEnvironment(simulator) || os(macOS))
                ScreenshotNotes()
                #else
                NotesView()
                #endif
            }
            #if os(iOS)
            Tab(String(localized: "Tab.Settings", table: "Root"), systemImage: "gearshape", value: AppTab.settings) {
                NavigationStack {
                    SettingsView()
                }
            }
            #endif
            Tab(
                String(localized: "Tab.Search", table: "Root"),
                systemImage: "magnifyingglass",
                value: AppTab.search,
                role: searchTabRole
            ) {
                SearchView()
            }
        }
        .tabViewStyle(.sidebarAdaptable)
        #if !(DEBUG && ATELIER_SCREENSHOTS && (targetEnvironment(simulator) || os(macOS)))
        .undoToastHost()
        .connectsUndo()
        .onboarding()
        .promptsFlexTime()
        .handlesNotificationRoutes()
        .presentsRecap()
        .environment(router)
        .opensCalendarDeepLinks(with: router)
        .opensPollDeepLinks()
        .onChange(of: router.pendingDestination) { _, destination in
            if let tab = destination?.tab {
                selectedTab = tab
            }
        }
        .onChange(of: noteNavigator.requestedNoteURL, initial: true) { _, url in
            if let url {
                noteNavigator.requestedNoteURL = nil
                router.open(.note(url))
            }
        }
        #endif
    }

    private var tabSelection: Binding<AppTab> {
        #if DEBUG && ATELIER_SCREENSHOTS && (targetEnvironment(simulator) || os(macOS))
        .constant(ScreenshotStage.requested?.tab ?? .calendar)
        #else
        Binding {
            selectedTab
        } set: { tab in
            if tab == .calendar && selectedTab == .calendar {
                router.requestToday()
            }
            if tab == .search && selectedTab == .search {
                router.requestSearchFocus()
            }
            selectedTab = tab
        }
        #endif
    }

    private var searchTabRole: TabRole {
        #if os(iOS)
        if #available(iOS 27.0, *) {
            return .prominent
        }
        #endif
        return .search
    }
}
