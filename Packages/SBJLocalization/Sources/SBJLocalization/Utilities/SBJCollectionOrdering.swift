/// Direction for comparable collection ordering.
public enum SBJSortDirection: String, Codable, Sendable, Equatable {
    case ascending
    case descending
}

/// Selects whether dictionary ordering uses keys or values.
public enum SBJDictionarySortBy: String, Codable, Sendable, Equatable {
    case key
    case value
}
