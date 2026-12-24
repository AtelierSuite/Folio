import Foundation

extension AgentToolName {
    private static let reminderIdentifier = AgentToolParameter.required(
        "reminder_id", "Reminder ID from list_reminders."
    )

    static let listRemindersDefinition = AgentToolDefinition(
        "List Reminders",
        "List reminders in the lists the user shows, open ones first, then by due date.",
        effect: .reads,
        parameters: [
            .optional("query", "Only reminders whose title or notes contain all of these words."),
            .optional("due_by", "Only reminders due on or before this day or time. Includes overdue ones."),
            .optional("list_id", "Only reminders in this list."),
            .optional("include_completed", "Also those completed in the last 30 days. Default false.", kind: .boolean),
            .limit
        ]
    )

    static let createReminderDefinition = AgentToolDefinition(
        "Create Reminder",
        "Create a reminder. It alerts the user at the due time when due has a time.",
        effect: .adds,
        parameters: [
            .required("title", "Reminder title."),
            .optional("due", "yyyy-MM-ddTHH:mm in the user's time zone, or yyyy-MM-dd for a day."),
            .optional("list_id", "List to add it to. Default the user's default list."),
            .optional("notes", "Reminder notes.")
        ]
    )

    static let updateReminderDefinition = AgentToolDefinition(
        "Update Reminder",
        "Change the given fields of a reminder. The replaced details can't be recovered.",
        effect: .overwrites,
        parameters: [
            reminderIdentifier,
            .optional("title", "New title."),
            .optional("due", "New due day or time."),
            .optional("list_id", "List to move it to."),
            .optional("notes", "New notes, replacing the old ones. Empty removes them.")
        ]
    )

    static let completeReminderDefinition = AgentToolDefinition(
        "Complete Reminder",
        "Mark a reminder as completed, or as not completed.",
        effect: .adds,
        parameters: [
            reminderIdentifier,
            .optional("completed", "Default true.", kind: .boolean)
        ]
    )

    static let deleteReminderDefinition = AgentToolDefinition(
        "Delete Reminder",
        """
        Permanently delete a reminder, which can't be recovered. A repeating reminder stops repeating too. \
        To finish one, use complete_reminder. \
        Confirm with the user first.
        """,
        effect: .deletes,
        parameters: [reminderIdentifier]
    )
}
