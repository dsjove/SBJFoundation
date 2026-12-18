//
//  GaugeModel.swift
//  SBJGauge
//
//  Created by David Giovannini on 4/17/25.
//

import Foundation
import SBJLocalization

public protocol GaugeValue: Comparable {
	init(double: Double)
	var toDouble: Double { get }
}

extension Double : GaugeValue {
	public init(double: Double) { self = double }
	public var toDouble: Double { self }
}

extension Int : GaugeValue {
	public init(double: Double) {
		if double.isNaN { self = 0 }
		else if double >= Double(Int.max) { self = .max }
		else if double <= Double(Int.min) { self = .min }
		else { self = Int(double) }
	}
	public var toDouble: Double { Double(self) }
}

public enum ClampStyle: Sendable {
	case closed
	case cycleOpenUpper
	case cycleOpenLower
}

public protocol GaugeModel {
	associatedtype Value: GaugeValue & Strideable = Double

	var range: ClosedRange<Value> { get set }
	var clampStyle: ClampStyle { get }

	var values: [Value] { get set }
}

public extension GaugeModel {
	var clampStyle: ClampStyle { .closed }

	subscript(index: Int) -> Value {
		get { values[index] }
		set { values[index] = range.clamp(newValue, clampStyle) }
	}

	subscript(norm index: Int) -> Double {
		get { range.norm(values[index]) }
		set { values[index] = range.clamp(range.value(newValue), clampStyle) }
	}

	var value: Value {
		get { self[0] }
		set { self[0] = newValue }
	}

	var norm: Double {
		get { self[norm: 0] }
		set { self[norm: 0] = newValue }
	}

	subscript<Name: RawRepresentable>(index: Name) -> Value where Name.RawValue == Int {
		get { self[index.rawValue] }
		set { self[index.rawValue] = newValue }
	}

	subscript<Name: RawRepresentable>(norm index: Name) -> Double where Name.RawValue == Int {
		get { self[norm: index.rawValue] }
		set { self[norm: index.rawValue] = newValue }
	}
}

public extension ClosedRange where Bound: GaugeValue {
	func clamp(_ value : Bound, _ style: ClampStyle = .closed) -> Bound {
		guard !value.toDouble.isNaN else { return lowerBound }
		return switch style {
			case .closed:
				value.clamped(to: self)
			case .cycleOpenUpper:
				value < self.lowerBound ? self.lowerBound :
				value >= self.upperBound ? self.lowerBound :
				value
			case .cycleOpenLower:
				value <= self.lowerBound ? self.upperBound :
				value > self.upperBound ? self.upperBound :
				value
		}
	}

	func norm(_ value: Bound) -> Double {
		let upper = upperBound.toDouble
		let lower = lowerBound.toDouble
		guard upper != lower else { return 0 }
		let clamped = clamp(value).toDouble
		let width = upper - lower
		if width.isFinite { return (clamped - lower) / width }
		return (clamped / 2 - lower / 2) / (upper / 2 - lower / 2)
	}

	func value(_ norm: Double) -> Bound {
		let upper = upperBound.toDouble
		let lower = lowerBound.toDouble
		guard upper != lower else { return lowerBound }
		guard !norm.isNaN, norm > 0 else { return lowerBound }
		guard norm < 1 else { return upperBound }
		let width = upper - lower
		return Bound(double: width.isFinite ? lower + norm * width : lower * (1 - norm) + upper * norm)
	}
}
