import Foundation

public enum MonthCellOverflow {
    public static func capacity(height: Double, rowHeight: Double, spacing: Double) -> Int {
        guard rowHeight > 0, height >= rowHeight else { return 0 }
        return Int(((height + spacing) / (rowHeight + spacing)).rounded(.down))
    }
}
