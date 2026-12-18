# Public interfaces

## Choose a face

| View | StandardModel initializer | Meaning |
| --- | --- | --- |
| `Standard.StandardView` | `init(standard:range:)` | Full turn with a shared start and end position. The upper value maps to the lower one. |
| `Power.PowerView` | `init(power:control:idle:)` | Solid primary and translucent comparison needles. Inputs from −1 through 1 become percentages. The comparison defaults to the primary. Idle is a fraction from 0 through 1. |
| `Clock.ClockView` | `init(clock:calendar:)` | Snapshot of local time by default. Use `Clock.AnimatedView` for periodic updates. |
| `Scale.ScaleView` | `init(scale:)` | A moving scale for 0 through 300 pounds with kilogram markings. |
| `UpTo11.UpTo11View` | `init(upTo11:)` | Partial arc with separate endpoints from 0 through 11. |

Use a matching initializer for each preset. An incomplete set of readings or tick sequences displays a warning symbol. A structurally complete model can still be inappropriate for a face. The [gallery](../Playgrounds/Gallery.swift) demonstrates composition and the interactive variants.

## Compose a custom dial

```swift
var stamina = StandardModel(value: 8, range: 0...10)
stamina.angles = .degrees(225)...(.degrees(495))
stamina.ticks = [.init(1, ends: .closed)]
stamina.spans = [.init(0...2)]
```

Pass the same model to each layer. Use `Standard.RadialTickView` for marks, `Standard.RadialSpanningView` for intervals and `.radialRotate(stamina.needle())` on a needle. Supply a frame and an accessible description of the reading in the host.

- Supply finite, ordered bounds. The first reading is available as `value` and its fraction as `norm`. Empty arrays receive the lower bound. Indexed and integer-backed enum access require a valid reading index.
- Closed ranges clip to their endpoints. Open-upper maps readings at or above the upper bound to the lower one. Open-lower maps readings at or below the lower bound to the upper one. The opposite side clips. These policies do not preserve overshoot.
- A zero-width range has fraction zero. Inverse mapping clips fractions to 0 through 1. Integer conversion truncates toward zero.
- Ticks start at the lower bound. Open ends suppress only the corresponding endpoint. Filters receive the original zero-based offset. A nonpositive increment stops after evaluating the first candidate. Each sequence examines at most 10,000 candidates per render.
- Spans include both bounds. The last matching span wins. Give meaningful names and units to custom indicators. The built-in power face uses English direction labels.

## Adjust a value

`ScrubView` accepts the current value and a change closure. A positive increment rounds a drag to steps measured from the lower bound. Both track ends remain reachable. Set `minMaxSplit` to pin the color boundary or omit it to follow the thumb. A gradient replaces the split.

`autoCentering` proposes the supplied return value when a drag ends. Keyboard, remote and accessibility adjustments are discrete changes. Supply an explicit reset action if those interactions also need a return position. Set an accessibility label on each instance and use `.disabled(true)` while input is unavailable.

[Architecture](Architecture.md) · [API reference](APIReference.md)
