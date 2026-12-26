import Foundation

enum IntentStrings {
    static func resource(_ key: String.LocalizationValue) -> LocalizedStringResource {
        LocalizedStringResource(key, table: "AppIntents", bundle: #bundle)
    }

    static func string(_ key: String.LocalizationValue) -> String {
        String(localized: key, table: "AppIntents", bundle: #bundle)
    }
}
