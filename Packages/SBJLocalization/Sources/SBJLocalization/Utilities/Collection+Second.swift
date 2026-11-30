public extension Collection {
    var second: Element? {
        guard startIndex != endIndex else { return nil }
        let next = index(after: startIndex)
        return next == endIndex ? nil : self[next]
    }
}
