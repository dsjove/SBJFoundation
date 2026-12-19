import Foundation
import SwiftUI

/// A resource value supplied by a facility, not a closed list of facility types.
public struct FacilityIcon: Sendable {
	public let resourceName: String
	private let bundle: Bundle?

	public init(_ resourceName: String, bundle: Bundle? = nil) {
		self.resourceName = resourceName
		self.bundle = bundle
	}

	public var image: Image { Image(resourceName, bundle: bundle ?? .module) }

	public static let circuitCube = Self("circuitCube")
	public static let powerFunctions = Self("powerFunctions")
	public static let poweredUp = Self("poweredUp")
	public static let joveBLE = Self("joveBLE")
	public static let arduino = Self("arduino")
	public static let esp = Self("esp")
	public static let generic = Self("generic")
}
