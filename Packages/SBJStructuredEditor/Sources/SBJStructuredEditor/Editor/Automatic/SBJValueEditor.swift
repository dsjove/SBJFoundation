import SBJStructure
import SBJUIVocabulary
#if !os(tvOS) && !os(watchOS)
import Foundation
import SwiftUI

private protocol _SBJOptionalValue {
    @MainActor
    static func _sbjOptionalEditor(
        label: String,
        binding: SBJAnyBinding,
        originalValue: SBJEditorOriginalValue?,
        registry: SBJEditorRegistry,
        textStyle: SBJStringStyle?,
        constraints: SBJConstraintProjection,
        dictionaryKeyGenerator: SBJDictionaryKeyGenerator?,
        integerRange: ClosedRange<Int>?,
        numberRange: ClosedRange<Double>?,
        dateRange: ClosedRange<Date>?,
        colorSupportsAlpha: Bool,
        unitEditor: SBJUnitValueEditorMode,
        unitSystem: MeasurementSystem?,
        collectionInsertable: Bool,
        collectionRemovable: Bool,
        collectionReorderable: Bool,
        collectionItemTitleKey: AnyKeyPath?,
        collectionItemIdentifierKey: String?,
        itemActions: SBJEditorItemActions?,
        focusRequest: SBJEditorFocusRequest?,
        context: SBJEditTraversalContext,
        headerOnly: Bool
    ) -> AnyView
}

private protocol _SBJCollectionValue {
    @MainActor
    static func _sbjCollectionEditor(
        label: String,
        binding: SBJAnyBinding,
        originalValue: SBJEditorOriginalValue?,
        registry: SBJEditorRegistry,
        textStyle: SBJStringStyle?,
        constraints: SBJConstraintProjection,
        dictionaryKeyGenerator: SBJDictionaryKeyGenerator?,
        integerRange: ClosedRange<Int>?,
        numberRange: ClosedRange<Double>?,
        insertable: Bool,
        removable: Bool,
        reorderable: Bool,
        itemTitleKey: AnyKeyPath?,
        itemIdentifierKey: String?,
        itemActions: SBJEditorItemActions?,
        optionalCollectionControl: AnyView?,
        focusRequest: SBJEditorFocusRequest?,
        context: SBJEditTraversalContext,
        headerOnly: Bool
    ) -> AnyView
}

private protocol _SBJOptionalIssueValue {
    @MainActor
    static func _sbjCollectEditorIssues(
        value: Any,
        path: [String],
        registry: SBJEditorRegistry,
        traversalOptions: SBJTraversalOptions,
        collectionItemTitleKey: AnyKeyPath?
    ) -> [SBJEditorCapabilityIssue]
}

private protocol _SBJCollectionIssueValue {
    @MainActor
    static func _sbjCollectEditorIssues(
        value: Any,
        path: [String],
        registry: SBJEditorRegistry,
        traversalOptions: SBJTraversalOptions,
        itemTitleKey: AnyKeyPath?
    ) -> [SBJEditorCapabilityIssue]
}

extension Optional: _SBJOptionalIssueValue {
    @MainActor
    static func _sbjCollectEditorIssues(
        value: Any,
        path: [String],
        registry: SBJEditorRegistry,
        traversalOptions: SBJTraversalOptions,
        collectionItemTitleKey: AnyKeyPath?
    ) -> [SBJEditorCapabilityIssue] {
        guard let optional = value as? Wrapped?, let wrapped = optional else { return [] }
        return SBJValueEditor.collectIssues(
            value: wrapped,
            path: path,
            registry: registry,
            traversalOptions: traversalOptions,
            collectionItemTitleKey: collectionItemTitleKey
        )
    }
}

extension Array: _SBJCollectionIssueValue {
    @MainActor
    static func _sbjCollectEditorIssues(
        value: Any,
        path: [String],
        registry: SBJEditorRegistry,
        traversalOptions: SBJTraversalOptions,
        itemTitleKey: AnyKeyPath?
    ) -> [SBJEditorCapabilityIssue] {
        guard let values = value as? [Element] else { return [] }
        return values.enumerated().flatMap { offset, element in
            let title = SBJCollectionItemIdentification.arrayTitle(
                for: element,
                index: offset,
                itemTitleKey: itemTitleKey
            )
            return SBJValueEditor.collectIssues(
                value: element,
                path: path + [title],
                registry: registry,
                traversalOptions: traversalOptions
            )
        }
    }
}


