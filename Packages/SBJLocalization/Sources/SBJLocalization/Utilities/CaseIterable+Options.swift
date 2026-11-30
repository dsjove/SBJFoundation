/// Recovers the cases of a dynamically supplied, hashable CaseIterable type.
/// Returns nil for unsupported types or an empty case collection.
public func sbjCaseIterableOptions<Value>(for type: Value.Type) -> [Value]? {
    guard type is any Hashable.Type,
          let caseIterable = type as? any CaseIterable.Type else { return nil }
    let values = caseIterable.allCases.compactMap { $0 as? Value }
    return values.isEmpty ? nil : values
}
