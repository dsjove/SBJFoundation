# Accessibility and interaction

## System accessibility appearances

The generated editor treats system accessibility appearance preferences as part of its presentation contract, not as application-specific polish. Its chrome uses semantic system colors and preserves meaning independently of color.

- **Increase Contrast** strengthens borders, focus rings, hierarchy cues, and validation outlines.
- **Differentiate Without Color** adds a non-color selection cue to the editor's Changed/Empty filters; row state already uses distinct pencil and dashed-rectangle symbols rather than color alone.
- **Reduce Transparency** removes translucent validation/header fills where they are not necessary and relies on opaque outlines and structural cues instead. Focus shadows are suppressed.
- **Light and Dark appearance** use semantic foreground/background styles rather than fixed RGB presentation colors.
- Color filters should not erase meaning because changed, empty, invalid, disclosure, and selection states have shape/symbol/border cues in addition to color.

The Recipe previews include variants for increased contrast, Differentiate Without Color, Reduce Transparency, and dark increased-contrast appearance so these behaviors can be checked while the structural example remains the same.


### Keyboard, focus, and accessibility navigation

The generated editor uses native SwiftUI controls so Full Keyboard Access, Tab/Shift-Tab traversal, menus, toggles, text fields, and buttons retain platform behavior. SBJStructuredEditor adds structural semantics around those controls:

- The interactive field control owns the property's accessibility label; the separate visual label is hidden from VoiceOver to avoid duplicate stops.
- Changed, no-content, and invalid state are folded into the control's spoken label when present.
- Plain disclosure headers are one semantic accessibility target with an Expanded/Collapsed value. The decorative disclosure glyph is hidden from VoiceOver in that case; promoted editable headers keep the disclosure control separately accessible.
- Collection remove and reorder actions have explicit labels and action hints.
- Stable `SBJEditorItemIdentifier` values continue to drive SwiftUI item identity while `SBJEditorIndexPath` represents current position, so reordering preserves the logical view/control identity whenever SwiftUI can preserve focus.
- Programmatic focus after creating optional values or collection elements continues to use `SBJEditorFocusRequest`; normal keyboard focus remains owned by the native control.

Menu-backed scalar editors use one compact presentation: the selected value followed by a small up/down chevron. This keeps prototype editors dense while preserving an explicit menu affordance and native keyboard/menu behavior.

Use macOS/iPadOS Full Keyboard Access, VoiceOver, Switch Control, and Accessibility Inspector as behavioral tests; these cannot be fully simulated by static SwiftUI previews.
