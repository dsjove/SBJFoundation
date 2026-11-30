#if !os(watchOS) && canImport(UIKit)
import Foundation
import UIKit
import Testing
import SBJFileResources

@Test @MainActor func optionalImageURLRejectsMissingURL() {
    #expect(UIImage(url: nil) == nil)
}
#endif
