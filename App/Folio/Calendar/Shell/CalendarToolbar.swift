import SwiftUI
import Planner

struct CalendarToolbar: ToolbarContent {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Binding var showsIntelligence: Bool
    @AppStorage("Intelligence.Add") private var usesIntelligence = false
    @Binding var mode: CalendarViewMode
    @Binding var composer: CalendarComposer?
    @Binding var isShowingInbox: Bool
    let navigation: CalendarNavigation
    var pendingInvitationCount = 0
    var isRecapDue = false
    @Environment(\.platformCapabilities) private var capabilities
    #if os(iOS)
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    private var isCompact: Bool {
        horizontalSizeClass == .compact
    }
    #else
    private let isCompact = false
    #endif

    var body: some ToolbarContent {
        if showsIntelligence {
            ToolbarItem(placement: .primaryAction) {
                Button(role: .close) { setIntelligenceVisible(false) }
                    .accessibilityIdentifier("Intelligence.Close")
            }
        } else {
            if isCompact {
                compactActions
            } else {
                regularActions
            }
            navigationActions
        }
    }

    private func setIntelligenceVisible(_ visible: Bool) {
        withAnimation(reduceMotion ? nil : .smooth(duration: 0.3)) {
            showsIntelligence = visible
        }
    }

    private var navigationActions: some ToolbarContent {
        ToolbarItemGroup(placement: .navigation) {
            if capabilities.supports(.calendarPagingButtons) {
                Button(String(localized: "Toolbar.Previous", table: "Calendar"), systemImage: "chevron.left") {
                    navigation.page(mode, forward: false)
                }
            }
            if capabilities.supports(.calendarTodayButton) {
                Button(String(localized: "Toolbar.Today", table: "Calendar")) {
                    navigation.goToToday()
                }
                .disabled(navigation.isShowingToday)
            }
            if capabilities.supports(.calendarPagingButtons) {
                Button(String(localized: "Toolbar.Next", table: "Calendar"), systemImage: "chevron.right") {
                    navigation.page(mode, forward: true)
                }
            }
        }
    }

    @ViewBuilder
    private var addButton: some View {
        if usesIntelligence && capabilities.canUseIntelligence {
            Button(String(localized: "Toolbar.Add", table: "Calendar"), systemImage: "plus") {
                isShowingInbox = false
                setIntelligenceVisible(true)
            }
            .accessibilityIdentifier("Intelligence.Add")
            .contextMenu { CalendarAddMenu(composer: $composer) }
        } else {
            CalendarAddMenu(composer: $composer)
        }
    }

    @ToolbarContentBuilder
    private var compactActions: some ToolbarContent {
        if isRecapDue {
            ToolbarItem(placement: .primaryAction) {
                RecapTodayButton()
            }
            ToolbarSpacer(.fixed, placement: .primaryAction)
        }
        ToolbarItem(placement: .primaryAction) {
            CalendarMoreMenu(
                mode: $mode, isShowingInbox: $isShowingInbox, pendingInvitationCount: pendingInvitationCount
            )
        }
        ToolbarSpacer(.fixed, placement: .primaryAction)
        ToolbarItem(placement: .primaryAction) {
            addButton
                .buttonStyle(.borderedProminent)
        }
    }

    @ToolbarContentBuilder
    private var regularActions: some ToolbarContent {
        ToolbarItemGroup(placement: .primaryAction) {
            if isRecapDue {
                RecapTodayButton()
            }
            FlexTimeButton()
            ReminderInboxButton(isShowingInbox: $isShowingInbox)
            addButton
            if !capabilities.supports(.calendarViewMenuCommands) {
                CalendarViewModePicker(mode: $mode)
                    .pickerStyle(.menu)
            }
        }
        InvitationsToolbarItem(pendingCount: pendingInvitationCount)
    }
}
