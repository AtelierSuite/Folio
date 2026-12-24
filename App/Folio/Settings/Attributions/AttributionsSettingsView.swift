#if os(macOS)
import SwiftUI

struct AttributionsSettingsView: View {
    private static let sourceCodeURL = URL(string: "https://github.com/AtelierSuite/Folio")!

    var body: some View {
        Form {
            Section {
                ForEach(PackageAttribution.all) { package in
                    NavigationLink(package.name) {
                        PackageLicenseView(package: package)
                    }
                }
            }
            Section {
                Link(destination: Self.sourceCodeURL) {
                    Label(
                        String(localized: "SourceCode", table: "Settings"),
                        systemImage: "chevron.left.forwardslash.chevron.right"
                    )
                }
                .accessibilityIdentifier("SourceCodeLink")
            }
        }
        .settingsCategoryStyle(.attributions)
    }
}
#endif
