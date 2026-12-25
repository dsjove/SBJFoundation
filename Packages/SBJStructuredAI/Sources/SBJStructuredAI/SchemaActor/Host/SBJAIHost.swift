import SBJStructuredSemantics
import SBJStructure

/// Application Information Source configuration. A type-only host has no live
/// access or execution capability. Document policy and atomic persistence are
/// supplied through the structural transaction contracts.
@MainActor
public struct SBJAIHost<Root> {
	/// Opt-in live single-property assignment. The default initializer retains detached review.
	public enum TransactionMode: Sendable, Equatable { case structural, prospectiveAutomatic }
	public let transactionMode: TransactionMode
	var usesProspectiveTransactions: Bool { transactionMode == .prospectiveAutomatic }
	public typealias Read = @MainActor () -> SBJStructuralDocument<Root>?
	public typealias Commit = @MainActor (Root, SBJStructuralDocument<Root>) async throws -> Void

	/// Side-effect-free permission to propose or invoke a declared method.
	/// External commands additionally require a dispatch contract and host-selected review policy.
	public typealias AuthorizeMethod = @MainActor (SBJStructuralSemanticMethod, SBJStructuralMethodEffect) -> Bool

	let commands: SBJAICommandHandler?
	func permitsCommand(_ method: SBJStructuralSemanticMethod) -> Bool { authorizeMethod(method, .externalCommand) }
	var supportsCommands: Bool { commands != nil }
	private let authorizeMethod: AuthorizeMethod
	private let read: Read?
	// The internal bridge will use these explicit capability boundaries.
	let schemaType: Root.Type?
	var supportsRuntimeAccess: Bool { read != nil }
	private let commit: Commit?
	private let mutationAuthorization: @MainActor (SBJStructuralTransactionProposal?) -> SBJStructuralMutationAuthorization
	var mutationEnabled: Bool { usesProspectiveTransactions || (supportsCommit && mutationAuthorization(nil) != .prohibited) }
	func allowsAssignment(_ document: SBJStructuralDocument<Root>) -> Bool {
		mutationEnabled && (usesProspectiveTransactions || document.allowsEditing)
	}
	func permitsMutation(_ method: SBJStructuralSemanticMethod) -> Bool { authorizeMethod(method, .documentMutation) }
	/// The coordinator and these callbacks are confined to the
	/// Schema Actor's MainActor isolation domain. The host retains authority.
	func transaction(options: SBJTraversalOptions) -> SBJStructuralTransaction<Root> {
		let reader = read
		let authorizer = mutationAuthorization
		let writer: SBJStructuralTransactionHost<Root>.Commit? = commit.map { commit in
			{ candidate, expected in try await commit(candidate, expected) }
		}
		return .init(host: .init(read: { reader?() }, commit: writer,
								 authorize: { authorizer($0) }), options: options)
	}
	var supportsCommit: Bool { commit != nil }

	func readDocument() -> SBJStructuralDocument<Root>? { read?() }

	func permitsCalculation(_ method: SBJStructuralSemanticMethod) -> Bool {
		authorizeMethod(method, .calculation)
	}

	public init(
		read: @escaping Read,
		commit: Commit? = nil,
		authorizeMethod: @escaping AuthorizeMethod = { _, _ in false },
		commands: SBJAICommandHandler? = nil,
		mutationAuthorization: @escaping @MainActor (SBJStructuralTransactionProposal?) -> SBJStructuralMutationAuthorization = { _ in .review },
		transactionMode: TransactionMode = .structural
	) {
		self.transactionMode = transactionMode
		self.mutationAuthorization = mutationAuthorization
		schemaType = Root.self
		self.commands = commands
		self.authorizeMethod = authorizeMethod
		self.read = read
		self.commit = commit
	}

	/// Expose compile-time structure without granting access to any instance.
	public init(type: Root.Type) {
		transactionMode = .structural
		schemaType = type
		read = nil
		commit = nil
		mutationAuthorization = { _ in .prohibited }
		authorizeMethod = { _, _ in false }
		commands = nil
	}

	/// A general conversational assistant without an application Information Source.
	public init() where Root == Void {
		transactionMode = .structural
		schemaType = nil
		read = nil
		commit = nil
		mutationAuthorization = { _ in .prohibited }
		authorizeMethod = { _, _ in false }
		commands = nil
	}
}
