# Testing SBJGauge

Use the Swift 6.4 toolchain and an Apple SDK. Run the SBJGauge scheme in Xcode or run `swift test` from this package on macOS with SBJLocalization alongside it. The [shared plan](../../../Testing.xctestplan) selects SBJGaugeTests.

The [regression suite](../Tests/SBJGaugeTests/SBJGaugeTests.swift) exercises range conversion, mutation, angle mapping, clock hands, power intervals, overlapping spans, filtered and fractional ticks, stride limits and scrub proposals. These calculations require no radio, account or network.

## UI acceptance

1. Build the library on macOS, Mac Catalyst, iOS, watchOS, tvOS and visionOS. Open the [gallery](../Playgrounds/Gallery.swift) on macOS in Debug. Check light and dark appearances for missing colors and resize the custom dial.
2. Move the scrub thumb through zero. The solid needle follows input while the comparison stays at 50 percent. Verify both stops, disabled input and a configured return position on release.
3. Check arrow keys on macOS and left and right remote input on tvOS. Check VoiceOver with a screen-specific label and verify the announced value changes. Verify focus can leave the control.
4. Check the clock at noon, 12:30 and midnight. Shrink a circular label, then enlarge it and change its text. Clipped characters should reappear. Check a partial dial at both extremes.
5. Pass a single-reading model to the power view. Confirm that a warning replaces the dial. Restore the power preset and verify both needles.

[Foundation testing strategy](../../../Documentation/Testing.md)