extension Set: _SBJCollectionIssueValue {
    @MainActor
    static func _sbjCollectEditorIssues(
        value: Any,
        path: [String],
        registry: SBJEditorRegistry,
        traversalOptions: SBJTraversalOptions,
        itemTitleKey: AnyKeyPath?
    ) -> [SBJEditorCapabilityIssue] {
        guard let values = value as? Set<Element> else { return [] }
        return SBJCollectionOrdering.sorted(values).flatMap { element in
            let title = SBJCollectionItemIdentification.title(for: element, itemTitleKey: itemTitleKey)
            return SBJValueEditor.collectIssues(
                value: element,
                path: path + [title],
                registry: registry,
                traversalOptions: traversalOptions
            )
        }
    }
}

extension Dictionary: _SBJCollectionIssueValue {
    @MainActor
    static func _sbjCollectEditorIssues(
        value: Any,
        path: [String],
        registry: SBJEditorRegistry,
        traversalOptions: SBJTraversalOptions,
        itemTitleKey: AnyKeyPath?
    ) -> [SBJEditorCapabilityIssue] {
        guard let values = value as? [Key: Value] else { return [] }
        return SBJCollectionOrdering.sortedEntries(values).flatMap { key, element in
            SBJValueEditor.collectIssues(
                value: element,
                path: path + [SBJCollectionItemIdentification.configuredTitle(for: element, itemTitleKey: itemTitleKey) ?? "[\(String(describing: key))]"],
                registry: registry,
                traversalOptions: traversalOptions
            )
        }
    }
}

extension Optional: _SBJOptionalValue {
    @MainActor
    static func _sbjOptionalEditor(
        label: String,
        binding: SBJAnyBinding,
        originalValue: SBJEditorOriginalValue?,
        registry: SBJEditorRegistry,
        textStyle: SBJStringStyle?,
        constraints: SBJConstraintProjection,
        dictionaryKeyGenerator: SBJDictionaryKeyGenerator?,
        integerRange: ClosedRange<Int>?,
        numberRange: ClosedRange<Double>?,
        dateRange: ClosedRange<Date>?,
        colorSupportsAlpha: Bool,
        unitEditor: SBJUnitValueEditorMode,
        unitSystem: MeasurementSystem?,
        collectionInsertable: Bool,
        collectionRemovable: Bool,
        collectionReorderable: Bool,
        collectionItemTitleKey: AnyKeyPath?,
        collectionItemIdentifierKey: String?,
        itemActions: SBJEditorItemActions?,
        focusRequest: SBJEditorFocusRequest?,
        context: SBJEditTraversalContext,
        headerOnly: Bool
    ) -> AnyView {
        let typed = binding.binding(as: Wrapped?.self)
        return AnyView(
            SBJOptionalEditor(
                label: label,
                value: typed,
                originalValue: originalValue.map { $0.value(as: Wrapped?.self) },
                registry: registry,
                textStyle: textStyle,
                constraints: constraints,
                dictionaryKeyGenerator: dictionaryKeyGenerator,
                integerRange: integerRange,
                numberRange: numberRange,
                dateRange: dateRange,
                colorSupportsAlpha: colorSupportsAlpha,
                unitEditor: unitEditor,
                unitSystem: unitSystem,
                collectionInsertable: collectionInsertable,
                collectionRemovable: collectionRemovable,
                collectionReorderable: collectionReorderable,
                collectionItemTitleKey: collectionItemTitleKey,
                collectionItemIdentifierKey: collectionItemIdentifierKey,
                itemActions: itemActions,
                focusRequest: focusRequest,
                context: context
            )
        )
    }
}

