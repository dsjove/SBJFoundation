#if !os(tvOS) && !os(watchOS)
import SwiftUI

/// Local text input, independent of the model and transaction strategy.
/// A valid proposal is consumed before assignment, so Return followed by
/// loss of focus cannot dispatch the same command twice.
@MainActor
struct SBJEditorTextDraft {
	private(set) var text: String
	private(set) var isPending = false

	init(formatted: String) {
		text = formatted
	}

	mutating func edit(_ text: String) {
		guard text != self.text else { return }
		self.text = text
		isPending = true
	}

	mutating func takeProposal<Value>(parse: @MainActor (String) -> Value?) -> Value? {
		guard isPending, let proposal = parse(text) else { return nil }
		isPending = false
		return proposal
	}

	mutating func synchronize(_ formatted: String) {
		guard !isPending else { return }
		text = formatted
	}

	mutating func reset(to formatted: String) {
		text = formatted
		isPending = false
	}
}

/// The common focus/submission lifecycle for inline text controls. Parsing
/// never writes. The provided binding is the single assignment boundary.
@MainActor
struct SBJEditorDraftField<Value, Content: View>: View {
	@Binding private var value: Value
	private let isFocused: FocusState<Bool>.Binding
	private let parse: @MainActor (String) -> Value?
	private let format: @MainActor (Value) -> String
	private let submitOnReturn: Bool
	private let content: @MainActor (Binding<String>, Value?) -> Content
	@State private var draft: SBJEditorTextDraft

	init(
		value: Binding<Value>,
		isFocused: FocusState<Bool>.Binding,
		parse: @escaping @MainActor (String) -> Value?,
		format: @escaping @MainActor (Value) -> String,
		submitOnReturn: Bool = true,
		@ViewBuilder content: @escaping @MainActor (Binding<String>, Value?) -> Content
	) {
		self._value = value
		self.isFocused = isFocused
		self.parse = parse
		self.format = format
		self.submitOnReturn = submitOnReturn
		self.content = content
		self._draft = State(initialValue: SBJEditorTextDraft(formatted: format(value.wrappedValue)))
	}

	var body: some View {
		content(Binding(
			get: { @MainActor in draft.text },
			set: { @MainActor text in draft.edit(text) }
		), parse(draft.text))
		.onSubmit {
			if submitOnReturn { commit() }
		}
		.onChange(of: isFocused.wrappedValue) { _, focused in
			if !focused {
				commit()
				draft.synchronize(format(value))
			}
		}
		.onChange(of: format(value)) { _, formatted in
			if !isFocused.wrappedValue { draft.synchronize(formatted) }
		}
	}

	private func commit() {
		guard let proposed = draft.takeProposal(parse: parse) else { return }
		value = proposed
		// The assignment boundary may normalize or reject the proposal.
		// Reflect the actual model value, never invent a successful write.
		draft.reset(to: format(value))
	}
}
#endif
