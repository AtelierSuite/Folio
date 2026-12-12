import Planner
import SwiftUI

struct CalendarDayLinkedNoteSlot: View {
    @Environment(CalendarNavigation.self) private var navigation
    @Environment(NotesLibrary.self) private var library
    var showsDivider = true

    var body: some View {
        let date = navigation.selectedDate
        if library.store != nil, let note = library.dailyNote(on: date) {
            VStack(spacing: 0) {
                DailyNoteCard(note: note, date: date)
                if showsDivider {
                    Divider()
                }
            }
        }
    }
}
