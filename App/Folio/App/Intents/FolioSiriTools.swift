import AppIntents

@available(iOS 27.3, macOS 27.3, visionOS 27.3, *)
extension TodayAgendaIntent: ToolIntent {}

@available(iOS 27.3, macOS 27.3, visionOS 27.3, *)
extension WhatsNextIntent: ToolIntent {}

@available(iOS 27.3, macOS 27.3, visionOS 27.3, *)
extension GetDailyNoteIntent: ToolIntent {}

@available(iOS 27.3, macOS 27.3, visionOS 27.3, *)
extension AppendToDailyNoteIntent: ToolIntent {}

@available(iOS 27.3, macOS 27.3, visionOS 27.3, *)
extension GetEventNoteIntent: ToolIntent {}

@available(iOS 27.3, macOS 27.3, visionOS 27.3, *)
extension LinkNoteToEventIntent: ToolIntent {}

@available(iOS 27.3, macOS 27.3, visionOS 27.3, *)
extension AppendToEventNoteIntent: ToolIntent {}

@available(iOS 27.3, macOS 27.3, visionOS 27.3, *)
extension OpenNoteIntent: ToolIntent {}

@available(iOS 27.3, macOS 27.3, visionOS 27.3, *)
extension DeleteNoteIntent: ToolIntent {}

@available(iOS 27.3, macOS 27.3, visionOS 27.3, *)
extension RecapDayIntent: ToolIntent {}

#if os(iOS)
@available(iOS 27.3, *)
extension StartCountdownIntent: ToolIntent {}
#endif
