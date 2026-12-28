import SBJLocalization
import SBJStructure
import SBJUIVocabulary
#if !os(tvOS) && !os(watchOS)
import SwiftUI

/// Describes compound descendants without constructing any SwiftUI views.
/// The flat editor projection consumes these descriptors without nested views.
@MainActor
protocol SBJEditorTraversableValue {
	static func sbjTraversalChildren(
		of value: Any,
		context: SBJEditTraversalContext,
		itemTitleKey: AnyKeyPath?,
		identityKeyPath: AnyKeyPath?,
		elementPresentation: SBJFieldPresentationValue?
	) -> [SBJEditorTraversalNode]
}

@MainActor
protocol SBJEditorBoundTraversableValue {
	static func sbjBoundTraversalChildren(
		binding: SBJAnyBinding,
		originalValue: Any?,
		context: SBJEditTraversalContext,
		registry: SBJEditorRegistry,
		itemTitleKey: AnyKeyPath?,
		identityKeyPath: AnyKeyPath?,
		elementPresentation: SBJFieldPresentationValue?,
		dictionaryPresentation: SBJDictionaryPresentationValue?,
		constraints: SBJConstraintProjection,
		reorderable: Bool,
		removable: Bool,
		insertable: Bool
	) -> [SBJEditorTraversalNode]
}

@MainActor
enum SBJEditorValueTraversal {
	static func rootNodes<Value: SBJStructuralMutationNode>(
		binding: Binding<Value>,
		originalValue: Value?,
		registry: SBJEditorRegistry,
		context: SBJEditTraversalContext
	) -> [SBJEditorTraversalNode] {
		if let structural = Value.self as? any SBJMutableStructure.Type,
		   !SBJStructuralType.valueCapabilities(of: Value.self, options: context.branch.traversalOptions).hasValue {
			return structural._sbjStructuralBoundNodes(binding: SBJAnyBinding(binding), originalValue: originalValue,
														registry: registry, context: context)
		}
		// An enum root needs its own selector, including when its active case has no payload.
		return [boundNode(named: String(describing: Value.self), binding: binding, originalValue: originalValue,
						  context: context.withBranch(context.branch.withDisclosureMode(isLeaf(Value.self, override: context.branch.atomicityOverride) ? .closed : .alwaysOpen)), registry: registry)]
	}

	static func isCompound(_ type: Any.Type) -> Bool {
		type is any SBJMutableStructure.Type || type is any SBJEditorTraversableValue.Type ||
			type is any SBJStructuredEnum.Type
	}

	static func isLeaf(_ type: Any.Type, override: Bool? = nil) -> Bool {
		if SBJStructuralType.valueCapabilities(of: type, atomicOverride: override).hasValue { return true }
		if override != false, type is any SBJTypedEditorValue.Type { return true }
		if case .optional(let wrapped)? = SBJStructuralType.container(of: type) {
			return isLeaf(wrapped, override: override)
		}
		return false
	}

	/// Does assignment provide a control on this occurrence itself, rather
	/// than merely letting us navigate to its child fields?
	static func hasOwnControl(
		_ type: Any.Type,
		registry: SBJEditorRegistry,
		atomicityOverride: Bool?,
		collectionOperations: Bool
	) -> Bool {
		if isLeaf(type, override: atomicityOverride) || registry.hasCustomEditor(type)
			|| type is any SBJStructuredEnum.Type { return true }
		if let container = SBJStructuralType.container(of: type) {
			if case .optional = container { return true }
			return collectionOperations
		}
		return false
	}

	/// Structural capability controls traversal; control selection remains a
	/// separate presentation decision. The row can therefore be both.
	static func hasChildren(_ type: Any.Type, options: SBJTraversalOptions) -> Bool {
		isCompound(type) && SBJStructuralType.valueCapabilities(of: type, options: options).hasChildren
	}

	static func children<Value>(
		of value: Value,
		context: SBJEditTraversalContext,
		itemTitleKey: AnyKeyPath? = nil,
		identityKeyPath: AnyKeyPath? = nil,
		elementPresentation: SBJFieldPresentationValue? = nil
	) -> [SBJEditorTraversalNode] {
		guard hasChildren(Value.self, options: context.branch.traversalOptions) else { return [] }
		if let associated = Value.self as? any SBJStructuredEnum.Type {
			return associated._sbjAssociatedTraversalNodes(value: value, context: context)
		}
		if let structural = Value.self as? any SBJMutableStructure.Type {
			return structural._sbjStructuralTraversalNodes(value: value, context: context)
		}
		if let compound = Value.self as? any SBJEditorTraversableValue.Type {
			return compound.sbjTraversalChildren(of: value, context: context, itemTitleKey: itemTitleKey, identityKeyPath: identityKeyPath, elementPresentation: elementPresentation)
		}
		return []
	}

