import FoundationModels
import Planner
import SwiftUI

extension PlatformCapabilities {
    var supportsIntelligence: Bool {
        guard platform != .watch, #available(iOS 27, macOS 27, *) else { return false }
        #if DEBUG && targetEnvironment(simulator)
        if CommandLine.arguments.contains("-FolioTestIntelligenceUI") { return true }
        #endif
        if case .unavailable(.deviceNotEligible) = SystemLanguageModel.default.availability { return false }
        return true
    }

    var canUseIntelligence: Bool {
        guard supportsIntelligence, #available(iOS 27, macOS 27, *) else { return false }
        #if DEBUG && targetEnvironment(simulator)
        if CommandLine.arguments.contains("-FolioTestIntelligenceUI") { return true }
        #endif
        return SystemLanguageModel.default.isAvailable
    }
}

struct IntelligenceSettingsView: View {
    @AppStorage("Intelligence.Add") private var enabled = false
    @Environment(\.platformCapabilities) private var capabilities

    var body: some View {
        Form {
            Section {
                Toggle(String(localized: "Toggle", table: "Intelligence"), isOn: $enabled)
            } footer: {
                Text(String(localized: "Help", table: "Intelligence"))
            }
            if !capabilities.canUseIntelligence {
                Text(String(localized: "Unavailable", table: "Intelligence"))
            }
        }
        .settingsCategoryStyle(.intelligence)
    }
}
