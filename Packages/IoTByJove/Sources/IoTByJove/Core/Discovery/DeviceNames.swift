import Foundation
import Observation
import SBJStructure
import SBJLocalization

@SBJStructure
public enum APINameWriteResult: Equatable, Sendable {
	case verified(String)
	case invalidName
	case unverified(observed: String?, writeError: String?)
	case unsupported

	public var isVerified: Bool {
		if case .verified = self { return true }
		return false
	}

	public var writeError: String? {
		if case .unverified(_, let error) = self { return error }
		return nil
	}
}

/// One identity shared by discovery, vendor adapters and facilities.
@MainActor
@Observable
@SBJStructure
public final class DeviceNames {
	public typealias Read = @MainActor () async -> String?
	public typealias Write = @MainActor (String) async -> APINameWriteResult

	public let hardware: String?
	public let fallback: String
	public private(set) var advertised: String?
	public private(set) var api: String?
	private var report: String?
	public var reported: String? {
		get { report }
		set {
			let value = Self.usable(newValue)
			guard value != report else { return }
			report = value
			didChange?()
		}
	}
	@SBJExcludeFromStructuralEquivalence
	private var reader: Read?
	@SBJExcludeFromStructuralEquivalence
	private var writer: Write?
	@SBJExcludeFromStructuralEquivalence
	@ObservationIgnored private var generation = UUID()
	@SBJExcludeFromStructuralEquivalence
	@ObservationIgnored private var writeRevision = UUID()
	@SBJExcludeFromStructuralEquivalence
	@ObservationIgnored private var activeWrite: UUID?
	@SBJExcludeFromStructuralEquivalence
	@SBJExclude
	@ObservationIgnored var didChange: (@MainActor () -> Void)?

	public init(
		hardware: String? = nil,
		advertised: String? = nil,
		reported: String? = nil,
		fallback: String = "Device",
		read: Read? = nil,
		write: Write? = nil
	) {
		self.hardware = Self.usable(hardware)
		self.advertised = Self.usable(advertised)
		self.report = Self.usable(reported)
		self.fallback = fallback
		reader = read
		writer = write
	}

	public static let hardwareNomenclature = #SBJAutoNomenclature(summary: "Immutable hardware identification supplied at discovery.")
	public static let fallbackNomenclature = #SBJAutoNomenclature(summary: "Construction-time name used when no other name is available.")
	public static let advertisedNomenclature = #SBJAutoNomenclature(summary: "Last usable transport advertising name.")
	public static let apiNomenclature = SBJNomenclature(title: "API name", summary: "Last verified or decoded vendor name.")
	public static let reportedNomenclature = SBJNomenclature(title: "Reported name", summary: "Application label; changing it does not write to hardware.")
	public static let displayNameNomenclature = #SBJAutoNomenclature(summary: "Effective name in application, vendor, advertised and hardware precedence.")
	public static let canReadAPINameNomenclature = #SBJAutoNomenclature(summary: "The vendor supplies a name reader.")
	public static let canWriteAPINameNomenclature = #SBJAutoNomenclature(summary: "The vendor supplies a name writer; not permission to invoke it.")

	/// Operation closures and in-flight tokens are not semantic state.
	public func sbjStructuralEquals(_ other: DeviceNames) -> Bool {
		_sbjStructuralEquals(other) &&
			canReadAPIName == other.canReadAPIName &&
			canWriteAPIName == other.canWriteAPIName
	}

	public var displayName: String { reported ?? api ?? advertised ?? hardware ?? fallback }
	public var canReadAPIName: Bool { reader != nil }
	public var canWriteAPIName: Bool { writer != nil }

	/// Only discovery changes the advertised name. Missing observations do not erase it.
	public func updateAdvertised(_ value: String?) {
		guard let value = Self.usable(value), value != advertised else { return }
		advertised = value
		didChange?()
	}

	/// Rebind vendor operations when a session changes, preserving the last known API value.
	public func setAPI(read: Read? = nil, write: Write? = nil) {
		generation = UUID()
		activeWrite = nil
		reader = read
		writer = write
	}

	@discardableResult
	public func readAPIName() async -> String? {
		guard let reader else { return nil }
		let token = generation
		let revision = writeRevision
		// The vendor owns its encoding and normalization. Do not trim a valid
		// API string: a subsequent write must preserve the exact readback.
		guard let value = await reader(), Self.usable(value) != nil,
			token == generation, revision == writeRevision, !Task.isCancelled else { return nil }
		updateAPI(value)
		return value
	}

	@discardableResult
	public func writeAPIName(_ value: String) async -> APINameWriteResult {
		guard let writer else { return .unsupported }
		guard activeWrite == nil else {
			return .unverified(observed: nil, writeError: "A name write is already in progress.")
		}
		let token = generation
		let operation = UUID()
		activeWrite = operation
		defer {
			if activeWrite == operation { activeWrite = nil }
		}
		// A read initiated before this write cannot publish an older name
		// after the vendor write has returned its verified result.
		writeRevision = operation
		let result = await writer(value)
		guard token == generation, !Task.isCancelled else {
			return .unverified(observed: nil, writeError: result.writeError)
		}
		switch result {
		case .verified(let stored): updateAPI(stored)
		case .unverified(let stored?, _): updateAPI(stored)
		default: break
		}
		return result
	}

	private func updateAPI(_ value: String) {
		guard Self.usable(value) != nil, value != api else { return }
		api = value
		didChange?()
	}

	public nonisolated static func usable(_ value: String?) -> String? {
		let padding = CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: "\0"))
		guard let clean = value?.trimmingCharacters(in: padding), !clean.isEmpty else { return nil }
		return clean
	}
}