	static func boundChildren<Value>(
		of binding: Binding<Value>,
		originalValue: Value? = nil,
		context: SBJEditTraversalContext,
		registry: SBJEditorRegistry,
		itemTitleKey: AnyKeyPath? = nil,
		identityKeyPath: AnyKeyPath? = nil,
		elementPresentation: SBJFieldPresentationValue? = nil,
		dictionaryPresentation: SBJDictionaryPresentationValue? = nil,
		constraints: SBJConstraintProjection = .init(),
		reorderable: Bool = true,
		removable: Bool = true,
		insertable: Bool = true
	) -> [SBJEditorTraversalNode] {
		guard hasChildren(Value.self, options: context.branch.traversalOptions) else { return [] }
		if let associated = Value.self as? any SBJStructuredEnum.Type {
			return associated._sbjBoundAssociatedTraversalNodes(
				binding: SBJAnyBinding(binding), originalValue: originalValue, registry: registry, context: context
			)
		}
		if let structural = Value.self as? any SBJMutableStructure.Type {
			return structural._sbjStructuralBoundNodes(binding: SBJAnyBinding(binding), originalValue: originalValue, registry: registry, context: context)
		}
		if let compound = Value.self as? any SBJEditorBoundTraversableValue.Type {
			return compound.sbjBoundTraversalChildren(
				binding: SBJAnyBinding(binding), originalValue: originalValue, context: context,
				registry: registry, itemTitleKey: itemTitleKey,
				identityKeyPath: identityKeyPath, elementPresentation: elementPresentation, dictionaryPresentation: dictionaryPresentation, constraints: constraints, reorderable: reorderable, removable: removable, insertable: insertable
			)
		}
		return []
	}

	static func memberLabel<Value>(
		_ value: Value,
		fallback: String,
		itemTitleKey: AnyKeyPath?
	) -> String {
		// The canonical title was already derived by SBJStructure. Only
		// suppress the visible label of a genuinely unnamed scalar member.
		if SBJCollectionItemIdentification.configuredTitle(for: value, itemTitleKey: itemTitleKey) != nil
			|| SBJCollectionItemIdentification.declaredName(for: value) != nil {
			return fallback
		}
		return isLeaf(Value.self) ? "" : fallback
	}

	static func boundNode<Value>(
		named name: String,
		title: String? = nil,
		binding: Binding<Value>,
		originalValue: Value? = nil,
		context: SBJEditTraversalContext,
		registry: SBJEditorRegistry,
		itemActions: SBJEditorItemActions? = nil,
		constraints: SBJConstraintProjection = .init()
	) -> SBJEditorTraversalNode {
		let hasChildren = Self.hasChildren(Value.self, options: context.branch.traversalOptions)
		var branch = context.branch
		branch.componentDisclosure = hasChildren && (isLeaf(Value.self, override: branch.atomicityOverride) || registry.hasCustomEditor(Value.self) || branch.readOnlyInspection)
		let writable = branch.canReplaceValue
		let overlay = SBJEditorProjectedProperty.projection(
			label: name, binding: binding, registry: registry, context: context,
			writable: writable, itemActions: itemActions)
		let hasControl = (overlay?.canAssign ?? (writable && hasOwnControl(
			Value.self, registry: registry, atomicityOverride: branch.atomicityOverride,
			collectionOperations: true))) || itemActions?.hasActions == true
		return SBJEditorTraversalNode(
			context: context.withBranch(branch), name: name, title: title,
			isDisclosure: hasChildren,
			valueCapabilities: SBJStructuralType.valueCapabilities(of: Value.self,
				atomicOverride: branch.atomicityOverride, options: branch.traversalOptions),
			hasEditorControl: hasControl,
			render: { renderedContext in

				return AnyView(SBJEditField(assignment: .init(binding: binding, writable: writable)) { value, failure in
					let branch = renderedContext.branch.withStatus(renderedContext.branch.status.includingAssignmentFailure(failure))
					return SBJValueEditor.makeView(
						label: name, value: value,
						originalValue: originalValue.map { SBJEditorOriginalValue($0) }, registry: registry,
						constraints: constraints, itemActions: itemActions, context: renderedContext.withBranch(branch), headerOnly: true
					)
				})
			},
			// Reuse the same content check as the recursive collection editors.
			// Changed-only comparison still needs the original collection value;
			// keeping entries included avoids incorrectly hiding edited rows.
			isIncluded: { criteria in
				criteria.includes(
					isChanged: context.branch.liveAccess == nil && (originalValue.map { !SBJStructuralCompare.equals(binding.wrappedValue, $0) } ?? true),
					containsEmptyContent: {
						if let observation = SBJEditorProjectedProperty.observation(binding.wrappedValue, override: context.branch.atomicityOverride) {
							return SBJEditorProjectedProperty.value(observation).map { !SBJContentCheck.hasContent($0) } ?? true
						}
						return SBJContentCheck.containsEmptyContent(binding.wrappedValue, treatingAsLeaf: { registry.hasCustomEditor($0) })
					}(),
					matchesSearch: { query in
						let value: Any
						if let observation = SBJEditorProjectedProperty.observation(binding.wrappedValue, override: context.branch.atomicityOverride) {
							value = SBJEditorProjectedProperty.value(observation) as Any
						} else {
							value = binding.wrappedValue
						}
						return SBJEditorSearchMatcher.matchesOccurrence(label: title ?? name, value: value, query: query,
													   traversalOptions: context.branch.traversalOptions)
					}
				)
			},
			children: { projectedContext in
				boundChildren(of: binding, originalValue: originalValue, context: projectedContext, registry: registry, constraints: constraints)
			}
		)
	}

