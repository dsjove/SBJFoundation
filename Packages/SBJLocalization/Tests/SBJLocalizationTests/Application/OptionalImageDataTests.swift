#if !os(watchOS) && canImport(UIKit)
import Foundation
import UIKit
import Testing
import SBJLocalization

@Test @MainActor func optionalImageDataRejectsMissingAndInvalidData() {
    let absent: Data? = nil
    let invalid: Data? = Data([0, 1, 2])
    #expect(UIImage(data: absent) == nil)
    #expect(UIImage(data: invalid) == nil)
}
#endif
