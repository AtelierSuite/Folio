import SwiftUI

struct CalendarDetailHeader<Content: View>: View {
    var color: Color?
    @ViewBuilder let content: Content

    var body: some View {
        Section {
            VStack(alignment: .leading, spacing: 6) {
                content
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .calendarStripe(color)
            .listRowInsets(EdgeInsets(top: 4, leading: 14, bottom: 4, trailing: 14))
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
        }
    }
}
