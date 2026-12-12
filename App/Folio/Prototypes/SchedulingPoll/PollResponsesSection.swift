import SwiftUI

struct PollResponsesSection: View {
    @Binding var poll: SchedulingPoll
    @State private var isAddingResponse = false

    var body: some View {
        Section {
            if poll.respondents.isEmpty {
                Text(verbatim: "No responses yet.")
                    .foregroundStyle(.secondary)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    responsesGrid
                        .padding(.vertical, 4)
                }
            }
            Button {
                isAddingResponse = true
            } label: {
                Label { Text(verbatim: "Add Response") } icon: { Image(systemName: "plus") }
            }
        } header: {
            Text(verbatim: "Responses")
        }
        .sheet(isPresented: $isAddingResponse) {
            AddPollResponseSheet(holds: poll.holds) { respondent in
                poll.respondents.append(respondent)
            }
        }
    }

    private var responsesGrid: some View {
        Grid(horizontalSpacing: 14, verticalSpacing: 10) {
            GridRow {
                Color.clear.frame(width: 80, height: 1).gridCellUnsizedAxes([.vertical])
                ForEach(poll.holds.indices, id: \.self) { index in
                    Text(verbatim: PollOptionNumber.symbol(for: index))
                        .font(.subheadline.weight(.semibold).monospacedDigit())
                        .foregroundStyle(poll.holds[index].id == poll.bestHoldID ? Color.accentColor : .secondary)
                        .frame(minWidth: 44)
                }
            }
            ForEach(poll.respondents) { respondent in
                GridRow {
                    Text(respondent.name)
                        .lineLimit(1)
                        .frame(minWidth: 80, alignment: .leading)
                        .gridColumnAlignment(.leading)
                    ForEach(poll.holds) { hold in
                        PollAnswerBadge(answer: respondent.answers[hold.id])
                            .frame(minWidth: 44)
                    }
                }
            }
            Divider()
            GridRow {
                Text(verbatim: Locale.current.language.languageCode == .japanese ? "合計" : "Yes")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .frame(minWidth: 80, alignment: .leading)
                    .gridColumnAlignment(.leading)
                ForEach(poll.holds) { hold in
                    Text(poll.count(of: .available, for: hold), format: .number)
                        .font(.footnote.monospacedDigit().weight(hold.id == poll.bestHoldID ? .bold : .regular))
                        .foregroundStyle(hold.id == poll.bestHoldID ? Color.accentColor : .secondary)
                        .frame(minWidth: 44)
                }
            }
        }
    }
}

struct PollAnswerBadge: View {
    let answer: PollAnswer?

    private var isJapanese: Bool {
        Locale.current.language.languageCode == .japanese
    }

    var body: some View {
        if let answer {
            if isJapanese {
                Image(systemName: symbolName(for: answer))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(color(for: answer))
            } else {
                Text(verbatim: answer.localizedLabel)
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(color(for: answer))
            }
        } else {
            Text(verbatim: "–")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }

    private func symbolName(for answer: PollAnswer) -> String {
        switch answer {
        case .available: "circle"
        case .maybe: "triangle"
        case .unavailable: "xmark"
        }
    }

    private func color(for answer: PollAnswer) -> Color {
        switch answer {
        case .available: .green
        case .maybe: .orange
        case .unavailable: .red
        }
    }
}

private struct AddPollResponseSheet: View {
    @Environment(\.dismiss) private var dismiss
    let holds: [PollHold]
    let onAdd: (PollRespondent) -> Void

    @State private var name = ""
    @State private var answers: [UUID: PollAnswer] = [:]

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField(text: $name) { Text(verbatim: "Name") }
                }
                Section {
                    ForEach(Array(holds.enumerated()), id: \.element.id) { index, hold in
                        HStack {
                            PollOptionNumber(index: index)
                            Text(hold.startDate.formatted(
                                .dateTime.weekday(.abbreviated).month().day().hour().minute()
                            ))
                                .font(.subheadline)
                            Spacer()
                            Picker(selection: answerBinding(for: hold.id)) {
                                ForEach(PollAnswer.allCases, id: \.self) { answer in
                                    Text(verbatim: answer.localizedLabel).tag(answer)
                                }
                            } label: {
                                EmptyView()
                            }
                            .pickerStyle(.segmented)
                            .frame(maxWidth: 160)
                        }
                    }
                } header: {
                    Text(verbatim: "Availability")
                }
            }
            .formStyle(.grouped)
            .navigationTitle(Text(verbatim: "Add Response"))
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(role: .cancel) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(role: .confirm) {
                        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !trimmed.isEmpty else { return }
                        var resolved = answers
                        for hold in holds where resolved[hold.id] == nil {
                            resolved[hold.id] = .available
                        }
                        onAdd(PollRespondent(id: UUID(), name: trimmed, answers: resolved))
                        dismiss()
                    }
                    .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }

    private func answerBinding(for holdID: UUID) -> Binding<PollAnswer> {
        Binding(
            get: { answers[holdID] ?? .available },
            set: { answers[holdID] = $0 }
        )
    }
}