extension Array: _SBJCollectionValue {
    @MainActor
    static func _sbjCollectionEditor(
        label: String,
        binding: SBJAnyBinding,
        originalValue: SBJEditorOriginalValue?,
        registry: SBJEditorRegistry,
        textStyle: SBJStringStyle?,
        constraints: SBJConstraintProjection,
        dictionaryKeyGenerator: SBJDictionaryKeyGenerator?,
        integerRange: ClosedRange<Int>?,
        numberRange: ClosedRange<Double>?,
        insertable: Bool,
        removable: Bool,
        reorderable: Bool,
        itemTitleKey: AnyKeyPath?,
        itemIdentifierKey: String?,
        itemActions: SBJEditorItemActions?,
        optionalCollectionControl: AnyView?,
        focusRequest: SBJEditorFocusRequest?,
        context: SBJEditTraversalContext,
        headerOnly: Bool
    ) -> AnyView {
        let typed = binding.binding(as: [Element].self)
        return AnyView(
            SBJArrayEditor(
                label: label,
                value: typed,
                originalValue: originalValue.map { $0.value(as: [Element].self) },
                registry: registry,
                textStyle: textStyle,
                constraints: constraints,
                integerRange: integerRange,
                numberRange: numberRange,
                insertable: insertable,
                reorderable: reorderable,
                itemTitleKey: itemTitleKey,
                itemIdentifierKey: itemIdentifierKey,
                itemActions: itemActions,
                optionalControl: optionalCollectionControl,
                focusRequest: focusRequest,
                context: context
            )
        )
    }
}


extension Set: _SBJCollectionValue {
    @MainActor
    static func _sbjCollectionEditor(
        label: String,
        binding: SBJAnyBinding,
        originalValue: SBJEditorOriginalValue?,
        registry: SBJEditorRegistry,
        textStyle: SBJStringStyle?,
        constraints: SBJConstraintProjection,
        dictionaryKeyGenerator: SBJDictionaryKeyGenerator?,
        integerRange: ClosedRange<Int>?,
        numberRange: ClosedRange<Double>?,
        insertable: Bool,
        removable: Bool,
        reorderable: Bool,
        itemTitleKey: AnyKeyPath?,
        itemIdentifierKey: String?,
        itemActions: SBJEditorItemActions?,
        optionalCollectionControl: AnyView?,
        focusRequest: SBJEditorFocusRequest?,
        context: SBJEditTraversalContext,
        headerOnly: Bool
    ) -> AnyView {
        let typed = binding.binding(as: Set<Element>.self)
        return AnyView(
            SBJSetEditor(
                insertable: insertable,
                label: label,
                value: typed,
                originalValue: originalValue.map { $0.value(as: Set<Element>.self) },
                registry: registry,
                textStyle: textStyle,
                constraints: constraints,
                integerRange: integerRange,
                numberRange: numberRange,
                itemTitleKey: itemTitleKey,
                itemActions: itemActions,
                optionalControl: optionalCollectionControl,
                focusRequest: focusRequest,
                context: context
            )
        )
    }
}

extension Dictionary: _SBJCollectionValue {
    @MainActor
    static func _sbjCollectionEditor(
        label: String,
        binding: SBJAnyBinding,
        originalValue: SBJEditorOriginalValue?,
        registry: SBJEditorRegistry,
        textStyle: SBJStringStyle?,
        constraints: SBJConstraintProjection,
        dictionaryKeyGenerator: SBJDictionaryKeyGenerator?,
        integerRange: ClosedRange<Int>?,
        numberRange: ClosedRange<Double>?,
        insertable: Bool,
        removable: Bool,
        reorderable: Bool,
        itemTitleKey: AnyKeyPath?,
        itemIdentifierKey: String?,
        itemActions: SBJEditorItemActions?,
        optionalCollectionControl: AnyView?,
        focusRequest: SBJEditorFocusRequest?,
        context: SBJEditTraversalContext,
        headerOnly: Bool
    ) -> AnyView {
        let typed = binding.binding(as: [Key: Value].self)
        return AnyView(
            SBJDictionaryEditor(
                insertable: insertable,
                label: label,
                value: typed,
                originalValue: originalValue.map { $0.value(as: [Key: Value].self) },
                registry: registry,
                textStyle: textStyle,
                constraints: constraints,
                dictionaryKeyGenerator: dictionaryKeyGenerator,
                integerRange: integerRange,
                numberRange: numberRange,
                itemActions: itemActions,
                optionalControl: optionalCollectionControl,
                focusRequest: focusRequest,
                context: context
            )
        )
    }
}

