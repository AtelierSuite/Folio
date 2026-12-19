import SwiftUI

enum OnboardingFeature: String, CaseIterable, Identifiable {
    case calendar
    case notes
    case privacy

    var id: String { rawValue }

    var icon: Image {
        switch self {
        case .calendar: Image(systemName: "calendar.day.timeline.left")
        case .notes: Image("steno")
        case .privacy: Image(systemName: "hand.raised.fill")
        }
    }

    var title: String {
        localized("Title")
    }

    var description: String {
        localized("Description")
    }

    private func localized(_ suffix: String) -> String {
        let key = "Feature.\(rawValue.prefix(1).uppercased() + rawValue.dropFirst()).\(suffix)"
        return String(localized: String.LocalizationValue(key), table: "Onboarding")
    }
}
