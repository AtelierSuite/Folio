import SwiftUI

struct PollResponsesSection: View {
    let poll: SchedulingPoll
    let onAddResponse: () -> Void

    var body: some View {
        Section {
            if poll.respondents.isEmpty {
                Text(verbatim: "No responses yet.")
                    .foregroundStyle(.secondary)
            } else {
                PollResponsesMatrixView(
                    optionDates: poll.holds.map(\.startDate),
                    bestOptionIndex: poll.holds.firstIndex { $0.id == poll.bestHoldID },
                    rows: poll.respondents.map { respondent in
                        PollResponseMatrixRow(
                            id: respondent.id.uuidString,
                            name: respondent.name,
                            answers: poll.holds.map { respondent.answers[$0.id] }
                        )
                    },
                    totals: poll.holds.map { poll.count(of: .available, for: $0) }
                )
                .listRowInsets(EdgeInsets(top: 10, leading: 16, bottom: 10, trailing: 0))
            }
            Button(action: onAddResponse) {
                Label { Text(verbatim: "Add Response") } icon: { Image(systemName: "plus") }
            }
        } header: {
            Text(verbatim: "Responses")
        }
    }
}

struct PollResponseMatrixRow: Identifiable {
    let id: String
    let name: String
    let answers: [PollAnswer?]
}

struct PollResponsesMatrixView: View {
    let optionDates: [Date]
    let bestOptionIndex: Int?
    let rows: [PollResponseMatrixRow]
    let totals: [Int]?

    private let headerHeight: CGFloat = 34
    private let rowHeight: CGFloat = 30
    private let columnWidth: CGFloat = 52

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                Color.clear
                    .frame(height: headerHeight)
                ForEach(rows) { row in
                    Text(row.name)
                        .font(.subheadline)
                        .lineLimit(1)
                        .frame(height: rowHeight, alignment: .leading)
                }
                if totals != nil {
                    Divider()
                        .padding(.vertical, 4)
                    Text(verbatim: Locale.current.language.languageCode == .japanese ? "合計" : "Yes")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .frame(height: rowHeight, alignment: .leading)
                }
            }
            .frame(width: 84, alignment: .leading)
            .padding(.trailing, 8)

            Divider()

            ScrollView(.horizontal, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: 4) {
                        ForEach(Array(optionDates.enumerated()), id: \.offset) { index, date in
                            let isBest = index == bestOptionIndex
                            VStack(spacing: 1) {
                                Text(date.formatted(.dateTime.month(.defaultDigits).day()))
                                    .font(.caption.weight(.semibold).monospacedDigit())
                                    .foregroundStyle(isBest ? Color.accentColor : .primary)
                                Text(date.formatted(date: .omitted, time: .shortened))
                                    .font(.caption2.monospacedDigit())
                                    .foregroundStyle(isBest ? Color.accentColor : .secondary)
                            }
                            .frame(width: columnWidth, height: headerHeight)
                        }
                    }
                    ForEach(rows) { row in
                        HStack(spacing: 4) {
                            ForEach(optionDates.indices, id: \.self) { index in
                                let answer = row.answers.indices.contains(index) ? row.answers[index] : nil
                                PollAnswerBadge(answer: answer)
                                    .frame(width: columnWidth, height: rowHeight)
                            }
                        }
                    }
                    if let totals {
                        Divider()
                            .padding(.vertical, 4)
                        HStack(spacing: 4) {
                            ForEach(optionDates.indices, id: \.self) { index in
                                let count = totals.indices.contains(index) ? totals[index] : 0
                                let isBest = index == bestOptionIndex
                                Text(count, format: .number)
                                    .font(.footnote.monospacedDigit().weight(isBest ? .bold : .regular))
                                    .foregroundStyle(isBest ? Color.accentColor : .secondary)
                                    .frame(width: columnWidth, height: rowHeight)
                            }
                        }
                    }
                }
                .padding(.leading, 8)
                .padding(.trailing, 16)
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

struct AddPollResponseSheet: View {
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
                    ForEach(holds) { hold in
                        HStack {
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
