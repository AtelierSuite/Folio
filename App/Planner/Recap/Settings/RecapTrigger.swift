import Foundation

public enum RecapTrigger: String, Sendable, CaseIterable {
    /// Every recap day at the chosen time.
    case time
    /// On arriving home after the earliest time, or at the chosen time if Folio hasn't seen an arrival by then.
    case arrival
}