enum SBJValueEditor {
    @MainActor
    static func makeView<Value>(
        label: String,
        value: Binding<Value>,
        originalValue: SBJEditorOriginalValue? = nil,
        registry: SBJEditorRegistry,
        textStyle: SBJStringStyle? = nil,
        stringPresentation: SBJStringPresentationValue? = nil,
        constraints: SBJConstraintProjection = .init(),
        dictionaryKeyGenerator: SBJDictionaryKeyGenerator? = nil,
        textMaximumLength: Int? = nil,
        integerRange: ClosedRange<Int>? = nil,
        numberRange: ClosedRange<Double>? = nil,
        dateRange: ClosedRange<Date>? = nil,
        durationUnits: ClosedRange<DurationUnit>? = nil,
        colorSupportsAlpha: Bool = true,
        unitEditor: SBJUnitValueEditorMode = .editable,
        unitSystem: MeasurementSystem? = nil,
        collectionInsertable: Bool = true,
        collectionRemovable: Bool = true,
        collectionReorderable: Bool = true,
        collectionItemTitleKey: AnyKeyPath? = nil,
        collectionItemIdentifierKey: String? = nil,
        promotedTitlePropertyName: String? = nil,
        promotedTitlePrefix: String? = nil,
        itemActions: SBJEditorItemActions? = nil,
        optionalCollectionControl: AnyView? = nil,
        focusRequest: SBJEditorFocusRequest? = nil,
        labelIsUnknown: Bool = false,
        context: SBJEditTraversalContext = .root,
        headerOnly: Bool = false
    ) -> AnyView {
        var status = context.branch.status
        if constraints.scalarValidationError(for: value.wrappedValue) != nil { status.isInvalid = true }
        let context = context.withBranch(context.branch.withStatus(status))
        let integerRange = constraints.integerRange ?? integerRange
        let numberRange = constraints.numberRange ?? numberRange
        let dateRange = constraints.dateRange ?? dateRange
        let textMaximumLength = constraints.textMaximumLength ?? textMaximumLength
        // Intentional built-in editor composition point. Concrete standard value
        // editors are selected here so the generic traversal/property layers do
        // not depend on them. Application-specific editors belong in the registry.
        if Value.self == FontFamily?.self {
            return wrapLeaf(
                SBJFontFamilyEditor(
                    label: label,
                    value: value.sbjBinding(as: FontFamily?.self),
                    labelIsUnknown: labelIsUnknown,
                    rowStatus: context.branch.status
                ),
                itemActions: itemActions,
                context: context
            )
        }

        if Value.self == FontFamily.self {
            let family = value.sbjBinding(as: FontFamily.self)
            return wrapLeaf(
                SBJFontFamilyEditor(
                    label: label,
                    value: Binding<FontFamily?>(
                        get: { family.wrappedValue },
                        set: { if let selected = $0 { family.wrappedValue = selected } }
                    ),
                    labelIsUnknown: labelIsUnknown,
                    rowStatus: context.branch.status
                ),
                itemActions: itemActions,
                context: context
            )
        }

        if let custom = registry.customEditor(label: label, binding: value) {
            return wrapLeaf(custom, itemActions: itemActions, context: context)
        }

        if Value.self == String.self {
            let binding = value.sbjBinding(as: String.self)
            if let options = constraints.allowedStrings {
                return wrapLeaf(
                    SBJCaseIterableEditor(label: label, value: binding, options: options,
                        labelIsUnknown: labelIsUnknown, rowStatus: context.branch.status,
                        optionTitle: { $0 },
                        optionMatches: { constraints.matchesStringChoice($0, current: $1) }),
                    itemActions: itemActions, context: context
                )
            }
            let presentation = stringPresentation ?? SBJStringPresentationValue(style: textStyle ?? .singleLine)
            switch presentation.style {
            case .singleLine:
                return wrapLeaf(
                    SBJSingleLineTextEditor(label: label, value: binding, maximumLength: textMaximumLength, focusRequest: focusRequest, labelIsUnknown: labelIsUnknown, rowStatus: context.branch.status, presentation: presentation, invalid: !constraints.acceptsString(binding.wrappedValue)),
                    itemActions: itemActions,
                    context: context
                )
            case .multiline:
                return wrapLeaf(
                    SBJMultilineTextEditor(label: label, value: binding, focusRequest: focusRequest, labelIsUnknown: labelIsUnknown, rowStatus: context.branch.status, presentation: presentation, invalid: !constraints.acceptsString(binding.wrappedValue)),
                    itemActions: itemActions,
                    context: context
                )
            case .sheetEdit:
                return wrapLeaf(
                    SBJSheetTextEditor(label: label, value: binding, focusRequest: focusRequest, labelIsUnknown: labelIsUnknown, rowStatus: context.branch.status, presentation: presentation, invalid: !constraints.acceptsString(binding.wrappedValue)),
                    itemActions: itemActions,
                    context: context
                )
            }
        }
        if Value.self == Bool.self {
            let binding = value.sbjBinding(as: Bool.self)
            return wrapLeaf(SBJBooleanEditor(label: label, value: binding, labelIsUnknown: labelIsUnknown, rowStatus: context.branch.status), itemActions: itemActions, context: context)
        }
        if Value.self == Int.self {
            return wrapLeaf(
                SBJIntegerEditor(label: label, value: value.sbjBinding(as: Int.self), range: integerRange, focusRequest: focusRequest, labelIsUnknown: labelIsUnknown, rowStatus: context.branch.status),
                itemActions: itemActions,
                context: context
            )
        }
        if Value.self == Double.self, let durationUnits {
            return wrapLeaf(
                SBJDurationEditor(label: label, value: value.sbjBinding(as: Double.self),
                                  units: durationUnits, focusRequest: focusRequest,
                                  labelIsUnknown: labelIsUnknown, rowStatus: context.branch.status),
                itemActions: itemActions, context: context
            )
        }
        if Value.self == Double.self {
            return wrapLeaf(
                SBJDoubleEditor(label: label, value: value.sbjBinding(as: Double.self), range: numberRange, focusRequest: focusRequest, labelIsUnknown: labelIsUnknown, rowStatus: context.branch.status),
                itemActions: itemActions,
                context: context
            )
        }
        if Value.self == Float.self {
            let double = Binding<Double>(
                get: { Double(value.sbjBinding(as: Float.self).wrappedValue) },
                set: { value.sbjBinding(as: Float.self).wrappedValue = Float($0) }
            )
            return wrapLeaf(SBJDoubleEditor(label: label, value: double, range: numberRange, focusRequest: focusRequest, labelIsUnknown: labelIsUnknown, rowStatus: context.branch.status), itemActions: itemActions, context: context)
        }
        if Value.self == CGFloat.self {
            let double = Binding<Double>(
                get: { Double(value.sbjBinding(as: CGFloat.self).wrappedValue) },
                set: { value.sbjBinding(as: CGFloat.self).wrappedValue = CGFloat($0) }
            )
            return wrapLeaf(SBJDoubleEditor(label: label, value: double, range: numberRange, focusRequest: focusRequest, labelIsUnknown: labelIsUnknown, rowStatus: context.branch.status), itemActions: itemActions, context: context)
        }
        if Value.self == Decimal.self {
            return wrapLeaf(SBJDecimalEditor(label: label, value: value.sbjBinding(as: Decimal.self), range: numberRange, focusRequest: focusRequest, labelIsUnknown: labelIsUnknown, rowStatus: context.branch.status), itemActions: itemActions, context: context)
        }
        if Value.self == Int8.self { return numericTextView(label: label, value: value.sbjBinding(as: Int8.self), itemActions: itemActions, focusRequest: focusRequest, labelIsUnknown: labelIsUnknown, context: context) }
        if Value.self == Int16.self { return numericTextView(label: label, value: value.sbjBinding(as: Int16.self), itemActions: itemActions, focusRequest: focusRequest, labelIsUnknown: labelIsUnknown, context: context) }
        if Value.self == Int32.self { return numericTextView(label: label, value: value.sbjBinding(as: Int32.self), itemActions: itemActions, focusRequest: focusRequest, labelIsUnknown: labelIsUnknown, context: context) }
        if Value.self == Int64.self { return numericTextView(label: label, value: value.sbjBinding(as: Int64.self), itemActions: itemActions, focusRequest: focusRequest, labelIsUnknown: labelIsUnknown, context: context) }
        if Value.self == UInt.self { return numericTextView(label: label, value: value.sbjBinding(as: UInt.self), itemActions: itemActions, focusRequest: focusRequest, labelIsUnknown: labelIsUnknown, context: context) }
        if Value.self == UInt8.self { return numericTextView(label: label, value: value.sbjBinding(as: UInt8.self), itemActions: itemActions, focusRequest: focusRequest, labelIsUnknown: labelIsUnknown, context: context) }
        if Value.self == UInt16.self { return numericTextView(label: label, value: value.sbjBinding(as: UInt16.self), itemActions: itemActions, focusRequest: focusRequest, labelIsUnknown: labelIsUnknown, context: context) }
        if Value.self == UInt32.self { return numericTextView(label: label, value: value.sbjBinding(as: UInt32.self), itemActions: itemActions, focusRequest: focusRequest, labelIsUnknown: labelIsUnknown, context: context) }
        if Value.self == UInt64.self { return numericTextView(label: label, value: value.sbjBinding(as: UInt64.self), itemActions: itemActions, focusRequest: focusRequest, labelIsUnknown: labelIsUnknown, context: context) }
        if Value.self == Date.self {
            return wrapLeaf(SBJDateEditor(label: label, value: value.sbjBinding(as: Date.self), range: dateRange, labelIsUnknown: labelIsUnknown, rowStatus: context.branch.status), itemActions: itemActions, context: context)
        }
        if Value.self == URL.self {
            return wrapLeaf(SBJURLEditor(label: label, value: value.sbjBinding(as: URL.self), focusRequest: focusRequest, labelIsUnknown: labelIsUnknown, rowStatus: context.branch.status), itemActions: itemActions, context: context)
        }
        if Value.self == UUID.self {
            return wrapLeaf(SBJUUIDEditor(label: label, value: value.sbjBinding(as: UUID.self), focusRequest: focusRequest, labelIsUnknown: labelIsUnknown, rowStatus: context.branch.status), itemActions: itemActions, context: context)
        }
        if Value.self == Data.self {
            return wrapLeaf(SBJDataEditor(label: label, value: value.sbjBinding(as: Data.self), focusRequest: focusRequest, labelIsUnknown: labelIsUnknown, rowStatus: context.branch.status), itemActions: itemActions, context: context)
        }
        if Value.self == CodableColor.self {
            return wrapLeaf(SBJColorEditor(label: label, value: value.sbjBinding(as: CodableColor.self), supportsAlpha: colorSupportsAlpha, labelIsUnknown: labelIsUnknown, rowStatus: context.branch.status), itemActions: itemActions, context: context)
        }
        let erased = SBJAnyBinding(value)

        if let unitValue = Value.self as? any _SBJUnitValueEditorValue.Type {
            return wrapLeaf(
                unitValue._sbjMakeUnitValueEditor(
                    label: label,
                    binding: erased,
                    labelIsUnknown: labelIsUnknown,
                    editor: unitEditor,
                    unitSystem: unitSystem,
                    minimum: constraints.unitMinimum
                ),
                itemActions: itemActions,
                context: context
            )
        }

        if let optional = Value.self as? any _SBJOptionalValue.Type {
            return optional._sbjOptionalEditor(
                label: label,
                binding: erased,
                originalValue: originalValue,
                registry: registry,
                textStyle: textStyle,
                constraints: constraints,
                dictionaryKeyGenerator: dictionaryKeyGenerator,
                integerRange: integerRange,
                numberRange: numberRange,
                dateRange: dateRange,
                colorSupportsAlpha: colorSupportsAlpha,
                unitEditor: unitEditor,
                unitSystem: unitSystem,
                collectionInsertable: collectionInsertable,
                collectionRemovable: collectionRemovable,
                collectionReorderable: collectionReorderable,
                collectionItemTitleKey: collectionItemTitleKey,
                collectionItemIdentifierKey: collectionItemIdentifierKey,
                itemActions: itemActions,
                focusRequest: focusRequest,
                context: context,
                headerOnly: headerOnly
            )
        }
        if let collection = Value.self as? any _SBJCollectionValue.Type {
            return collection._sbjCollectionEditor(
                label: label,
                binding: erased,
                originalValue: originalValue,
                registry: registry,
                textStyle: textStyle,
                constraints: constraints,
                dictionaryKeyGenerator: dictionaryKeyGenerator,
                integerRange: integerRange,
                numberRange: numberRange,
                insertable: collectionInsertable,
                removable: collectionRemovable,
                reorderable: collectionReorderable,
                itemTitleKey: collectionItemTitleKey,
                itemIdentifierKey: collectionItemIdentifierKey,
                itemActions: itemActions,
                optionalCollectionControl: optionalCollectionControl,
                focusRequest: focusRequest,
                context: context,
                headerOnly: headerOnly
            )
        }
        if SBJStructuralType.isAtomic(Value.self) {
            return wrapLeaf(
                SBJAtomicValueEditor(label: label, value: value, registry: registry,
                    traversalOptions: context.branch.traversalOptions),
                itemActions: itemActions, context: context
            )
        }
        if let associatedEnum = Value.self as? any SBJStructuredEnum.Type {
            return wrapLeaf(
                associatedEnum._sbjMakeAssociatedEnumEditor(
                    label: label,
                    binding: erased,
                    originalValue: originalValue,
                    registry: registry,
                    focusRequest: focusRequest,
                    labelIsUnknown: labelIsUnknown,
                    context: context,
                    headerOnly: headerOnly
                ),
                itemActions: itemActions,
                context: context
            )
        }
        if let structural = Value.self as? any SBJMutableStructure.Type {
            return structural._sbjStructuralMakeEditor(
                label: label, binding: erased, originalValue: originalValue,
                registry: registry, itemActions: itemActions,
                focusRequest: focusRequest, titleIsUnknown: labelIsUnknown,
                promotedTitlePropertyName: promotedTitlePropertyName,
                promotedTitlePrefix: promotedTitlePrefix,
                context: context, headerOnly: headerOnly
            )
        }
        if let options = sbjCaseIterableOptions(for: Value.self) {
            return wrapLeaf(
                SBJCaseIterableEditor(label: label, value: value, options: options, labelIsUnknown: labelIsUnknown, rowStatus: context.branch.status),
                itemActions: itemActions,
                context: context
            )
        }

        // Unknown values remain visible as unsupported rather than being
        // silently omitted. Applications can register a custom exact-type editor.
        return wrapLeaf(
            SBJUnsupportedEditor(label: label, type: Value.self, value: value.wrappedValue, labelIsUnknown: labelIsUnknown),
            itemActions: itemActions,
            context: context
        )
    }

