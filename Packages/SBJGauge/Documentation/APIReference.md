# API reference

This source index covers explicit public declarations, protocol requirements and members of public extensions. Follow each link for attributes, constraints and implementation. Swift synthesizes additional members.

## [Clock/ClockAnimatedView.swift](../Sources/SBJGauge/Clock/ClockAnimatedView.swift)

- `public extension Clock` ([source](../Sources/SBJGauge/Clock/ClockAnimatedView.swift#L10))
- `struct AnimatedView: View` ([source](../Sources/SBJGauge/Clock/ClockAnimatedView.swift#L12))
- `public init() {}` ([source](../Sources/SBJGauge/Clock/ClockAnimatedView.swift#L13))
- `public var body: some View` ([source](../Sources/SBJGauge/Clock/ClockAnimatedView.swift#L15))

## [Clock/ClockRimView.swift](../Sources/SBJGauge/Clock/ClockRimView.swift)

- `public extension Clock` ([source](../Sources/SBJGauge/Clock/ClockRimView.swift#L10))
- `struct RimView: View` ([source](../Sources/SBJGauge/Clock/ClockRimView.swift#L12))
- `public init(geom: GeometryProxy, color: Color = .sbjGauge("Clock/Rim"))` ([source](../Sources/SBJGauge/Clock/ClockRimView.swift#L16))
- `public var body: some View` ([source](../Sources/SBJGauge/Clock/ClockRimView.swift#L24))

## [Clock/ClockSecondsHandView.swift](../Sources/SBJGauge/Clock/ClockSecondsHandView.swift)

- `public extension Clock` ([source](../Sources/SBJGauge/Clock/ClockSecondsHandView.swift#L10))
- `struct SecondsHandView: View` ([source](../Sources/SBJGauge/Clock/ClockSecondsHandView.swift#L12))
- `public init(geom: GeometryProxy, radius: Double = 0.9, width: Double = 0.01, knob: Double = 0.05, color: Color = .sbjGauge("Clock/SecondsHand"))` ([source](../Sources/SBJGauge/Clock/ClockSecondsHandView.swift#L19))
- `public var body: some View` ([source](../Sources/SBJGauge/Clock/ClockSecondsHandView.swift#L33))

## [Clock/ClockView.swift](../Sources/SBJGauge/Clock/ClockView.swift)

- `public enum Clock` ([source](../Sources/SBJGauge/Clock/ClockView.swift#L10))
- `public struct ClockView: View` ([source](../Sources/SBJGauge/Clock/ClockView.swift#L19))
- `public init(_ model: StandardModel = .init(clock: Date()))` ([source](../Sources/SBJGauge/Clock/ClockView.swift#L22))
- `public var body: some View` ([source](../Sources/SBJGauge/Clock/ClockView.swift#L26))
- `public extension StandardModel` ([source](../Sources/SBJGauge/Clock/ClockView.swift#L75))
- `init(clock date: Date, calendar: Calendar = .current)` ([source](../Sources/SBJGauge/Clock/ClockView.swift#L76))

## [Colors/Colors.swift](../Sources/SBJGauge/Colors/Colors.swift)

- `public enum Colors` ([source](../Sources/SBJGauge/Colors/Colors.swift#L10))
- `public struct ColorsView: View` ([source](../Sources/SBJGauge/Colors/Colors.swift#L12))
- `public init() { }` ([source](../Sources/SBJGauge/Colors/Colors.swift#L13))
- `public var body: some View` ([source](../Sources/SBJGauge/Colors/Colors.swift#L15))
- `public static let palette: [Color] = [` ([source](../Sources/SBJGauge/Colors/Colors.swift#L50))

## [Model/GaugeModel.swift](../Sources/SBJGauge/Model/GaugeModel.swift)

- `public protocol GaugeValue: Comparable` ([source](../Sources/SBJGauge/Model/GaugeModel.swift#L11))
- `init(double: Double)` ([source](../Sources/SBJGauge/Model/GaugeModel.swift#L12))
- `var toDouble: Double` ([source](../Sources/SBJGauge/Model/GaugeModel.swift#L13))
- `public init(double: Double)` ([source](../Sources/SBJGauge/Model/GaugeModel.swift#L17))
- `public var toDouble: Double` ([source](../Sources/SBJGauge/Model/GaugeModel.swift#L18))
- `public init(double: Double)` ([source](../Sources/SBJGauge/Model/GaugeModel.swift#L22))
- `public var toDouble: Double { Double(self) }` ([source](../Sources/SBJGauge/Model/GaugeModel.swift#L28))
- `public enum ClampStyle: Sendable` ([source](../Sources/SBJGauge/Model/GaugeModel.swift#L31))
- `case closed` ([source](../Sources/SBJGauge/Model/GaugeModel.swift#L32))
- `case cycleOpenUpper` ([source](../Sources/SBJGauge/Model/GaugeModel.swift#L33))
- `case cycleOpenLower` ([source](../Sources/SBJGauge/Model/GaugeModel.swift#L34))
- `public protocol GaugeModel` ([source](../Sources/SBJGauge/Model/GaugeModel.swift#L37))
- `associatedtype Value: GaugeValue & Strideable = Double` ([source](../Sources/SBJGauge/Model/GaugeModel.swift#L38))
- `public extension GaugeModel` ([source](../Sources/SBJGauge/Model/GaugeModel.swift#L46))
- `var clampStyle: ClampStyle { .closed }` ([source](../Sources/SBJGauge/Model/GaugeModel.swift#L47))
- `public extension ClosedRange where Bound: GaugeValue` ([source](../Sources/SBJGauge/Model/GaugeModel.swift#L80))
- `func clamp(_ value : Bound, _ style: ClampStyle = .closed) -> Bound` ([source](../Sources/SBJGauge/Model/GaugeModel.swift#L81))

## [Model/RadialModel.swift](../Sources/SBJGauge/Model/RadialModel.swift)

- `public protocol RadialModel: GaugeModel` ([source](../Sources/SBJGauge/Model/RadialModel.swift#L10))
- `var angles: ClosedRange<Angle>` ([source](../Sources/SBJGauge/Model/RadialModel.swift#L11))
- `public init(double: Double)` ([source](../Sources/SBJGauge/Model/RadialModel.swift#L15))
- `public var toDouble: Double` ([source](../Sources/SBJGauge/Model/RadialModel.swift#L16))
- `public struct Needle<Value>` ([source](../Sources/SBJGauge/Model/RadialModel.swift#L19))
- `public let value: Value` ([source](../Sources/SBJGauge/Model/RadialModel.swift#L20))
- `public let angle: Angle` ([source](../Sources/SBJGauge/Model/RadialModel.swift#L21))
- `public init(_ value: Value, _ angle: Angle)` ([source](../Sources/SBJGauge/Model/RadialModel.swift#L23))
- `public extension RadialModel` ([source](../Sources/SBJGauge/Model/RadialModel.swift#L29))
- `var angles: ClosedRange<Angle> { .degrees(0) ... .degrees(360) }` ([source](../Sources/SBJGauge/Model/RadialModel.swift#L30))

## [Model/SpanningModel.swift](../Sources/SBJGauge/Model/SpanningModel.swift)

- `public struct Span<Value : GaugeValue>` ([source](../Sources/SBJGauge/Model/SpanningModel.swift#L11))
- `public let range: ClosedRange<Value>` ([source](../Sources/SBJGauge/Model/SpanningModel.swift#L12))
- `public init(_ range: ClosedRange<Value>)` ([source](../Sources/SBJGauge/Model/SpanningModel.swift#L14))
- `public func contains(_ value: Value) -> Bool` ([source](../Sources/SBJGauge/Model/SpanningModel.swift#L18))
- `public protocol SpanningModel: GaugeModel` ([source](../Sources/SBJGauge/Model/SpanningModel.swift#L23))
- `var spans: [Span<Value>] ` ([source](../Sources/SBJGauge/Model/SpanningModel.swift#L24))
- `public extension SpanningModel` ([source](../Sources/SBJGauge/Model/SpanningModel.swift#L27))
- `subscript<Name: RawRepresentable>(span index: Name) -> Span<Value> where Name.RawValue == Int` ([source](../Sources/SBJGauge/Model/SpanningModel.swift#L28))
- `public struct SpanArc<Value : GaugeValue>` ([source](../Sources/SBJGauge/Model/SpanningModel.swift#L43))
- `public let idx: Int` ([source](../Sources/SBJGauge/Model/SpanningModel.swift#L44))
- `public let count: Int` ([source](../Sources/SBJGauge/Model/SpanningModel.swift#L45))
- `public let range: ClosedRange<Value>` ([source](../Sources/SBJGauge/Model/SpanningModel.swift#L46))
- `public let angles: ClosedRange<Angle>` ([source](../Sources/SBJGauge/Model/SpanningModel.swift#L47))
- `public init(_ idx: Int, _ count: Int, _ range: ClosedRange<Value>, _ angles: ClosedRange<Angle>)` ([source](../Sources/SBJGauge/Model/SpanningModel.swift#L49))
- `public extension SpanningModel where Self: RadialModel` ([source](../Sources/SBJGauge/Model/SpanningModel.swift#L62))
- `func spanArcs() -> [SpanArc<Value>]` ([source](../Sources/SBJGauge/Model/SpanningModel.swift#L63))

## [Model/TickSequence.swift](../Sources/SBJGauge/Model/TickSequence.swift)

- `public struct TickSequence<Value: GaugeValue & Strideable>` ([source](../Sources/SBJGauge/Model/TickSequence.swift#L11))
- `public let increment: Value.Stride` ([source](../Sources/SBJGauge/Model/TickSequence.swift#L12))
- `public let ends: ClampStyle` ([source](../Sources/SBJGauge/Model/TickSequence.swift#L13))
- `public let filter: (Value, Int) -> Bool` ([source](../Sources/SBJGauge/Model/TickSequence.swift#L14))
- `public init(_ increment: Value.Stride, ends: ClampStyle = .cycleOpenUpper, filter: @escaping (Value, Int) -> Bool = { _, _ in true })` ([source](../Sources/SBJGauge/Model/TickSequence.swift#L16))
- `public struct TickNotch<Value>` ([source](../Sources/SBJGauge/Model/TickSequence.swift#L58))
- `public let idx: Int` ([source](../Sources/SBJGauge/Model/TickSequence.swift#L59))
- `public let count: Int` ([source](../Sources/SBJGauge/Model/TickSequence.swift#L60))
- `public let value: Value` ([source](../Sources/SBJGauge/Model/TickSequence.swift#L61))
- `public let angle: Angle` ([source](../Sources/SBJGauge/Model/TickSequence.swift#L62))
- `public init(_ idx: Int, _ count: Int, _ value: Value, _ angle: Angle)` ([source](../Sources/SBJGauge/Model/TickSequence.swift#L64))
- `public extension RadialModel` ([source](../Sources/SBJGauge/Model/TickSequence.swift#L77))
- `func tickNotches(_ tick: TickSequence<Value>) -> [TickNotch<Value>]` ([source](../Sources/SBJGauge/Model/TickSequence.swift#L78))

## [Power/PowerBackgroundView.swift](../Sources/SBJGauge/Power/PowerBackgroundView.swift)

- `public struct BackgroundView: View` ([source](../Sources/SBJGauge/Power/PowerBackgroundView.swift#L12))
- `public init(geom: GeometryProxy, color: Color = .sbjGauge("Power/Background"))` ([source](../Sources/SBJGauge/Power/PowerBackgroundView.swift#L16))
- `public var body: some View` ([source](../Sources/SBJGauge/Power/PowerBackgroundView.swift#L24))

## [Power/PowerNeedleView.swift](../Sources/SBJGauge/Power/PowerNeedleView.swift)

- `public struct NeedleView: View` ([source](../Sources/SBJGauge/Power/PowerNeedleView.swift#L12))
- `public init(geom: GeometryProxy, radius: Double = 0.660, width: Double = 0.055, color1: Color = .sbjGauge("Power/Needle1"), color2: Color = .sbjGauge("Power/Needle2"), alpha: Double = 1.0)` ([source](../Sources/SBJGauge/Power/PowerNeedleView.swift#L19))
- `public var body: some View` ([source](../Sources/SBJGauge/Power/PowerNeedleView.swift#L34))

## [Power/PowerScrewView.swift](../Sources/SBJGauge/Power/PowerScrewView.swift)

- `public struct ScrewView: View` ([source](../Sources/SBJGauge/Power/PowerScrewView.swift#L12))
- `public init(geom: GeometryProxy, outerRadius: Double = 0.120, innerRadius: Double = 0.060, outerColor: Color = .sbjGauge("Power/ScrewOuter"), innerColor: Color = .sbjGauge("Power/ScrewInner"))` ([source](../Sources/SBJGauge/Power/PowerScrewView.swift#L19))
- `public var body: some View` ([source](../Sources/SBJGauge/Power/PowerScrewView.swift#L33))

## [Power/PowerView.swift](../Sources/SBJGauge/Power/PowerView.swift)

- `public enum Power` ([source](../Sources/SBJGauge/Power/PowerView.swift#L10))
- `public static func defaultIndicators(model: StandardModel, width: Double) -> some View` ([source](../Sources/SBJGauge/Power/PowerView.swift#L18))
- `public struct PowerView<Indicators: View>: View` ([source](../Sources/SBJGauge/Power/PowerView.swift#L26))
- `public init(_ model: StandardModel = .init(power: 0.000, idle: 0.25), @ViewBuilder indicators: @escaping @MainActor (StandardModel, Double) -> Indicators = Power.defaultIndicators)` ([source](../Sources/SBJGauge/Power/PowerView.swift#L30))
- `public var body: some View` ([source](../Sources/SBJGauge/Power/PowerView.swift#L38))
- `public extension StandardModel` ([source](../Sources/SBJGauge/Power/PowerView.swift#L104))
- `init(power value: Double, control: Double? = nil, idle: Double = 0.0)` ([source](../Sources/SBJGauge/Power/PowerView.swift#L105))

## [Resources.swift](../Sources/SBJGauge/Resources.swift)

- `public enum Resources` ([source](../Sources/SBJGauge/Resources.swift#L3))
- `public static let bundle = Bundle.module` ([source](../Sources/SBJGauge/Resources.swift#L4))

## [Scale/ScaleInteractiveView.swift](../Sources/SBJGauge/Scale/ScaleInteractiveView.swift)

- `public extension Scale` ([source](../Sources/SBJGauge/Scale/ScaleInteractiveView.swift#L10))
- `struct InteractiveView: View` ([source](../Sources/SBJGauge/Scale/ScaleInteractiveView.swift#L12))
- `public init()` ([source](../Sources/SBJGauge/Scale/ScaleInteractiveView.swift#L15))
- `public var body: some View` ([source](../Sources/SBJGauge/Scale/ScaleInteractiveView.swift#L19))

## [Scale/ScaleView.swift](../Sources/SBJGauge/Scale/ScaleView.swift)

- `public enum Scale` ([source](../Sources/SBJGauge/Scale/ScaleView.swift#L10))
- `public struct ScaleView: View` ([source](../Sources/SBJGauge/Scale/ScaleView.swift#L12))
- `public init(_ model: StandardModel = .init(scale: 0))` ([source](../Sources/SBJGauge/Scale/ScaleView.swift#L15))
- `public var body: some View` ([source](../Sources/SBJGauge/Scale/ScaleView.swift#L19))
- `public extension StandardModel` ([source](../Sources/SBJGauge/Scale/ScaleView.swift#L83))
- `init(scale value: Double)` ([source](../Sources/SBJGauge/Scale/ScaleView.swift#L84))

## [Standard/BackgroundView.swift](../Sources/SBJGauge/Standard/BackgroundView.swift)

- `public extension Standard` ([source](../Sources/SBJGauge/Standard/BackgroundView.swift#L10))
- `struct BackgroundView: View` ([source](../Sources/SBJGauge/Standard/BackgroundView.swift#L12))
- `public init(geom: GeometryProxy, width: Double = 1.0, color: Color = .sbjGauge("Standard/Background"))` ([source](../Sources/SBJGauge/Standard/BackgroundView.swift#L17))
- `public var body: some View` ([source](../Sources/SBJGauge/Standard/BackgroundView.swift#L27))

## [Standard/GeometryView.swift](../Sources/SBJGauge/Standard/GeometryView.swift)

- `public extension Standard` ([source](../Sources/SBJGauge/Standard/GeometryView.swift#L12))
- `struct GeometryView<Content: View>: View` ([source](../Sources/SBJGauge/Standard/GeometryView.swift#L19))
- `public init(@ViewBuilder _ content: @escaping (GeometryProxy) -> Content)` ([source](../Sources/SBJGauge/Standard/GeometryView.swift#L22))
- `public var body: some View` ([source](../Sources/SBJGauge/Standard/GeometryView.swift#L26))

## [Standard/IndicatorLayout.swift](../Sources/SBJGauge/Standard/IndicatorLayout.swift)

- `public extension Standard` ([source](../Sources/SBJGauge/Standard/IndicatorLayout.swift#L10))
- `struct IndicatorLayout: Layout` ([source](../Sources/SBJGauge/Standard/IndicatorLayout.swift#L14))
- `public let radius: Double` ([source](../Sources/SBJGauge/Standard/IndicatorLayout.swift#L15))
- `public init(radius: Double)` ([source](../Sources/SBJGauge/Standard/IndicatorLayout.swift#L17))
- `public func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) -> CGSize` ([source](../Sources/SBJGauge/Standard/IndicatorLayout.swift#L21))
- `public func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Void)` ([source](../Sources/SBJGauge/Standard/IndicatorLayout.swift#L29))
- `public static let defaultValue: Int = 1` ([source](../Sources/SBJGauge/Standard/IndicatorLayout.swift#L105))
- `public extension View` ([source](../Sources/SBJGauge/Standard/IndicatorLayout.swift#L109))
- `func indicatorRank(_ value: Int) -> some View` ([source](../Sources/SBJGauge/Standard/IndicatorLayout.swift#L110))

## [Standard/NeedleView.swift](../Sources/SBJGauge/Standard/NeedleView.swift)

- `public extension Standard` ([source](../Sources/SBJGauge/Standard/NeedleView.swift#L10))
- `struct NeedleView: View` ([source](../Sources/SBJGauge/Standard/NeedleView.swift#L12))
- `public init(geom: GeometryProxy, radius: Double = 0.7, width: Double = 0.025, color: Color = .sbjGauge("Standard/Needle"), alpha: Double = 1.0)` ([source](../Sources/SBJGauge/Standard/NeedleView.swift#L18))
- `public var body: some View` ([source](../Sources/SBJGauge/Standard/NeedleView.swift#L31))

## [Standard/RadialIndicatorsView.swift](../Sources/SBJGauge/Standard/RadialIndicatorsView.swift)

- `public static func defaultIndicator(label: String, width: Double, color: Color = .sbjGauge("Standard/Indicator")) -> some View` ([source](../Sources/SBJGauge/Standard/RadialIndicatorsView.swift#L13))
- `public static func defaultIndicators<Model: GaugeModel>(model: Model, width: Double)  -> some View where Model.Value == Double` ([source](../Sources/SBJGauge/Standard/RadialIndicatorsView.swift#L32))
- `public struct RadialIndicatorsView<Model, Content: View>: View` ([source](../Sources/SBJGauge/Standard/RadialIndicatorsView.swift#L37))
- `public init(geom: GeometryProxy, model: Model, radius: Double = 0.175, width: Double = 0.185, @ViewBuilder content: @escaping @MainActor (Model, Double) -> Content)` ([source](../Sources/SBJGauge/Standard/RadialIndicatorsView.swift#L45))
- `public var body: some View` ([source](../Sources/SBJGauge/Standard/RadialIndicatorsView.swift#L59))

## [Standard/RadialRotateModifier.swift](../Sources/SBJGauge/Standard/RadialRotateModifier.swift)

- `public struct RadialRotateModifier<Value>: ViewModifier` ([source](../Sources/SBJGauge/Standard/RadialRotateModifier.swift#L12))
- `public init(needle: Needle<Value>, clockwise: Bool = true)` ([source](../Sources/SBJGauge/Standard/RadialRotateModifier.swift#L16))
- `public func body(content: Content) -> some View` ([source](../Sources/SBJGauge/Standard/RadialRotateModifier.swift#L21))
- `public extension View` ([source](../Sources/SBJGauge/Standard/RadialRotateModifier.swift#L30))
- `func radialRotate<Value>(_ needle: Needle<Value>, clockwise: Bool = true) -> some View` ([source](../Sources/SBJGauge/Standard/RadialRotateModifier.swift#L31))

## [Standard/RadialSpanningView.swift](../Sources/SBJGauge/Standard/RadialSpanningView.swift)

- `public struct RadialSpanningView<Model: RadialModel & SpanningModel, Content: View>: View` ([source](../Sources/SBJGauge/Standard/RadialSpanningView.swift#L12))
- `public init(geom: GeometryProxy, model: Model, @ViewBuilder content: @escaping (SpanArc<Model.Value>) -> Content)` ([source](../Sources/SBJGauge/Standard/RadialSpanningView.swift#L18))
- `public var body: some View` ([source](../Sources/SBJGauge/Standard/RadialSpanningView.swift#L28))

## [Standard/RadialTickView.swift](../Sources/SBJGauge/Standard/RadialTickView.swift)

- `public struct RadialTickView<Model: RadialModel, Content: View>: View` ([source](../Sources/SBJGauge/Standard/RadialTickView.swift#L12))
- `public init(_ geom: GeometryProxy, _ model: Model, clockwise: Bool = true, _ tick: TickSequence<Model.Value>, radius: Double = 0.95, @ViewBuilder _ content: @escaping (TickNotch<Model.Value>) -> Content)` ([source](../Sources/SBJGauge/Standard/RadialTickView.swift#L21))
- `public var body: some View` ([source](../Sources/SBJGauge/Standard/RadialTickView.swift#L38))

## [Standard/RimView.swift](../Sources/SBJGauge/Standard/RimView.swift)

- `public struct RimView: View` ([source](../Sources/SBJGauge/Standard/RimView.swift#L12))
- `public init(geom: GeometryProxy, radius: Double = 1.0, offset: Double = 0.0, length: Double = 0.03, color: Color = .sbjGauge("Standard/Rim"))` ([source](../Sources/SBJGauge/Standard/RimView.swift#L18))
- `public var body: some View` ([source](../Sources/SBJGauge/Standard/RimView.swift#L31))

## [Standard/SpanView.swift](../Sources/SBJGauge/Standard/SpanView.swift)

- `public struct SpanView: View` ([source](../Sources/SBJGauge/Standard/SpanView.swift#L12))
- `public init(geom: GeometryProxy, label: String?, angles: ClosedRange<Angle>, radius: CGFloat = 0.97, width: Double = 0.07, color: Color = .sbjGauge("Standard/SpanBackground"), textColor: Color = .sbjGauge("Standard/SpanLabel"))` ([source](../Sources/SBJGauge/Standard/SpanView.swift#L21))
- `public var body: some View` ([source](../Sources/SBJGauge/Standard/SpanView.swift#L39))

## [Standard/StandardModel.swift](../Sources/SBJGauge/Standard/StandardModel.swift)

- `public struct StandardModel: RadialModel & SpanningModel` ([source](../Sources/SBJGauge/Standard/StandardModel.swift#L10))
- `public init(value: Value, range: ClosedRange<Value>, clampStyle: ClampStyle = .closed)` ([source](../Sources/SBJGauge/Standard/StandardModel.swift#L12))
- `public init(values: [Value], range: ClosedRange<Value>, clampStyle: ClampStyle = .closed)` ([source](../Sources/SBJGauge/Standard/StandardModel.swift#L22))
- `public var range: ClosedRange<Value>` ([source](../Sources/SBJGauge/Standard/StandardModel.swift#L32))
- `public var clampStyle: ClampStyle` ([source](../Sources/SBJGauge/Standard/StandardModel.swift#L35))
- `public var values: [Value]` ([source](../Sources/SBJGauge/Standard/StandardModel.swift#L44))
- `public var angles: ClosedRange<Angle> = .degrees(0) ... .degrees(360)` ([source](../Sources/SBJGauge/Standard/StandardModel.swift#L50))
- `public var ticks: [TickSequence<Value>] = [.init(1.0)]` ([source](../Sources/SBJGauge/Standard/StandardModel.swift#L51))
- `public var spans: [Span<Value>] = []` ([source](../Sources/SBJGauge/Standard/StandardModel.swift#L52))

## [Standard/StandardView.swift](../Sources/SBJGauge/Standard/StandardView.swift)

- `public enum Standard` ([source](../Sources/SBJGauge/Standard/StandardView.swift#L10))
- `public struct StandardView : View` ([source](../Sources/SBJGauge/Standard/StandardView.swift#L12))
- `public init(_ model: StandardModel = .init(standard: 0))` ([source](../Sources/SBJGauge/Standard/StandardView.swift#L15))
- `public var body: some View` ([source](../Sources/SBJGauge/Standard/StandardView.swift#L19))
- `public extension StandardModel` ([source](../Sources/SBJGauge/Standard/StandardView.swift#L47))
- `init(standard value: Double, range: ClosedRange<Double> = 0 ... 10)` ([source](../Sources/SBJGauge/Standard/StandardView.swift#L48))

## [Standard/TickLineView.swift](../Sources/SBJGauge/Standard/TickLineView.swift)

- `public struct TickLineView: View` ([source](../Sources/SBJGauge/Standard/TickLineView.swift#L12))
- `public init(geom: GeometryProxy, width: Double = 0.008, length: Double = 0.1, offset: Double = 0.0, color: Color = .sbjGauge("Standard/Tick"))` ([source](../Sources/SBJGauge/Standard/TickLineView.swift#L19))
- `public var body: some View` ([source](../Sources/SBJGauge/Standard/TickLineView.swift#L33))

## [Standard/TickTextView.swift](../Sources/SBJGauge/Standard/TickTextView.swift)

- `public struct TickTextView: View` ([source](../Sources/SBJGauge/Standard/TickTextView.swift#L12))
- `public init(geom: GeometryProxy, text: String, length: Double = 0.1, offset: Double = 0.0, color: Color = .sbjGauge("Standard/Tick"))` ([source](../Sources/SBJGauge/Standard/TickTextView.swift#L19))
- `public var body: some View` ([source](../Sources/SBJGauge/Standard/TickTextView.swift#L33))

## [UpTo11/UpTo11InteractiveView.swift](../Sources/SBJGauge/UpTo11/UpTo11InteractiveView.swift)

- `public extension UpTo11` ([source](../Sources/SBJGauge/UpTo11/UpTo11InteractiveView.swift#L10))
- `struct InteractiveView: View` ([source](../Sources/SBJGauge/UpTo11/UpTo11InteractiveView.swift#L12))
- `public init()` ([source](../Sources/SBJGauge/UpTo11/UpTo11InteractiveView.swift#L16))
- `public var body: some View` ([source](../Sources/SBJGauge/UpTo11/UpTo11InteractiveView.swift#L20))

## [UpTo11/UpTo11Knob.swift](../Sources/SBJGauge/UpTo11/UpTo11Knob.swift)

- `public extension UpTo11` ([source](../Sources/SBJGauge/UpTo11/UpTo11Knob.swift#L10))
- `struct KnobView: View` ([source](../Sources/SBJGauge/UpTo11/UpTo11Knob.swift#L12))
- `public init(geom: GeometryProxy, width: Double = 0.45, color1: Color = .black, color2: Color = .white)` ([source](../Sources/SBJGauge/UpTo11/UpTo11Knob.swift#L18))
- `public var body: some View` ([source](../Sources/SBJGauge/UpTo11/UpTo11Knob.swift#L30))

## [UpTo11/UpTo11Shine.swift](../Sources/SBJGauge/UpTo11/UpTo11Shine.swift)

- `public extension UpTo11` ([source](../Sources/SBJGauge/UpTo11/UpTo11Shine.swift#L10))
- `struct ShineView: View` ([source](../Sources/SBJGauge/UpTo11/UpTo11Shine.swift#L12))
- `public init(geom: GeometryProxy, width: Double = 0.45, color: Color = .gray)` ([source](../Sources/SBJGauge/UpTo11/UpTo11Shine.swift#L17))
- `public var body: some View` ([source](../Sources/SBJGauge/UpTo11/UpTo11Shine.swift#L27))

## [UpTo11/UpTo11View.swift](../Sources/SBJGauge/UpTo11/UpTo11View.swift)

- `public enum UpTo11` ([source](../Sources/SBJGauge/UpTo11/UpTo11View.swift#L10))
- `public struct UpTo11View: View` ([source](../Sources/SBJGauge/UpTo11/UpTo11View.swift#L12))
- `public init(_ model: StandardModel = .init(upTo11: 11))` ([source](../Sources/SBJGauge/UpTo11/UpTo11View.swift#L15))
- `public var body: some View` ([source](../Sources/SBJGauge/UpTo11/UpTo11View.swift#L19))
- `public extension StandardModel` ([source](../Sources/SBJGauge/UpTo11/UpTo11View.swift#L51))
- `init(upTo11 value: Double)` ([source](../Sources/SBJGauge/UpTo11/UpTo11View.swift#L52))

## [Views/CheckerboardView.swift](../Sources/SBJGauge/Views/CheckerboardView.swift)

- `public struct CheckerboardView: View` ([source](../Sources/SBJGauge/Views/CheckerboardView.swift#L14))
- `public init(rows: Int = 16, columns: Int = 16, oddColor: Color = .black, evenColor: Color = .white)` ([source](../Sources/SBJGauge/Views/CheckerboardView.swift#L20))
- `public var body: some View` ([source](../Sources/SBJGauge/Views/CheckerboardView.swift#L32))

## [Views/CircleTextView.swift](../Sources/SBJGauge/Views/CircleTextView.swift)

- `public struct CircleTextView<S: Sequence, Content: View>: View` ([source](../Sources/SBJGauge/Views/CircleTextView.swift#L17))
- `public init(sequence: S, offset: Angle = .init(), alignment: Double = 0.5, clip360: Bool = true, maxWidth: Angle? = nil, @ViewBuilder view: @escaping (Int, S.Element) -> Content)` ([source](../Sources/SBJGauge/Views/CircleTextView.swift#L31))
- `public var body: some View` ([source](../Sources/SBJGauge/Views/CircleTextView.swift#L47))
- `public extension CircleTextView where S: StringProtocol` ([source](../Sources/SBJGauge/Views/CircleTextView.swift#L90))
- `init(string: S, offset: Angle = .init(), alignment: Double = 0.5, clip360: Bool = true, maxWidth: Angle? = nil, @ViewBuilder view: @escaping (Int, S.Element) -> Content = {Text(String($1))})` ([source](../Sources/SBJGauge/Views/CircleTextView.swift#L91))
- `public extension CircleTextView where S == String` ([source](../Sources/SBJGauge/Views/CircleTextView.swift#L109))
- `init<D: CustomStringConvertible>(convertable: D, offset: Angle = .init(), alignment: Double = 0.5, clip360: Bool = true, maxWidth: Angle? = nil, @ViewBuilder view: @escaping (Int, S.Element) -> Content = {Text(String($1))})` ([source](../Sources/SBJGauge/Views/CircleTextView.swift#L110))

## [Views/PieWedgeShape.swift](../Sources/SBJGauge/Views/PieWedgeShape.swift)

- `public struct PieWedgeShape: Shape` ([source](../Sources/SBJGauge/Views/PieWedgeShape.swift#L10))
- `public init(radius: Double = 1.0, startAngle: Angle, endAngle: Angle)` ([source](../Sources/SBJGauge/Views/PieWedgeShape.swift#L15))
- `public func path(in rect: CGRect) -> Path` ([source](../Sources/SBJGauge/Views/PieWedgeShape.swift#L25))

## [Views/ScrubView.swift](../Sources/SBJGauge/Views/ScrubView.swift)

- `public struct ScrubView: View` ([source](../Sources/SBJGauge/Views/ScrubView.swift#L15))
- `public init(value: Double = 0.0, range: ClosedRange<Double> = 0.0...1.0, increment: Double? = nil, autoCentering: Double? = nil, minMaxSplit: Double? = nil, gradient: Bool = false, thumbColor: Color = .sbjGauge("ScrubView/Thumb"), minTrackColor: Color = .sbjGauge("Power/SpanNegBackground"), maxTrackColor: Color = .sbjGauge("Power/SpanPosBackground"), change: @escaping (Double) -> Void = { _ in })` ([source](../Sources/SBJGauge/Views/ScrubView.swift#L30))
- `public var body: some View` ([source](../Sources/SBJGauge/Views/ScrubView.swift#L54))

## [Views/SwiftUI+.swift](../Sources/SBJGauge/Views/SwiftUI+.swift)

- `public extension GeometryProxy` ([source](../Sources/SBJGauge/Views/SwiftUI+.swift#L13))
- `var diameter: Double` ([source](../Sources/SBJGauge/Views/SwiftUI+.swift#L14))
- `public extension Color` ([source](../Sources/SBJGauge/Views/SwiftUI+.swift#L46))
- `static func sbjGauge(_ name: String) -> Color` ([source](../Sources/SBJGauge/Views/SwiftUI+.swift#L47))

## [Views/SwirlView.swift](../Sources/SBJGauge/Views/SwirlView.swift)

- `public struct SwirlView: View` ([source](../Sources/SBJGauge/Views/SwirlView.swift#L11))
- `public init(color: Color = Color.red)` ([source](../Sources/SBJGauge/Views/SwirlView.swift#L14))
- `public var body: some View` ([source](../Sources/SBJGauge/Views/SwirlView.swift#L18))
