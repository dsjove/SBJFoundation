//
//  SampledRFIDDetection.swift
//  IoTByJove
//
//  Created by David Giovannini on 1/22/26.
//

import Foundation
import SBJStructure
import SBJLocalization

@SBJStructure
public struct SampledRFIDDetection: Equatable, Hashable, Codable, CustomStringConvertible, Sendable {
	public let date: Date
	@SBJInteger(min: 1)
	public let count: Int
	public let anotherRound: Bool
	public let rfid: RFIDDetection

	public var hasContent: Bool { rfid.hasContent }

	public static let nomenclature = IoTNomenclature.iotRfidSample
	private static let dateNomenclature = IoTNomenclature.iotRfidReceived
	private static let countNomenclature = IoTNomenclature.iotRfidCount
	private static let anotherRoundNomenclature = IoTNomenclature.iotRfidAnotherRound
	private static let rfidNomenclature = IoTNomenclature.iotRfidDetection

	public init(
		date: Date = Date(),
		count: Int = 1,
		anotherRound: Bool = true,
		rfid: RFIDDetection
	) {
		self.date = date
		self.count = count
		self.anotherRound = anotherRound
		self.rfid = rfid
	}

	@SBJExclude
	public var description: String {
		"\(date): \(count)\(anotherRound ? "*" : "") - \(rfid)"
	}
}

@MainActor
public protocol RFIDProducing: AnyObject {
	var currentRFID: SampledRFIDDetection? { get }
	func resetRFID()
}

@MainActor
public protocol RFIDConsumer: AnyObject {
	func consumeRFID(_ detection: SampledRFIDDetection)
}
