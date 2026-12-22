import Foundation
import Observation

//TODO: find a better home, is there a builtin equivelent?

fileprivate final class ObserveCancellation: @unchecked Sendable {
	private let lock = NSLock()
	private var cancelled = false

	func cancel() {
		lock.withLock { cancelled = true }
	}

	var isCancelled: Bool {
		lock.withLock { cancelled }
	}
}

/// Lifetime token for an observation installed by ``observeValue``. Retain it
/// for as long as callbacks are needed; releasing it cancels the observation.
///
/// Cancellation is synchronous: once `cancel()` returns, callbacks scheduled
/// after that point will not be delivered. A callback already executing on the
/// main actor is allowed to finish.
public final class ObserveToken: @unchecked Sendable {
	fileprivate let cancellation = ObserveCancellation()

	public init() {}

	public func cancel() { cancellation.cancel() }

	deinit { cancel() }
}

/// Owns the deliberately non-Sendable observation ingredients. Observation's
/// `onChange` callback is Sendable, so it captures only this explicitly managed
/// box and hops to the main actor before touching the source, key path, or
/// callback.
private final class ObserveValueState<S: AnyObject, C: AnyObject, V>: @unchecked Sendable {
	weak var source: S?
	weak var context: C?
	let requiresContext: Bool
	let path: KeyPath<S, V>
	let cancellation: ObserveCancellation
	let change: @MainActor (S, V, C?) -> Void

	init(
		source: S,
		path: KeyPath<S, V>,
		context: C?,
		cancellation: ObserveCancellation,
		change: @escaping @MainActor (S, V, C?) -> Void
	) {
		self.source = source
		self.path = path
		self.context = context
		self.requiresContext = context != nil
		self.cancellation = cancellation
		self.change = change
	}

	@MainActor
	func push() {
		guard !cancellation.isCancelled, let source else { return }
		guard !requiresContext || context != nil else { return }
		change(source, source[keyPath: path], context)
	}

	func track() {
		guard !cancellation.isCancelled, let source else { return }
		guard !requiresContext || context != nil else { return }

		withObservationTracking {
			_ = source[keyPath: path]
		} onChange: { [self] in
			Task { @MainActor [self] in
				guard !cancellation.isCancelled else { return }
				track()
				push()
			}
		}
	}
}


private final class ObserveNoContext {}

/// Context-free convenience overload. Use the `with:` overload when the
/// observation lifetime should also be tied weakly to a context object. Retain
/// the returned token for the desired observation lifetime. The initial push,
/// if requested, is asynchronous on the main actor.
@discardableResult
public func observeValue<S: AnyObject, V>(
	of source: S?,
	_ path: KeyPath<S, V>,
	initialPush: Bool = true,
	change: @escaping @MainActor (S, V) -> Void
) -> ObserveToken {
	observeValue(
		of: source,
		path,
		with: nil as ObserveNoContext?,
		initialPush: initialPush
	) { source, value, _ in
		change(source, value)
	}
}

/// Observes one Observation-tracked key path and re-arms tracking after each
/// change. The source is held weakly. When a context is supplied it is also held
/// weakly and observation ends when that context is released.
///
/// The value and callback are delivered on the main actor, matching the common
/// UI use case for this helper. Retain the returned token to continue observing;
/// releasing it or calling cancel() stops subsequent delivery. The initial push,
/// if requested, is asynchronous on the main actor.
@discardableResult
public func observeValue<S: AnyObject, C: AnyObject, V>(
	of source: S?,
	_ path: KeyPath<S, V>,
	with context: C? = nil,
	initialPush: Bool = true,
	change: @escaping @MainActor (S, V, C?) -> Void
) -> ObserveToken {
	guard let source else { return ObserveToken() }

	let token = ObserveToken()
	let state = ObserveValueState(
		source: source,
		path: path,
		context: context,
		cancellation: token.cancellation,
		change: change
	)

	if initialPush {
		Task { @MainActor [state] in
			state.track()
			state.push()
		}
	} else {
		state.track()
	}

	return token
}
