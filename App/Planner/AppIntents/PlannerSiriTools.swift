#if !os(watchOS)
import AppIntents

@available(iOS 27.3, macOS 27.3, visionOS 27.3, *)
extension OpenEventIntent: ToolIntent {}

@available(iOS 27.3, macOS 27.3, visionOS 27.3, *)
extension SetReminderCompletedIntent: ToolIntent {}

@available(iOS 27.3, macOS 27.3, visionOS 27.3, *)
extension JoinNextMeetingIntent: ToolIntent {}

@available(iOS 27.3, macOS 27.3, visionOS 27.3, *)
extension DirectionsToNextEventIntent: ToolIntent {}
#endif
