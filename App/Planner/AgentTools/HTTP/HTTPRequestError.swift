public enum HTTPRequestError: Error, Sendable, Equatable {
    case malformed
    case tooLarge

    public var statusCode: Int {
        switch self {
        case .malformed: 400
        case .tooLarge: 413
        }
    }
}
