import SBJFileResources
import SBJLocalization
@testable import SBJHelp

extension SBJHelpConfiguration {
	static func testFixture() -> Self {
		.init(
			aboutAsset: nil,
			styleSheetAsset: nil,
			autoPresentAbout: false,
			applicationSubstitutions: [
				"DISPLAY_NAME": "Example App", "VERSION": "1.0",
				"COMPANY_NAME": "Example Company", "EMAIL": "", "URL": "",
				"PRIVACY_URL": "", "ICON": ""
			],
			substitutions: [:],
			semanticImages: [:],
			nomenclatures: [:],
			embeddedAssets: [:]
		)
	}
}
