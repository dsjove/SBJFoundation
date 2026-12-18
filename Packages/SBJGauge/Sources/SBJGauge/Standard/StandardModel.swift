//
//  StandardModel.swift
//  SBJGauge
//
//  Created by David Giovannini on 4/1/25.
//

import SwiftUI

public struct StandardModel: RadialModel & SpanningModel {

	public init(
		value: Value,
		range: ClosedRange<Value>,
		clampStyle: ClampStyle = .closed
	) {
		self.range = range
		self.clampStyle = clampStyle
		self.readings = [range.clamp(value, clampStyle)]
	}

	public init(
		values: [Value],
		range: ClosedRange<Value>,
		clampStyle: ClampStyle = .closed
	) {
		self.range = range
		self.clampStyle = clampStyle
		self.readings = (values.isEmpty ? [range.lowerBound] : values).map { range.clamp($0, clampStyle) }
	}

	public var range: ClosedRange<Value> {
		didSet { normalizeValues() }
	}
	public var clampStyle: ClampStyle {
		didSet { normalizeValues() }
	}

	private mutating func normalizeValues() {
		readings = readings.map { range.clamp($0, clampStyle) }
	}
	private var readings: [Value]

	public var values: [Value] {
		get { readings }
		set {
			readings = (newValue.isEmpty ? [range.lowerBound] : newValue).map { range.clamp($0, clampStyle) }
		}
	}
	public var angles: ClosedRange<Angle> = .degrees(0) ... .degrees(360)
	public var ticks: [TickSequence<Value>] = [.init(1.0)]
	public var spans: [Span<Value>] = []
}
