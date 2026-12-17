import SBJLocalization

public enum CircuitCubeNomenclature: SBJNomenclatureSet {
	public static let all: [String: SBJNomenclature] = [
		"cube.device": .init(title: "Circuit Cube"),
		"cube.name": .init(title: "Cube name", summary: "Use 1–20 ASCII letters, digits, spaces, hyphens or underscores."),
		"cube.readName": .init(title: "Read Name", summary: "Replace the draft with the name stored on the cube."),
		"cube.applyName": .init(title: "Apply", accessibilityLabel: "Apply cube name"),
		"cube.port": .init(title: "Output port"),
		"cube.port.a": .init(title: "Port A"),
		"cube.port.b": .init(title: "Port B"),
		"cube.port.c": .init(title: "Port C"),
		"cube.allOff": .init(title: "All Off", summary: "Request zero power on all three ports."),
		"cube.readBattery": .init(title: "Read Battery", summary: "Request the battery voltage."),
		"cube.voltage": .init(title: "Battery voltage")
	]
}

extension CircuitCube: SBJNomenclatureProviding {
	public nonisolated static var nomenclature: SBJNomenclature { CircuitCubeNomenclature.cubeDevice }
}

extension CircuitCube.Port: SBJNomenclatureProviding, SBJTextPresentable {
	public static var nomenclature: SBJNomenclature { CircuitCubeNomenclature.cubePort }

	public var valueNomenclature: SBJNomenclature {
		switch self {
		case .a: CircuitCubeNomenclature.cubePortA
		case .b: CircuitCubeNomenclature.cubePortB
		case .c: CircuitCubeNomenclature.cubePortC
		}
	}

	public var presentedValue: String { valueNomenclature.title }
	public var accessibilityValue: String? { valueNomenclature.accessibility.accessibilityLabel }
	public var abbreviation: String { rawValue.uppercased() }
}
