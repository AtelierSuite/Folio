#if os(macOS)
import SwiftUI

struct PackageLicenseView: View {
    let package: PackageAttribution

    var body: some View {
        ScrollView {
            Text(package.licenseText)
                .font(.caption.monospaced())
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(20)
        }
        .navigationTitle(package.name)
    }
}
#endif
