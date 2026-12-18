# Architecture

## From a reading to a dial

A screen supplies a snapshot of one or more values. A `GaugeModel` maps each reading to a fraction of its range. A `RadialModel` maps that fraction to an angle. A `SpanningModel` can add intervals for zones such as a reserve. `StandardModel` implements both using Double values.

A preset assembles that model with a SwiftUI view. For a custom face, `Standard.GeometryView` centers layers in a square. Tick sequences choose positions, the tick builder supplies marks, and needles rotate around the center. The same geometry drives the rim, spans and indicator layout. The caller controls animation, especially when the reading crosses the join on a full circle.

## From input back to the screen

`ScrubView` converts a position into a bounded proposal and calls the supplied closure. The next input value comes from the screen. A screen can accept the proposal, reject it or show a pending value alongside a separate reading. Keep validation, asynchronous work and device rate limits with the owner. A return value on drag release is an input event and carries no guarantee of hardware delivery.

SwiftUI views and indicator builders run on the main actor. Model calculations use ordinary value types. Sequence filters may capture state, so keep models with their owner and pass numeric readings across isolation boundaries.

## Dependencies

[SBJLocalization](../../SBJLocalization/README.md) provides inclusive clamping. Endpoint conventions and radial placement are specific to gauges. SwiftUI handles composition and the package resource bundle supplies named colors. The gallery imports the library as a consumer. A device application can select a transport and a gauge independently.

[Public interfaces](PublicInterfaces.md) · [Source index](APIReference.md)
