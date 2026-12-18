# SBJGauge

Build SwiftUI instruments with an explicit numeric range, a choice of tick marks and one or more needles. Use `ScrubView` to let someone adjust a value while the owning screen decides how to handle each change.

Use SwiftUI’s `Gauge` or `Slider` for a conventional reading or single-track adjustment. Choose SBJGauge when a dial needs multiple readings, colored intervals, custom tick content, a split track or a return position.

## Getting started

Add the `SBJGauge` product from [this package](Package.swift) and import its module. The [Foundation umbrella](../../README.md) includes the library. The only direct package dependency is [SBJLocalization](../SBJLocalization/README.md).

```swift
import SwiftUI
import SBJGauge

struct LevelControl: View {
	@State private var level = 4.0

	var body: some View {
		VStack {
			UpTo11.UpTo11View(.init(upTo11: level))
				.frame(width: 180, height: 180)
			ScrubView(value: level, range: 0...11, increment: 1) { level = $0 }
				.frame(height: 44)
				.accessibilityLabel("Level")
		}
	}
}
```

Open the [gallery](Playgrounds/Gallery.swift) in the macOS Debug playground target to explore the presets and build a partial dial from individual components.

| Standard | Power | Clock | Scale | Up to 11 |
| --- | --- | --- | --- | --- |
| ![Standard dial](Images/Sample-Default.png) | ![Two power readings](Images/Sample-Power.png) | ![Analog clock](Images/Sample-Clock.png) | ![Dual-unit scale](Images/Sample-Scale.png) | ![Numbered knob](Images/Sample-UpTo11.png) |

## Documentation

- [Domain problem](Documentation/DomainProblem.md) explains the cost of inconsistent displays.
- [Architecture](Documentation/Architecture.md) traces value ownership and rendering.
- [Public interfaces](Documentation/PublicInterfaces.md) explains ranges, input and composition.
- [API reference](Documentation/APIReference.md) links declarations to source.
- [Testing](Documentation/Testing.md) covers automated and visual checks.
- [License](LICENSE)
