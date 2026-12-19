import SwiftCompilerPlugin
import SwiftSyntax
import SwiftSyntaxBuilder
import SwiftSyntaxMacros

@main
struct IoTByJovePlugin: CompilerPlugin {
	let providingMacros: [Macro.Type] = [DevicePropertyMacro.self, OutputProfileMacro.self]
}

struct DevicePropertyMacro: PeerMacro {
	static func expansion(
		of node: AttributeSyntax,
		providingPeersOf declaration: some DeclSyntaxProtocol,
		in context: some MacroExpansionContext
	) throws -> [DeclSyntax] {
		guard let variable = declaration.as(VariableDeclSyntax.self),
			  variable.bindingSpecifier.text == "let",
			  variable.modifiers.contains(where: { $0.name.text == "static" }),
			  variable.bindings.count == 1,
			  let binding = variable.bindings.first,
			  binding.initializer != nil,
			  let identifier = binding.pattern.as(IdentifierPatternSyntax.self)?.identifier else {
			throw MacroExpansionErrorMessage("@DeviceProperty requires one initialized static let device address.")
		}

		let access = variable.modifiers.first {
			["private", "fileprivate", "internal", "package", "public"].contains($0.name.text)
		}.map { $0.name.text + " " } ?? ""
		let name = identifier.text.filter { $0 != "`" } + "Property"
		return [
			"""
			@MainActor
			\(raw: access)static func \(raw: name)<Transform: IoTByJove.ValueTransforming>(
				on device: any IoTByJove.BLECharacteristicAccess,
				transformer: Transform,
				defaultValue: Transform.Published
			) -> IoTByJove.BLEProperty<Transform> where Transform.Encoded: IoTByJove.IoTSerializable {
				let address: IoTByJove.DeviceAddress = Self.\(identifier.trimmed)
				return IoTByJove.BLEProperty(
					broadcaster: device,
					controlChar: address.apply(channel: IoTByJove.PropertyChannel.control),
					feedbackChar: address.apply(channel: IoTByJove.PropertyChannel.feedback),
					transformer: transformer,
					defaultValue: defaultValue
				)
			}
			"""
		]
	}
}