    @MainActor
    static func collectIssues<Value>(
        value: Value,
        path: [String],
        registry: SBJEditorRegistry,
        traversalOptions: SBJTraversalOptions = .editor,
        collectionItemTitleKey: AnyKeyPath? = nil
    ) -> [SBJEditorCapabilityIssue] {
        if registry.hasCustomEditor(Value.self) { return [] }
        // Built-in font selection is a leaf editor, including its optional system-font form.
        if Value.self == FontFamily?.self || Value.self == FontFamily.self { return [] }
        if Value.self is any SBJTypedEditorValue.Type { return [] }

        if let optional = Value.self as? any _SBJOptionalIssueValue.Type {
            return optional._sbjCollectEditorIssues(
                value: value,
                path: path,
                registry: registry,
                traversalOptions: traversalOptions,
                collectionItemTitleKey: collectionItemTitleKey
            )
        }
        if let collection = Value.self as? any _SBJCollectionIssueValue.Type {
            return collection._sbjCollectEditorIssues(
                value: value,
                path: path,
                registry: registry,
                traversalOptions: traversalOptions,
                itemTitleKey: collectionItemTitleKey
            )
        }
        if let associatedEnum = Value.self as? any SBJStructuredEnum.Type {
            return associatedEnum._sbjCollectAssociatedEnumIssues(value: value, path: path, registry: registry, traversalOptions: traversalOptions)
        }
        if let structural = Value.self as? any SBJMutableStructure.Type {
            return structural._sbjStructuralCollectIssues(value: value, path: path, registry: registry, traversalOptions: traversalOptions)
        }
        if sbjCaseIterableOptions(for: Value.self) != nil { return [] }

        return [
            SBJEditorCapabilityIssue(
                path: path.joined(separator: " • "),
                typeName: String(describing: Value.self),
                valueDescription: SBJValueDescription.describe(value)
            )
        ]
    }

    @MainActor
    private static func numericTextView<T: LosslessStringConvertible & FixedWidthInteger>(
        label: String,
        value: Binding<T>,
        itemActions: SBJEditorItemActions?,
        focusRequest: SBJEditorFocusRequest?,
        labelIsUnknown: Bool,
        context: SBJEditTraversalContext
    ) -> AnyView {
        wrapLeaf(
            SBJLosslessNumericEditor(label: label, value: value, focusRequest: focusRequest, labelIsUnknown: labelIsUnknown, rowStatus: context.branch.status),
            itemActions: itemActions,
            context: context
        )
    }

    @MainActor
    private static func wrapLeaf<Content: View>(_ view: Content, itemActions: SBJEditorItemActions?, context: SBJEditTraversalContext) -> AnyView {
        AnyView(
            SBJEditorRow(
                context: context,
                trailingActions: itemActions?.trailingView,
                infoAction: itemActions?.infoLaneView
            ) {
                view
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        )
    }


}
#endif
