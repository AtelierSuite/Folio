import Foundation

extension NotificationAlertStyle {
    /// Time Sensitive is a toggle on Standard, not an option of its own.
    public var option: NotificationAlertStyle {
        self == .timeSensitive ? .standard : self
    }

    /// The style to use when this option is picked over another one.
    public func picked(on capabilities: PlatformCapabilities) -> NotificationAlertStyle {
        self == .standard ? NotificationStyleSettings.initialStyle.supported(on: capabilities) : self
    }

    public static func options(
        for kind: CalendarItemKind,
        on capabilities: PlatformCapabilities
    ) -> [NotificationAlertStyle] {
        allCases.filter { style in
            style.option == style && style.isAvailable(on: capabilities) && (style != .interactive || kind == .reminder)
        }
    }

    public func isAvailable(on capabilities: PlatformCapabilities) -> Bool {
        requiredFeature.map(capabilities.supports) ?? true
    }

    public func supported(on capabilities: PlatformCapabilities) -> NotificationAlertStyle {
        var style = self
        while !style.isAvailable(on: capabilities), let fallback = style.fallback {
            style = fallback
        }
        return style
    }
}
