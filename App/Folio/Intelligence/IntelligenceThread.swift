import Planner
import SwiftUI

@available(iOS 27, macOS 27, *)
struct IntelligenceThread: View {
    @Environment(CalendarStore.self) private var store
    @Environment(NotesLibrary.self) private var library
    @Environment(StandaloneAlarmCenter.self) private var alarms
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Binding var itemRequest: CalendarItemRequest?
    @State private var blurVisible = false
    @State private var agent: AddAgent?
    @State private var selectedNote: NoteEntity?
    @State private var selectedAlarm: StandaloneAlarm?
    @State private var input = ""
    @State private var inputID = UUID()
    @State private var task: Task<Void, Never>?
    @FocusState private var focused: Bool

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 16) {
                    ForEach(agent?.messages ?? []) { message in
                        row(message)
                    }
                    if agent?.busy == true {
                        ProgressView()
                            .progressViewStyle(TypingIndicatorStyle())
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    Color.clear.frame(height: 1).id("end")
                }
                .padding()
            }
            .onScrollGeometryChange(for: CGFloat.self) { geometry in
                geometry.containerSize.height - geometry.contentInsets.bottom
            } action: { previous, current in
                if current < previous && focused {
                    proxy.scrollTo("end", anchor: .bottom)
                }
            }
            .scrollEdgeEffectStyle(.soft, for: .bottom)
            .scrollDismissesKeyboard(.interactively)
            .onChange(of: agent?.messages.count) {
                withAnimation { proxy.scrollTo("end", anchor: .bottom) }
            }
        }
        .safeAreaBar(edge: .bottom, spacing: 0) { composer }
        .frame(maxWidth: 700)
        .frame(maxWidth: .infinity)
        .background {
            Rectangle()
                .fill(.ultraThinMaterial)
                .ignoresSafeArea(.all, edges: .vertical)
                .opacity(blurVisible || reduceMotion ? 1 : 0)
                .animation(reduceMotion ? nil : .easeOut(duration: 0.3), value: blurVisible)
        }
        .onAppear {
            blurVisible = true
            if agent == nil { agent = AddAgent(store: store, library: library, alarms: alarms) }
        }
        .onDisappear { task?.cancel() }
        .sheet(item: $selectedAlarm) { alarm in
            StandaloneAlarmComposerView(editing: alarm)
        }
        .sheet(item: $selectedNote) { note in
            NavigationStack {
                RecapNoteEditor(url: note.url)
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button(role: .confirm) { selectedNote = nil }
                        }
                    }
            }
            #if os(macOS)
            .frame(minWidth: 460, minHeight: 480)
            #endif
        }
    }

    private func row(_ message: AddAgent.Message) -> some View {
        Group {
            if let blocks = message.reply {
                IntelligenceReply(blocks: blocks)
                    .textSelection(.enabled)
                    .padding(.vertical, 8)
            } else if let destination = message.destination {
                Button {
                    focused = false
                    switch destination {
                    case .event(let request), .reminder(let request): itemRequest = request
                    case .note(let note): selectedNote = note
                    case .alarm(let alarm): selectedAlarm = alarms.alarms.first { $0.id == alarm.id }
                    }
                } label: {
                    bubble(message)
                        .contentShape(.rect(cornerRadius: 20))
                        .glassEffect(.regular.interactive(), in: .rect(cornerRadius: 20))
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier(destination.identifier)
            } else {
                let glass: Glass = message.symbol == nil ? .identity : .regular
                bubble(message)
                    .textSelection(.enabled)
                    .glassEffect(
                        message.fromUser ? .regular.tint(.accentColor.opacity(0.22)) : glass,
                        in: .rect(cornerRadius: 20)
                    )
            }
        }
        .frame(maxWidth: .infinity, alignment: message.fromUser ? .trailing : .leading)
    }

    private func bubble(_ message: AddAgent.Message) -> some View {
        HStack(alignment: .top) {
            if let symbol = message.symbol {
                Image(systemName: symbol).foregroundStyle(.tint).font(.title2)
            }
            VStack(alignment: .leading, spacing: 4) {
                Text(verbatim: message.text).fontWeight(message.symbol == nil ? .regular : .semibold)
                if let detail = message.detail {
                    Text(verbatim: detail).font(.subheadline).foregroundStyle(.secondary)
                }
            }
        }
        .padding(14)
        .clipShape(.rect(cornerRadius: 20))
    }

    private var canSend: Bool {
        !input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && task == nil
    }

    private var composer: some View {
        ZStack(alignment: .bottomTrailing) {
            TextField(String(localized: "Prompt", table: "Intelligence"), text: $input, axis: .vertical)
                .textFieldStyle(.plain)
                .lineLimit(1...7)
                .accessibilityIdentifier("Intelligence.Input")
                .focused($focused)
                .onAppear { focused = true }
                .id(inputID)
                .padding(.leading, 20)
                .padding(.trailing, 60)
                .padding(.vertical, 19)
                .frame(minHeight: 60)
                .glassEffect(.regular, in: .rect(cornerRadius: 30, style: .continuous))
            sendButton.padding(8)
        }
        .padding([.horizontal, .bottom])
    }

    private var sendButton: some View {
        Button {
            guard let agent, task == nil else { return }
            let request = input.trimmingCharacters(in: .whitespacesAndNewlines)
            input = ""
            inputID = UUID()
            task = Task {
                await agent.send(request)
                task = nil
            }
        } label: {
            Image(systemName: "arrow.up")
                .font(.title3)
                .foregroundStyle(canSend ? Color.white : .secondary)
                .frame(width: 44, height: 44)
                .glassEffect(.regular.tint(canSend ? .accentColor : nil).interactive(), in: .circle)
        }
        .accessibilityLabel(String(localized: "Send", table: "Intelligence"))
        .accessibilityIdentifier("Intelligence.Send")
        .buttonStyle(.plain)
        .disabled(!canSend)
    }
}

private struct TypingIndicatorStyle: ProgressViewStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        PhaseAnimator(reduceMotion ? [0] : [0, 1, 2, 3]) { phase in
            HStack(spacing: 5) {
                ForEach(1...3, id: \.self) { index in
                    Circle()
                        .frame(width: 7, height: 7)
                        .opacity(reduceMotion || phase == index ? 0.9 : 0.4)
                }
            }
        } animation: { _ in
            .easeInOut(duration: 0.28)
        }
        .padding(.horizontal, 16)
        .frame(height: 44)
        .glassEffect(.regular, in: .capsule)
    }
}
