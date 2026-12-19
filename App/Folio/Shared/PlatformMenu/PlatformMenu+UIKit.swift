#if os(iOS)
import UIKit

extension PlatformMenu {
    func menu() -> UIMenu {
        UIMenu(children: sections.map { section in
            UIMenu(options: .displayInline, children: section.map(element(for:)))
        })
    }

    private func element(for entry: Entry) -> UIMenuElement {
        let image: UIImage? = switch entry.icon {
        case .system(let name, let color):
            color.flatMap { UIImage.coloredSymbol(name, color: $0) } ?? UIImage(systemName: name)
        case .asset(let name):
            UIImage(named: name)
        }
        guard entry.children.isEmpty else {
            return UIMenu(title: entry.title, image: image, children: entry.children.map { section in
                UIMenu(title: section.title, options: .displayInline, children: section.entries.map(element(for:)))
            })
        }
        let action = UIAction(
            title: entry.title,
            image: image,
            identifier: UIAction.Identifier(entry.identifier),
            attributes: entry.isDestructive ? .destructive : []
        ) { _ in entry.action() }
        action.accessibilityIdentifier = entry.identifier
        return action
    }
}
#endif
