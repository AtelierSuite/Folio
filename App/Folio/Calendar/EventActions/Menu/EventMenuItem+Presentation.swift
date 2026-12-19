import Planner
import SwiftUI

extension EventMenuItem {
    var title: String {
        switch self {
        case .showDetails: String(localized: "Menu.ShowDetails", table: "EventActions")
        case .joinMeeting(let link): String(localized: "Menu.Join \(link.displayName)", table: "EventActions")
        case .startCountdown: String(localized: "Countdown.Start", table: "Countdown")
        case .stopCountdown: String(localized: "Countdown.Stop", table: "Countdown")
        case .respond: String(localized: "Detail.Respond", table: "Invitations")
        case .hideInvitation: String(localized: "List.Hide", table: "Invitations")
        case .edit: String(localized: "Menu.Edit", table: "EventActions")
        case .duplicate: String(localized: "Menu.Duplicate", table: "EventActions")
        case .moveToCalendar: String(localized: "Menu.MoveToCalendar", table: "EventActions")
        case .convertToReminder: String(localized: "Menu.ConvertToReminder", table: "EventActions")
        case .copy: String(localized: "Menu.Copy", table: "EventActions")
        case .openLinkedNote: String(localized: "Event.OpenNote", table: "LinkedNotes")
        case .createLinkedNote: String(localized: "Event.CreateNote", table: "LinkedNotes")
        case .getDirections: String(localized: "Menu.GetDirections", table: "EventActions")
        case .delete: String(localized: "Menu.Delete", table: "EventActions")
        }
    }

    var icon: PlatformMenu.Icon {
        switch self {
        case .showDetails: .system("info.circle")
        case .joinMeeting(let link): .system(link.provider.systemImage)
        case .startCountdown: .system("timer")
        case .stopCountdown: .system("stop.circle")
        case .respond: .system("envelope.badge")
        case .hideInvitation: .system("eye.slash")
        case .edit: .system("pencil")
        case .duplicate: .system("plus.square.on.square")
        case .moveToCalendar: .system("calendar")
        case .convertToReminder: .system("checklist")
        case .copy: .system("doc.on.doc")
        case .openLinkedNote: .asset("steno")
        case .createLinkedNote: .system("square.and.pencil")
        case .getDirections: .system("arrow.triangle.turn.up.right.diamond")
        case .delete: .system("trash")
        }
    }

    var isDestructive: Bool {
        self == .delete
    }

    var accessibilityIdentifier: String {
        switch self {
        case .showDetails: "EventMenu.ShowDetails"
        case .joinMeeting: "EventMenu.JoinMeeting"
        case .startCountdown: "EventMenu.StartCountdown"
        case .stopCountdown: "EventMenu.StopCountdown"
        case .respond: "EventMenu.Respond"
        case .hideInvitation: "EventMenu.HideInvitation"
        case .edit: "EventMenu.Edit"
        case .duplicate: "EventMenu.Duplicate"
        case .moveToCalendar: "EventMenu.MoveToCalendar"
        case .convertToReminder: "EventMenu.ConvertToReminder"
        case .copy: "EventMenu.Copy"
        case .openLinkedNote: "EventMenu.OpenNote"
        case .createLinkedNote: "EventMenu.CreateNote"
        case .getDirections: "EventMenu.GetDirections"
        case .delete: "EventMenu.Delete"
        }
    }
}
