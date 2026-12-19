import Planner
import SwiftUI

@available(iOS 27, macOS 27, *)
struct IntelligenceThread: View {
    @Environment(CalendarStore.self) private var store
    @Environment(NotesLibrary.self) private var library
    @State private var agent: AddAgent?
    @State private var input = ""
    @State private var task: Task<Void, Never>?
    @FocusState private var focused: Bool

    var body: some View {
        VStack(spacing: 12) {
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 16) {
                        ForEach(agent?.messages ?? []) { message in
                            row(message)
                        }
                        if agent?.busy == true {
                            ProgressView()
                        }
                        Color.clear.frame(height: 1).id("end")
                    }
                    .padding()
                }
                .scrollDismissesKeyboard(.interactively)
                .onChange(of: agent?.messages.count) {
                    withAnimation { proxy.scrollTo("end", anchor: .bottom) }
                }
            }
            composer
        }
        .frame(maxWidth: 700)
        .frame(maxWidth: .infinity)
        .background {
            Rectangle()
                .fill(.regularMaterial)
                .ignoresSafeArea(.all, edges: .bottom)
        }
        .onAppear {
            if agent == nil { agent = AddAgent(store: store, library: library) }
            focused = true
        }
        .onDisappear { task?.cancel() }
    }

    private func row(_ message: AddAgent.Message) -> some View {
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
        .textSelection(.enabled)
        .padding(14)
        .background {
            if message.fromUser || message.symbol != nil {
                RoundedRectangle(cornerRadius: 20)
                    .fill(message.fromUser ? AnyShapeStyle(.tint.opacity(0.16)) : AnyShapeStyle(.background))
            }
        }
        .frame(maxWidth: .infinity, alignment: message.fromUser ? .trailing : .leading)
    }

    private var canSend: Bool {
        !input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && task == nil
    }

    private var composer: some View {
        HStack(alignment: .bottom, spacing: 8) {
            TextField(String(localized: "Prompt", table: "Intelligence"), text: $input, axis: .vertical)
                .textFieldStyle(.plain)
                .lineLimit(1...7)
                .accessibilityIdentifier("Intelligence.Input")
                .focused($focused)
                .padding(.leading, 12)
                .padding(.vertical, 11)
            Button {
                guard let agent, task == nil else { return }
                let request = input.trimmingCharacters(in: .whitespacesAndNewlines)
                input = ""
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
        .padding(8)
        .glassEffect(.regular, in: .rect(cornerRadius: 30, style: .circular))
        .padding([.horizontal, .bottom])
    }
}
