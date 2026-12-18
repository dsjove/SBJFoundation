//
//  TickSequence.swift
//  SBJGauge
//
//  Created by David Giovannini on 4/17/25.
//

import Foundation
import SwiftUI

public struct TickSequence<Value: GaugeValue & Strideable> {
	public let increment: Value.Stride
	public let ends: ClampStyle
	public let filter: (Value, Int) -> Bool

	public init(
		_ increment: Value.Stride,
		ends: ClampStyle = .cycleOpenUpper,
		filter: @escaping (Value, Int) -> Bool = { _, _ in true }
	) {
		self.increment = increment
		self.ends = ends
		self.filter = filter
	}

	func stride(_ range: ClosedRange<Value>) -> [(element: Value, offset: Int)] {
		var result: [(Value, Int)] = []
		var element = range.lowerBound
		// Bound the work per render even for pathological strides.
		for offset in 0..<10_000 {
			if offset > 0, let number = element as? Double, let upper = range.upperBound as? Double,
				let start = range.lowerBound as? Double, let step = increment as? Double,
				upper.isFinite, number.isFinite,
				abs(upper - number) <= min(step / 4, max(start.ulp, upper.ulp) * 4) {
				element = range.upperBound
			}
			guard element <= range.upperBound else { break }
			if ends == .cycleOpenUpper && element == range.upperBound { break }
			if (offset != 0 || ends != .cycleOpenLower) && filter(element, offset) {
				result.append((element, offset))
			}
			guard (element < range.upperBound) && (increment > .zero) else { break }
			if let integer = element as? Int, let step = increment as? Int,
				integer.addingReportingOverflow(step).overflow { break }
			let next: Value
			if let start = range.lowerBound as? Double, let step = increment as? Double {
				next = Value(double: start.addingProduct(Double(offset + 1), step))
			} else {
				next = element.advanced(by: increment)
			}
			guard next > element else { break }
			element = next
		}
		return result
	}
}

public struct TickNotch<Value> {
	public let idx: Int
	public let count: Int
	public let value: Value
	public let angle: Angle

	public init(
		_ idx: Int,
		_ count: Int,
		_ value: Value,
		_ angle: Angle
	) {
		self.idx = idx
		self.count = count
		self.value = value
		self.angle = angle
	}
}

public extension RadialModel {
	func tickNotches(_ tick: TickSequence<Value>) -> [TickNotch<Value>] {
		let values = tick.stride(self.range)
		let count = values.count
		return values.map { (value, offset) in
			.init(offset, count, value, angle(value: value))
		}
	}
}
