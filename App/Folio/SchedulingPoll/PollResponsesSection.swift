import Planner
import SwiftUI

extension PollAnswer {
    var localizedLabel: String {
        switch self {
        case .available: String(localized: "Answer.Yes", table: "SchedulingPoll")
        case .maybe: String(localized: "Answer.Maybe", table: "SchedulingPoll")
        case .unavailable: String(localized: "Answer.No", table: "SchedulingPoll")
        }
    }
}

struct PollResponseMatrixRow: Identifiable {
    let id: String
    let name: String
    let answers: [PollAnswer?]
}

struct PollResponsesMatrixCard: View {
    let optionDates: [Date]
    let bestOptionIndex: Int?
    let rows: [PollResponseMatrixRow]
    let totals: [Int]
    var isConfirmDisabled = false
    var onConfirmOption: ((Int) -> Void)?

    private let headerHeight: CGFloat = 36
    private let rowHeight: CGFloat = 32
    private let actionRowHeight: CGFloat = 36
    private let columnWidth: CGFloat = 66
    private let nameColumnWidth: CGFloat = 80

    private var cardBackground: Color {
        #if os(iOS)
        Color(uiColor: .secondarySystemGroupedBackground)
        #else
        Color(nsColor: .controlBackgroundColor)
        #endif
    }

    var body: some View {
        ScrollView(.horizontal) {
            HStack(alignment: .top, spacing: 0) {
                frozenLeadingColumn
                    .background(cardBackground)
                    .zIndex(1)
                    .visualEffect { content, proxy in
                        let minX = proxy.frame(in: .named("pollMatrixScroll")).minX
                        return content.offset(x: max(0, -minX))
                    }

                scrollingDateColumns
            }
            .padding(.vertical, 8)
            .background(cardBackground)
        }
        .coordinateSpace(name: "pollMatrixScroll")
        .scrollIndicators(.visible, axes: .horizontal)
        .overlay(alignment: .trailing) {
            if optionDates.count > 3 {
                LinearGradient(
                    colors: [cardBackground.opacity(0), cardBackground.opacity(0.85)],
                    startPoint: .leading,
                    endPoint: .trailing
                )
                .frame(width: 16)
                .allowsHitTesting(false)
            }
        }
    }

    private var frozenLeadingColumn: some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                Color.clear
                    .frame(height: headerHeight)

                if rows.isEmpty {
                    Text(String(localized: "Responses.Empty", table: "SchedulingPoll"))
                        .font(.body)
                        .foregroundStyle(.secondary)
                        .frame(height: rowHeight, alignment: .leading)
                } else {
                    ForEach(rows) { row in
                        Text(row.name)
                            .font(.body)
                            .lineLimit(1)
                            .frame(height: rowHeight, alignment: .leading)
                    }
                }

                Divider()
                    .padding(.vertical, 4)

                Text(String(localized: "Responses.Total", table: "SchedulingPoll"))
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .frame(height: rowHeight, alignment: .leading)

                if onConfirmOption != nil {
                    Text(String(localized: "Responses.Pick", table: "SchedulingPoll"))
                        .font(.body)
                        .foregroundStyle(.secondary)
                        .frame(height: actionRowHeight, alignment: .leading)
                }
            }
            .frame(width: nameColumnWidth, alignment: .leading)
            .padding(.leading, 16)
            .padding(.trailing, 8)

            Divider()
        }
    }

    private var scrollingDateColumns: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 4) {
                ForEach(Array(optionDates.enumerated()), id: \.offset) { index, date in
                    let isBest = index == bestOptionIndex
                    VStack(spacing: 1) {
                        Text(date.formatted(.dateTime.month(.defaultDigits).day()))
                        Text(date.formatted(date: .omitted, time: .shortened))
                    }
                    .font(.caption.monospacedDigit().weight(isBest ? .semibold : .regular))
                    .foregroundStyle(isBest ? Color.accentColor : .secondary)
                    .frame(width: columnWidth, height: headerHeight)
                }
            }

            if rows.isEmpty {
                HStack(spacing: 4) {
                    ForEach(optionDates.indices, id: \.self) { _ in
                        Text(verbatim: "–")
                            .font(.footnote)
                            .foregroundStyle(.tertiary)
                            .frame(width: columnWidth, height: rowHeight)
                    }
                }
            } else {
                ForEach(rows) { row in
                    HStack(spacing: 4) {
                        ForEach(optionDates.indices, id: \.self) { index in
                            let answer = row.answers.indices.contains(index) ? row.answers[index] : nil
                            PollAnswerBadge(answer: answer)
                                .frame(width: columnWidth, height: rowHeight)
                        }
                    }
                }
            }

            Divider()
                .padding(.vertical, 4)

            HStack(spacing: 4) {
                ForEach(optionDates.indices, id: \.self) { index in
                    let count = totals.indices.contains(index) ? totals[index] : 0
                    let isBest = index == bestOptionIndex
                    Text(count, format: .number)
                        .font(.body.monospacedDigit().weight(isBest ? .semibold : .regular))
                        .foregroundStyle(isBest ? Color.accentColor : .secondary)
                        .frame(width: columnWidth, height: rowHeight)
                }
            }

            if let onConfirmOption {
                HStack(spacing: 4) {
                    ForEach(optionDates.indices, id: \.self) { index in
                        let isBest = index == bestOptionIndex
                        Button {
                            onConfirmOption(index)
                        } label: {
                            Image(systemName: isBest ? "checkmark.circle.fill" : "circle")
                                .font(.title3)
                                .foregroundStyle(isBest ? AnyShapeStyle(Color.accentColor) : AnyShapeStyle(.tertiary))
                                .frame(width: columnWidth, height: actionRowHeight)
                                .contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                        .disabled(isConfirmDisabled)
                        .opacity(isConfirmDisabled ? 0.4 : 1)
                    }
                }
            }
        }
        .padding(.leading, 8)
        .padding(.trailing, 14)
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
                    TextField(String(localized: "AddResponse.Name", table: "SchedulingPoll"), text: $name)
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
                                    Text(answer.localizedLabel).tag(answer)
                                }
                            } label: {
                                EmptyView()
                            }
                            .pickerStyle(.segmented)
                            .frame(maxWidth: 160)
                        }
                    }
                } header: {
                    Text(String(localized: "AddResponse.Availability", table: "SchedulingPoll"))
                }
            }
            .formStyle(.grouped)
            .navigationTitle(String(localized: "AddResponse.Title", table: "SchedulingPoll"))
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
