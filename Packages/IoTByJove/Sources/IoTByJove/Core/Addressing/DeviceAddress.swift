import Foundation
import SBJStructure
import SBJLocalization

@SBJStructure
public struct DeviceAddress: IoTPackable, Hashable, CustomStringConvertible {
	@SBJExclude
	public let component: DeviceComponent
	@SBJExclude
	public let category: DeviceCategory
	@SBJExclude
	public let subCategory: DeviceSubcategory
	@SBJExclude
	public let channel: DeviceChannel
	@SBJExclude
	public let bitValue: UInt32

	public var componentCode: UInt8 { component.rawValue }
	public var categoryCode: UInt8 { category.rawValue }
	public var subcategoryCode: UInt8 { subCategory.rawValue }
	public var channelCode: UInt8 { channel.rawValue }

	public static let nomenclature = SBJNomenclature(title: "Device address", summary: "Four ordered wire address bytes.")
	public static let componentCodeNomenclature = #SBJAutoNomenclature(summary: "Component selector.")
	public static let categoryCodeNomenclature = #SBJAutoNomenclature(summary: "Category within the component.")
	public static let subcategoryCodeNomenclature = #SBJAutoNomenclature(summary: "Subcategory within the category.")
	public static let channelCodeNomenclature = #SBJAutoNomenclature(summary: "Channel within the subcategory.")

	@SBJExclude
	public var packedSize: Int { UInt32.packedSize }

	/// Wire order is component, category, subcategory, channel.
	public func pack(into data: inout Data) {
		bitValue.pack(into: &data)
	}

	public init() {
		self.init(
			component: EmptyComponent(),
			category: EmptyCategory(),
			subCategory: EmptySubCategory(),
			channel: PropertyChannel.property)
	}

	public init(
		component: DeviceComponent = EmptyComponent(),
		category: DeviceCategory = EmptyCategory(),
		subCategory: DeviceSubcategory = EmptySubCategory(),
		channel: DeviceChannel = PropertyChannel.property
	) {
		self.component = component
		self.category = category
		self.subCategory = subCategory
		self.channel = channel
		self.bitValue = (component.bitValue | category.bitValue | subCategory.bitValue | channel.bitValue).bigEndian
	}

	public func apply(channel: DeviceChannel) -> DeviceAddress {
		DeviceAddress(
			component: component,
			category: category,
			subCategory: subCategory,
			channel: channel)
	}

	public static func == (lhs: DeviceAddress, rhs: DeviceAddress) -> Bool {
		rhs.bitValue == lhs.bitValue
	}

	public func hash(into hasher: inout Hasher) {
		bitValue.hash(into: &hasher)
	}

	public func sbjStructuralEquals(_ other: Self) -> Bool { self == other }

	@SBJExclude
	public var description: String {
		"\(self.category).\(self.subCategory)[\(self.channel)]"
	}
}
