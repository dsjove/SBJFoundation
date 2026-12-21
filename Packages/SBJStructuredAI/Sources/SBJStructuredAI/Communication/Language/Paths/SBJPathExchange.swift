import SBJStructuredSemantics

/// Only resolve accepts approximate keys. No provider arguments, encodings,
/// inference, or internal declaration/selector identifiers enter this language.
enum SBJPathRequest: Sendable, Equatable {
    case resolve(keys: [String])
    case describe(path: SBJResolvedKeyPath)
    case read(path: SBJResolvedKeyPath)
    case write(path: SBJResolvedKeyPath, value: SBJSchemaValue)

    case transform([SBJSemanticTransformation])

    var exactPaths: [SBJResolvedKeyPath] {
        switch self {
        case .transform(let operations): operations.map(\.targetPath)
        default: exactPath.map { [$0] } ?? []
        }
    }

    var exactPath: SBJResolvedKeyPath? {
        switch self {
        case .resolve, .transform: nil
        case .describe(let path), .read(let path), .write(let path, _): path
        }
    }
}

private extension SBJSemanticTransformation {
    var targetPath: SBJResolvedKeyPath {
        switch self {
        case .write(let path, _), .remove(let path), .removeMember(let path, _),
             .insert(let path, _, _), .move(let path, _, _): path
        }
    }
}

/// A receipt for the entire candidate, not independent operation receipts.
struct SBJPathTransformationResult: Sendable, Equatable {
    enum Outcome: String, Sendable, Equatable {
        case awaitingReview, committed, rejected, invalidated, indeterminate
    }
    let outcome: Outcome
}

struct SBJPathWriteResult: Sendable, Equatable {
    enum Outcome: Sendable, Equatable {
        /// The host owns review and the exact pending candidate. The model
        /// cannot approve it or regard a proposal as a committed value.
        case awaitingReview
        /// Nil means readback unavailable; .some(.null) is an actual null value.
        case committed(value: SBJSchemaValue?)
        case rejected
        case invalidated
        case indeterminate
    }
    let path: SBJResolvedKeyPath
    let outcome: Outcome
}

/// Only the Schema Actor supplies these results. Representation and provider
/// adapters must not synthesize successful execution evidence.
enum SBJPathResponse: Sendable, Equatable {
    case resolve(SBJResolutionResult)
    case describe(SBJPathDescription)
    case read(SBJPathReadResult)
    case write(SBJPathWriteResult)
    case transform(SBJPathTransformationResult)
    case failure(SBJPathFailure)
}