	static func node<Value>(
		named name: String,
		title: String? = nil,
		value: Value,
		context: SBJEditTraversalContext
	) -> SBJEditorTraversalNode {
		SBJEditorTraversalNode(
			context: context,
			name: name,
			title: title,
			isDisclosure: hasChildren(Value.self, options: context.branch.traversalOptions),
			valueCapabilities: SBJStructuralType.valueCapabilities(of: Value.self,
				atomicOverride: context.branch.atomicityOverride, options: context.branch.traversalOptions),
			children: { projectedContext in
				children(of: value, context: projectedContext)
			}
		)
	}
}

extension Optional: SBJEditorTraversableValue {
	static func sbjTraversalChildren(
		of value: Any,
		context: SBJEditTraversalContext,
		itemTitleKey: AnyKeyPath?,
		identityKeyPath: AnyKeyPath?,
		elementPresentation: SBJFieldPresentationValue?
	) -> [SBJEditorTraversalNode] {
		guard let optional = value as? Wrapped?, let wrapped = optional else { return [] }
		// An optional's wrapped value is rendered at the optional's own depth
		// in the recursive editor. Its descendants retain their normal paths.
		return SBJEditorValueTraversal.children(of: wrapped, context: context, itemTitleKey: itemTitleKey, identityKeyPath: identityKeyPath, elementPresentation: elementPresentation)
	}
}

extension Array: SBJEditorTraversableValue {
	static func sbjTraversalChildren(
		of value: Any,
		context: SBJEditTraversalContext,
		itemTitleKey: AnyKeyPath?,
		identityKeyPath: AnyKeyPath?,
		elementPresentation: SBJFieldPresentationValue?
	) -> [SBJEditorTraversalNode] {
		guard let elements = value as? [Element] else { return [] }
		return SBJCollectionTraversal.array(
			elements, itemTitleKey: itemTitleKey, identityKeyPath: identityKeyPath
		).compactMap { item in
			guard elementPresentation?.isExcluded(from: .editor) != true else { return nil }
			let rowTitle = item.title
			let childContext = context.collectionChild(
				identifier: item.identifier, location: item.location, title: rowTitle
			).withBranch(context.branch.child.withAtomicityOverride(elementPresentation?.atomic).withDisclosureMode(elementPresentation?.autoExpand == true ? .autoOpen : .closed))
			return SBJEditorValueTraversal.node(named: SBJEditorValueTraversal.memberLabel(item.value, fallback: rowTitle, itemTitleKey: itemTitleKey), title: rowTitle, value: item.value, context: childContext)
		}
	}
}

