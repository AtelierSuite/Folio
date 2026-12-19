#if os(macOS)
import AppKit

extension PlatformMenu {
    func menu() -> NSMenu {
        let menu = NSMenu()
        for (index, section) in sections.enumerated() {
            if index > 0 {
                menu.addItem(.separator())
            }
            section.forEach { menu.addItem(item(for: $0)) }
        }
        return menu
    }

    private func item(for entry: Entry) -> NSMenuItem {
        let target = PlatformMenuActionTarget(handler: entry.action)
        let item = NSMenuItem(title: entry.title, action: #selector(PlatformMenuActionTarget.run), keyEquivalent: "")
        item.target = target
        item.representedObject = target
        item.image = switch entry.icon {
        case .system(let name, let color):
            color.flatMap { NSImage.coloredSymbol(name, color: $0) }
                ?? NSImage(systemSymbolName: name, accessibilityDescription: nil)
        case .asset(let name):
            NSImage(named: name)
        }
        item.setAccessibilityIdentifier(entry.identifier)
        if !entry.children.isEmpty {
            let submenu = NSMenu(title: entry.title)
            for (index, section) in entry.children.enumerated() {
                if index > 0 {
                    submenu.addItem(.separator())
                }
                submenu.addItem(.sectionHeader(title: section.title))
                section.entries.forEach { submenu.addItem(self.item(for: $0)) }
            }
            item.submenu = submenu
        }
        if entry.isDestructive {
            item.attributedTitle = NSAttributedString(
                string: entry.title, attributes: [.foregroundColor: NSColor.systemRed]
            )
        }
        return item
    }
}

/// Menu items only hold their target weakly, so each item keeps this in `representedObject`.
private final class PlatformMenuActionTarget: NSObject {
    private let handler: @MainActor () -> Void

    init(handler: @escaping @MainActor () -> Void) {
        self.handler = handler
    }

    @objc func run() {
        handler()
    }
}
#endif
