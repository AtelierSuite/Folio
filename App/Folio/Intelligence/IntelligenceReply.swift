import Planner
import SwiftUI

struct IntelligenceReply: View {
    let blocks: [MarkdownBlock]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(blocks.indices, id: \.self) { index in
                blockView(blocks[index])
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder
    private func blockView(_ block: MarkdownBlock) -> some View {
        switch block {
        case .paragraph(let content):
            Text(content.formattedReply)
        case .heading(let level, let content):
            Text(content.formattedReply)
                .font(level == 1 ? .title2.bold() : .headline)
                .accessibilityAddTraits(.isHeader)
        case .list(let list):
            ForEach(list.items.indices, id: \.self) { index in
                let item = list.items[index]
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    if let checkbox = item.checkbox {
                        Image(systemName: checkbox == .checked ? "checkmark.square" : "square")
                    } else {
                        Text(verbatim: list.isOrdered ? "\(list.startIndex + index)." : "•")
                    }
                    IntelligenceReply(blocks: item.blocks)
                }
            }
        case .table(let table):
            ReplyTable(table: table)
        case .blockQuote(let content):
            IntelligenceReply(blocks: content)
                .foregroundStyle(.secondary)
                .padding(.leading, 12)
                .overlay(alignment: .leading) { Capsule().fill(.secondary).frame(width: 3) }
        case .codeBlock(_, let code):
            Text(verbatim: code).font(.system(.callout, design: .monospaced))
        case .thematicBreak:
            Divider()
        case .image(let image):
            Text(verbatim: image.altText)
        case .html(let source):
            Text(verbatim: source)
        }
    }
}

private struct ReplyTable: View {
    let table: MarkdownTable

    var body: some View {
        ScrollView(.horizontal) {
            Grid(alignment: .topLeading, horizontalSpacing: 16, verticalSpacing: 8) {
                row(table.header)
                    .fontWeight(.semibold)
                ForEach(table.rows.indices, id: \.self) { index in
                    Divider().gridCellUnsizedAxes(.horizontal)
                    row(table.rows[index])
                }
            }
            .font(.subheadline)
            .padding(12)
        }
        .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
        .background(.quaternary, in: .rect(cornerRadius: 12))
    }

    private func row(_ cells: MarkdownTable.Row) -> some View {
        GridRow {
            ForEach(cells.indices, id: \.self) { index in
                Text(cells[index].formattedReply)
                    .gridColumnAlignment(alignment(for: index))
            }
        }
    }

    private func alignment(for index: Int) -> HorizontalAlignment {
        guard table.columnAlignments.indices.contains(index) else { return .leading }
        switch table.columnAlignments[index] {
        case .leading: return .leading
        case .center: return .center
        case .trailing: return .trailing
        }
    }
}

private extension Array where Element == MarkdownInline {
    var formattedReply: AttributedString {
        reduce(into: AttributedString()) { result, inline in
            result.append(inline.formattedReply)
        }
    }
}

private extension MarkdownInline {
    var formattedReply: AttributedString {
        switch self {
        case .strong(let children):
            return children.styled(.stronglyEmphasized)
        case .emphasis(let children):
            return children.styled(.emphasized)
        case .strikethrough(let children):
            return children.styled(.strikethrough)
        case .code(let code):
            var value = AttributedString(code)
            value.font = .body.monospaced()
            return value
        case .link(let destination, let children):
            var value = children.formattedReply
            if let destination, let url = URL(string: destination),
               ["http", "https"].contains(url.scheme?.lowercased() ?? "") {
                value.link = url
            }
            return value
        default:
            return AttributedString(plainText)
        }
    }
}

private extension Array where Element == MarkdownInline {
    func styled(_ intent: InlinePresentationIntent) -> AttributedString {
        var value = formattedReply
        for run in value.runs {
            value[run.range].inlinePresentationIntent = (run.inlinePresentationIntent ?? []).union(intent)
        }
        return value
    }
}