extension Set: SBJEditorTraversableValue {
	static func sbjTraversalChildren(
		of value: Any,
		context: SBJEditTraversalContext,
		itemTitleKey: AnyKeyPath?,
		identityKeyPath: AnyKeyPath?,
		elementPresentation: SBJFieldPresentationValue?
	) -> [SBJEditorTraversalNode] {
		guard let values = value as? Set<Element> else { return [] }
		return SBJCollectionTraversal.set(values, itemTitleKey: itemTitleKey).compactMap { item in
			guard elementPresentation?.isExcluded(from: .editor) != true else { return nil }
			let element = item.value
			let title = item.title
			let childContext = context.collectionChild(
				identifier: item.identifier, location: item.location, title: title
			).withBranch(context.branch.child.withAtomicityOverride(elementPresentation?.atomic).withDisclosureMode(elementPresentation?.autoExpand == true ? .autoOpen : .closed))
			return SBJEditorValueTraversal.node(named: SBJEditorValueTraversal.memberLabel(element, fallback: title, itemTitleKey: itemTitleKey), title: title, value: element, context: childContext)
		}
	}
}

extension Dictionary: SBJEditorTraversableValue {
	static func sbjTraversalChildren(
		of value: Any,
		context: SBJEditTraversalContext,
		itemTitleKey: AnyKeyPath?,
		identityKeyPath: AnyKeyPath?,
		elementPresentation: SBJFieldPresentationValue?
	) -> [SBJEditorTraversalNode] {
		guard let values = value as? [Key: Value] else { return [] }
		return SBJCollectionTraversal.dictionary(values, itemTitleKey: itemTitleKey).map { item in
			let title = item.title
			let element = item.value.value
			let childContext = context.collectionChild(
				identifier: item.identifier, location: item.location, title: title
			)
			return SBJEditorValueTraversal.node(named: SBJCollectionItemIdentification.configuredTitle(for: element, itemTitleKey: itemTitleKey) ?? String(describing: item.value.key), value: element, context: childContext)
		}
	}
}

// The closures below retain the parent binding, never a copy of the model.
// A lazy row therefore resolves the current value when instantiated.
extension Optional: SBJEditorBoundTraversableValue {
	static func sbjBoundTraversalChildren(
		binding: SBJAnyBinding,
		originalValue: Any?,
		context: SBJEditTraversalContext,
		registry: SBJEditorRegistry,
		itemTitleKey: AnyKeyPath?,
		identityKeyPath: AnyKeyPath?,
		elementPresentation: SBJFieldPresentationValue?,
		dictionaryPresentation: SBJDictionaryPresentationValue?,
		constraints: SBJConstraintProjection,
		reorderable: Bool,
		removable: Bool,
		insertable: Bool
	) -> [SBJEditorTraversalNode] {
		let parent = binding.binding(as: Optional<Wrapped>.self)
		guard let capturedWrappedValue = parent.wrappedValue else { return [] }
		let child = Binding<Wrapped>(
			// A deferred row may outlive an optional being cleared. Return
			// its last-known value without force-unwrapping an absent model.
			get: { parent.wrappedValue ?? capturedWrappedValue },
			set: { parent.wrappedValue = $0 }
		)
		return SBJEditorValueTraversal.boundChildren(
			of: child, originalValue: (originalValue as? Wrapped?) ?? nil, context: context, registry: registry,
			itemTitleKey: itemTitleKey, identityKeyPath: identityKeyPath, elementPresentation: elementPresentation, dictionaryPresentation: dictionaryPresentation, constraints: constraints, reorderable: reorderable, removable: removable, insertable: insertable
		)
	}
}

