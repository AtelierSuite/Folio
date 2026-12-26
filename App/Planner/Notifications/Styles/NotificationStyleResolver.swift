import Foundation

public struct NotificationStyleResolver: Sendable {
    public let settings: NotificationStyleSettings
    public let capabilities: PlatformCapabilities

    public init(settings: NotificationStyleSettings = .shared, capabilities: PlatformCapabilities) {
        self.settings = settings
        self.capabilities = capabilities
    }

    public func style(for candidate: NotificationCandidate) -> NotificationAlertStyle {
        style(for: candidate.reference)
    }

    public func style(for reference: CalendarItemReference) -> NotificationAlertStyle {
        let style = settings.styleOverride(for: reference)
            ?? settings.defaultStyle(forCalendar: reference.calendarIdentifier)
        return style.supported(on: capabilities)
    }
}
