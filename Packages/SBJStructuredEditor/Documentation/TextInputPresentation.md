# Text input presentation API

`SBJStringPresentationValue` is defined by SBJStructure and contains portable
text input configuration. In SBJUIVocabulary, apply the input policies through
`.sbjTextInput(presentation)` on an existing text control. This modifier does **not**
choose a control type, create a sheet, or apply layout.

- Use `.sbjSingleLineField()` (or its focus-binding overloads) for single-line
  field layout and chrome. The former `.oneLiner()` spelling is removed.
- Use `.sbjMultilineField(isFocused:minHeight:)` for multiline editor chrome.
- Apply `.sbjTextInput(presentation)` to either control when input policies matter.
- `PlaceholderMultilineTextField` accepts an optional `presentation:` value and
  applies it consistently to inline and sheet editors.

The preceding `sbjApplyTextInputPolicies(autocorrection:capitalization:)`
entry point is removed. Editing workflow and focus policy remain owned by
higher-level controls.

## Inline submission

Stock inline text fields in StructuredEditor retain the draft locally while the
user types. A single-line field submits on Return or focus loss; a multiline
field submits on focus loss rather than treating a newline as submission.
An unparseable draft remains local and visibly invalid. A parsed proposal is
consumed once, then goes through the same typed binding in both transaction
modes. The binding decides validation and assignment; a rejection restores
the actual value and marks the field invalid. External observations remain
independent of a pending draft. Stepper, picker, toggle and other explicit
control actions retain their normal interaction. Sheet editors, registered
custom controls and externally implemented unit controls retain their own
submission lifecycle.