extension Array: SBJEditorBoundTraversableValue {
	static func sbjBoundTraversalChildren(
		binding: SBJAnyBinding,
		originalValue: Any?,
		context: SBJEditTraversalContext,
		registry: SBJEditorRegistry,
		itemTitleKey: AnyKeyPath?,
		identityKeyPath: AnyKeyPath?,
		elementPresentation: SBJFieldPresentationValue?,
		dictionaryPresentation: SBJDictionaryPresentationValue?,
		constraints: SBJConstraintProjection,
		reorderable: Bool,
		removable: Bool,
		insertable: Bool
	) -> [SBJEditorTraversalNode] {
		let parent = binding.binding(as: [Element].self)
		let snapshot = parent.wrappedValue
		return SBJCollectionTraversal.array(
			snapshot, itemTitleKey: itemTitleKey, identityKeyPath: identityKeyPath
		).compactMap { item in
			guard elementPresentation?.isExcluded(from: .editor) != true else { return nil }
			let element = item.value
			guard let index = item.index else { preconditionFailure("Array traversal entries always have an index") }
			let title = item.title
			let childContext = context.collectionChild(
				identifier: item.identifier, location: item.location, title: title
			).withBranch(context.branch.child.withAtomicityOverride(elementPresentation?.atomic).withDisclosureMode(elementPresentation?.autoExpand == true ? .autoOpen : .closed))
			// A configured item identifier denotes logical identity, not the
			// position occupied when this descriptor was created. Resolve its
			// current index on each access so moves and insertions cannot
			// redirect edits to an unrelated item.
			let resolvedIndex: () -> Int? = {
				SBJCollectionTraversal.currentIndex(
					of: item, in: parent.wrappedValue,
					identityKeyPath: identityKeyPath
				)
			}
			let elementBinding = Binding<Element>(
				get: {
					guard let currentIndex = resolvedIndex() else { return element }
					return parent.wrappedValue[currentIndex]
				},
				set: { newValue in
					guard let currentIndex = resolvedIndex() else { return }
					var values = parent.wrappedValue
					guard values.indices.contains(currentIndex) else { return }
					values[currentIndex] = newValue
					parent.wrappedValue = values
				}
			)
			let originalElements = originalValue as? [Element]
			let originalElement: Element? = {
				guard let originalElements else { return nil }
				if let identityKeyPath {
					guard let identifier = SBJCollectionItemIdentification.stableIdentifier(
						for: element, identityKeyPath: identityKeyPath
					), SBJCollectionItemIdentification.uniqueIndex(
						in: snapshot, identifier: identifier, identityKeyPath: identityKeyPath
					) != nil else { return nil }
					guard let originalIndex = SBJCollectionItemIdentification.uniqueIndex(
						in: originalElements, identifier: identifier, identityKeyPath: identityKeyPath
					) else { return nil }
					return originalElements[originalIndex]
				}
				return originalElements.indices.contains(index) ? originalElements[index] : nil
			}()
			// Actions use the live parent binding, never the captured snapshot.
			// An identifier-bearing row resolves its current position after moves.
			// Positional rows intentionally follow their index.
			let actions = SBJArrayElementActions.make(
				parent: parent, index: index, count: snapshot.count,
				canReorder: context.branch.canReplaceValue && reorderable && context.branch.searchCriteria.isEmpty,
				canRemove: context.branch.canReplaceValue && removable,
				resolvedIndex: resolvedIndex
			)
			return SBJEditorValueTraversal.boundNode(
				named: SBJEditorValueTraversal.memberLabel(element, fallback: title, itemTitleKey: itemTitleKey), title: title, binding: elementBinding, originalValue: originalElement,
				context: childContext, registry: registry, itemActions: actions,
				constraints: constraints.collectionElement
			)
		}
	}
}

