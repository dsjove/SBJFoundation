/// Mutable text being edited before it can necessarily be represented by a model value.
/// A failed parse changes only the draft, never the bound model value.
public struct SBJParsedTextDraft {
    public private(set) var text = ""
    public private(set) var isValid = true

    public init() {}

    public mutating func edit<Value>(_ newText: String, parse: (String) -> Value?) -> Value? {
        text = newText
        let parsed = parse(newText)
        isValid = parsed != nil
        return parsed
    }

    public mutating func reset(to formattedValue: String) {
        text = formattedValue
        isValid = true
    }
}
