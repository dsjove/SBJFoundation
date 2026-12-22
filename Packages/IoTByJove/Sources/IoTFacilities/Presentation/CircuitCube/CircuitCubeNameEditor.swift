import SwiftUI
import IoTVendors
import IoTByJove

/// Existing Cube-specific entry point uses the common vendor API editor.
@MainActor
public struct CircuitCubeNameEditor: View {
	private let cube: CircuitCube
	public init(cube: CircuitCube, device: BLEDevice) { self.cube = cube }
	public var body: some View { APINameEditor(api: cube.names).padding(8) }
}
