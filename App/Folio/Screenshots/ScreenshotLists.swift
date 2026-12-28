#if DEBUG && ATELIER_SCREENSHOTS && (targetEnvironment(simulator) || os(macOS))
import Planner
import SwiftUI

struct ScreenshotLists: View {
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var showsReminder = ScreenshotStage.requested == .reminders
    private let samples = ScreenshotSamples.current

    var body: some View {
        content
            .sheet(isPresented: $showsReminder) {
                if let list = lists.first(where: { $0.id == "study" }),
                   let item = Self.reminders(in: list).first(where: { $0.priority == 1 }) {
                    NavigationStack {
                        ReminderDetailForm(
                            reminder: item, isCompleted: false, draft: ReminderDraft(item),
                            earlyAlerts: [], onToggleCompletion: {}
                        )
                        .toolbar {
                            ToolbarItem(placement: .cancellationAction) {
                                Button(role: .close) { showsReminder = false }
                            }
                        }
                        .navigationTitle(String(localized: "Title.Details", table: "ReminderEditor"))
                        #if os(iOS)
                        .navigationBarTitleDisplayMode(.inline)
                        #endif
                    }
                    #if os(macOS)
                    .frame(width: 480, height: 350)
                    #else
                    .presentationDetents([.medium])
                    #endif
                }
            }
    }

    @ViewBuilder
    private var content: some View {
        if let study = lists.first(where: { $0.id == "study" }) {
            if sizeClass == .compact {
                NavigationStack { ReminderListDetailView(list: study) }
            } else {
                SidebarSplitView {
                    List(lists, selection: .constant(study.id)) { list in
                        let count = samples.reminders.filter { $0.list == list.id && !$0.isCompleted }.count
                        ReminderListRow(list: list, openCount: count)
                    }
                    .navigationTitle(String(localized: "Title", table: "Lists"))
                } detail: {
                    ReminderListDetailView(list: study)
                }
            }
        }
    }

    private var lists: [PlannerCalendar] {
        samples.calendars.filter { $0.kind == .reminder }.map { sample in
            PlannerCalendar(
                id: sample.key, title: sample.title, kind: .reminder, color: sample.color,
                sourceIdentifier: "club", sourceTitle: "Schale", sourceType: .local, isReadOnly: false
            )
        }
    }

    static func reminders(in list: PlannerCalendar) -> [ReminderItem] {
        let calendar = Calendar.current
        let monday = calendar.date(from: DateComponents(year: 2027, month: 5, day: 17)) ?? .distantFuture
        let items = ScreenshotSamples.current.reminders.filter { $0.list == list.id }
        return items.enumerated().map { index, sample in
            let reference = CalendarItemReference(
                externalIdentifier: nil, localIdentifier: "reminder-\(index)", calendarIdentifier: list.id,
                title: sample.title
            )
            let due = sample.day.flatMap { day in
                calendar.date(byAdding: DateComponents(day: day, hour: sample.hour ?? 0), to: monday)
            }
            return ReminderItem(
                reference: reference, listIdentifier: list.id, title: sample.title, notes: sample.notes,
                dueDate: due, hasDueTime: sample.hour != nil, isCompleted: sample.isCompleted,
                priority: index == 2 ? 1 : 0, color: list.color
            )
        }
    }
}
#endif
