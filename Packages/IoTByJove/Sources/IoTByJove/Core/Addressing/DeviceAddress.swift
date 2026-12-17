import Foundation

public struct DeviceAddress: IoTPackable, Hashable, CustomStringConvertible {
	public let component: DeviceComponent
	public let category: DeviceCategory
	public let subCategory: DeviceSubcategory
	public let channel: DeviceChannel
	public let bitValue: UInt32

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
			channel: DeviceChannel = PropertyChannel.property) {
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

	public var description: String {
		"\(self.category).\(self.subCategory)[\(self.channel)]"
	}
}
