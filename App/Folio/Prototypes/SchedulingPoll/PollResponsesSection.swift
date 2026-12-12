import SwiftUI

struct PollResponsesSection: View {
    @Binding var poll: SchedulingPoll
    @State private var isAddingPerson = false
    @State private var newName = ""

    var body: some View {
        Section {
            Grid(horizontalSpacing: 6, verticalSpacing: 10) {
                GridRow {
                    Color.clear.frame(height: 1).gridCellUnsizedAxes([.horizontal, .vertical])
                    ForEach(poll.holds.indices, id: \.self) { index in
                        Text(verbatim: PollOptionNumber.symbol(for: index))
                            .font(.headline)
                            .foregroundStyle(poll.holds[index].id == poll.bestHoldID ? Color.accentColor : .secondary)
                    }
                }
                ForEach($poll.respondents) { $respondent in
                    GridRow {
                        Text(respondent.name)
                            .lineLimit(1)
                            .gridColumnAlignment(.leading)
                        ForEach(poll.holds) { hold in
                            PollAnswerCell(answer: respondent.answers[hold.id]) {
                                respondent.answers[hold.id] = $0
                            }
                        }
                    }
                }
                Divider()
                GridRow {
                    Text(verbatim: "◯ total")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .gridColumnAlignment(.leading)
                    ForEach(poll.holds) { hold in
                        Text(poll.count(of: .available, for: hold), format: .number)
                            .font(.footnote.monospacedDigit().weight(hold.id == poll.bestHoldID ? .bold : .regular))
                            .foregroundStyle(hold.id == poll.bestHoldID ? Color.accentColor : .secondary)
                    }
                }
            }
            .padding(.vertical, 4)
            Button {
                newName = ""
                isAddingPerson = true
            } label: {
                Label { Text(verbatim: "Add Person") } icon: { Image(systemName: "person.badge.plus") }
            }
        } header: {
            Text(verbatim: "Responses")
        } footer: {
            Text(verbatim: "Tap a cell to cycle ◯ △ ×.")
        }
        .alert(Text(verbatim: "Add Person"), isPresented: $isAddingPerson) {
            TextField(text: $newName) { Text(verbatim: "Name") }
            Button(role: .cancel) {}
            Button(role: .confirm) {
                let name = newName.trimmingCharacters(in: .whitespaces)
                guard !name.isEmpty else { return }
                poll.respondents.append(PollRespondent(id: UUID(), name: name, answers: [:]))
            }
        }
    }
}

private struct PollAnswerCell: View {
    let answer: PollAnswer?
    let onChange: (PollAnswer?) -> Void

    var body: some View {
        Button {
            onChange(answer.map(\.next) ?? .available)
        } label: {
            Text(verbatim: answer?.localizedLabel ?? "–")
                .font(Locale.current.language.languageCode == .japanese ? .title3 : .caption.weight(.semibold))
                .frame(minWidth: 36, minHeight: 32)
                .foregroundStyle(color)
                .background(color.opacity(answer == nil ? 0 : 0.12), in: .rect(cornerRadius: 8))
        }
        .buttonStyle(.plain)
    }

    private var color: Color {
        switch answer {
        case .available: .green
        case .maybe: .orange
        case .unavailable: .red
        case nil: .secondary
        }
    }
}
