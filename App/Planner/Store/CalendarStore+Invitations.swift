import Foundation

extension CalendarStore {
    public static let invitationLookahead: TimeInterval = 180 * 86400
    private static let invitationCacheWindow: TimeInterval = 60

    public struct InvitationRevision: Equatable, Sendable {
        let eventKitRevision: Int
        let hiddenCalendarIdentifiers: Set<String>
        let hiddenInvitationIdentifiers: Set<String>
    }

    public var invitationRevision: InvitationRevision {
        InvitationRevision(
            eventKitRevision: eventKitRevision,
            hiddenCalendarIdentifiers: hiddenCalendarIdentifiers,
            hiddenInvitationIdentifiers: hiddenInvitationIdentifiers
        )
    }

    /// Reads the source directly so the long lookahead doesn't replace the cached window of the visible page.
    public func pendingInvitations(from start: Date = .now) async -> [CalendarEvent] {
        await upcomingEvents(from: start)
            .filter { !$0.isHiddenInvitation(among: hiddenInvitationIdentifiers) }
            .pendingInvitations()
    }

    public func hiddenInvitations(from start: Date = .now) async -> [CalendarEvent] {
        await upcomingEvents(from: start).hiddenInvitations(among: hiddenInvitationIdentifiers)
    }

    public func setHidden(_ isHidden: Bool, invitation: CalendarEvent) {
        if isHidden {
            hiddenInvitationIdentifiers.insert(invitation.invitationIdentifier)
        } else {
            hiddenInvitationIdentifiers.remove(invitation.invitationIdentifier)
        }
        visibilityStorage.hiddenInvitationIdentifiers = hiddenInvitationIdentifiers
        contentRevision += 1
    }

    private func upcomingEvents(from start: Date) async -> [CalendarEvent] {
        let fetchedEvents: [CalendarEvent]
        if let cached = cachedInvitationLookahead,
           cached.revision == eventKitRevision,
           abs(cached.referenceStart.timeIntervalSince(start)) < Self.invitationCacheWindow {
            fetchedEvents = cached.events
        } else {
            let revisionBeforeFetch = eventKitRevision
            let interval = DateInterval(start: start, duration: Self.invitationLookahead)
            let loaded = await source.events(in: interval)
            if revisionBeforeFetch == eventKitRevision {
                cachedInvitationLookahead = InvitationLookaheadCache(
                    revision: revisionBeforeFetch,
                    referenceStart: start,
                    events: loaded
                )
            }
            fetchedEvents = loaded
        }
        return fetchedEvents.filter { !hiddenCalendarIdentifiers.contains($0.calendarIdentifier) }
    }
}