// Set members are edited as drafts and committed atomically. Exposing a direct
// element Binding would silently bypass collision detection and Apply semantics.
// Set entries remain independently renderable so draft editing and
// collision validation are preserved.
extension Set: SBJEditorBoundTraversableValue {
	static func sbjBoundTraversalChildren(
		binding: SBJAnyBinding,
		originalValue: Any?,
		context: SBJEditTraversalContext,
		registry: SBJEditorRegistry,
		itemTitleKey: AnyKeyPath?,
		identityKeyPath: AnyKeyPath?,
		elementPresentation: SBJFieldPresentationValue?,
		dictionaryPresentation: SBJDictionaryPresentationValue?,
		constraints: SBJConstraintProjection,
		reorderable: Bool,
		removable: Bool,
		insertable: Bool
	) -> [SBJEditorTraversalNode] {
		let parent = binding.binding(as: Set<Element>.self)
		return SBJCollectionTraversal.set(parent.wrappedValue, itemTitleKey: itemTitleKey).compactMap { item in
			guard elementPresentation?.isExcluded(from: .editor) != true else { return nil }
			let element = item.value
			let title = item.title
			let label = SBJEditorValueTraversal.memberLabel(element, fallback: title, itemTitleKey: itemTitleKey)
			let childContext = context.collectionChild(
				identifier: item.identifier, location: item.location, title: title
			).withBranch(context.branch.child.withAtomicityOverride(elementPresentation?.atomic).withDisclosureMode(elementPresentation?.autoExpand == true ? .autoOpen : .closed))
			if !context.branch.canReplaceValue {
				return SBJEditorValueTraversal.boundNode(
					named: label, title: title, binding: Binding.constant(element), context: childContext, registry: registry
				)
			}
			return SBJEditorTraversalNode(
				context: childContext, name: label, title: title,
				render: { renderedContext in
					AnyView(SBJSetEntryEditor(
						element: element,
						originalElement: (originalValue as? Set<Element>)?.contains(element) == true ? element : nil,
						title: title,
						fieldLabel: label,
						registry: registry,
						context: renderedContext,
						configuration: .init(constraints: constraints.collectionElement),
						replace: { old, replacement in
							var values = parent.wrappedValue
							let replaced = values.sbjReplace(old, with: replacement)
							if replaced { parent.wrappedValue = values }
							return replaced
						},
						remove: removable ? {
							var values = parent.wrappedValue
							values.remove(element)
							parent.wrappedValue = values
						} : nil
					))
				},
					isIncluded: { criteria in
					criteria.includes(
						isChanged: (originalValue as? Set<Element>)?.contains(element) != true,
						containsEmptyContent: SBJContentCheck.containsEmptyContent(
							element,
							treatingAsLeaf: { registry.hasCustomEditor($0) }
						),
						matchesSearch: { query in
							SBJEditorSearchMatcher.matches(label: title, value: element, query: query,
														   traversalOptions: context.branch.traversalOptions)
						}
					)
				}
			)
		}
	}
}

extension Dictionary: SBJEditorBoundTraversableValue {
	static func sbjBoundTraversalChildren(
		binding: SBJAnyBinding,
		originalValue: Any?,
		context: SBJEditTraversalContext,
		registry: SBJEditorRegistry,
		itemTitleKey: AnyKeyPath?,
		identityKeyPath: AnyKeyPath?,
		elementPresentation: SBJFieldPresentationValue?,
		dictionaryPresentation: SBJDictionaryPresentationValue?,
		constraints: SBJConstraintProjection,
		reorderable: Bool,
		removable: Bool,
		insertable: Bool
	) -> [SBJEditorTraversalNode] {
		let parent = binding.binding(as: [Key: Value].self)
		return SBJCollectionTraversal.dictionary(parent.wrappedValue, itemTitleKey: itemTitleKey).flatMap { item -> [SBJEditorTraversalNode] in
			guard dictionaryPresentation?.value?.isExcluded(from: .editor) != true else { return [] }
			let key = item.value.key
			let title = dictionaryPresentation?.key?.isExcluded(from: .editor) == true
				? (SBJCollectionItemIdentification.configuredTitle(for: item.value.value, itemTitleKey: itemTitleKey) ?? "Value")
				: item.title
			let entryValue = item.value.value
			let valueLabel = SBJCollectionItemIdentification.configuredTitle(for: entryValue, itemTitleKey: itemTitleKey)
				?? (dictionaryPresentation?.key?.isExcluded(from: .editor) == true
					? (SBJEditorValueTraversal.isLeaf(Value.self) ? "" : "Value")
					: String(describing: key))
			let childContext = context.collectionChild(
				identifier: item.identifier, location: item.location, title: title
			).withBranch(context.branch.child.withAtomicityOverride(dictionaryPresentation?.value?.atomic ?? elementPresentation?.atomic).withDisclosureMode(dictionaryPresentation?.value?.autoExpand == true ? .autoOpen : .closed))
			let valueBinding = Binding<Value>(
				get: { parent.wrappedValue[key] ?? entryValue },
				set: { newValue in
					var values = parent.wrappedValue
					guard values.keys.contains(key) else { return }
					values[key] = newValue
					parent.wrappedValue = values
				}
			)
			let actions: SBJEditorItemActions? = context.branch.canReplaceValue && removable ? SBJEditorItemActions(
				remove: {
					var values = parent.wrappedValue
					values.removeValue(forKey: key)
					parent.wrappedValue = values
				},
				moveUp: nil, moveDown: nil
			) : nil
			let valueNode = SBJEditorValueTraversal.boundNode(
				named: valueLabel, binding: valueBinding,
				originalValue: (originalValue as? [Key: Value])?[key],
				context: childContext, registry: registry, itemActions: actions,
				constraints: constraints.dictionaryValue
			)
			return [valueNode]
		}
	}
}
#endif
