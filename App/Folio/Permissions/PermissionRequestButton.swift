import Planner
import SwiftUI

struct PermissionRequestButton: View {
    @Environment(PermissionCenter.self) private var center
    let kind: PermissionKind

    var body: some View {
        Button(kind.requestAction) {
            Task {
                await center.request(kind)
            }
        }
    }
}
