import SwiftUI
import Testing
@testable import SBJStructuredEditor
import SBJUIVocabulary

struct SBJTypeErasureTests {

    @Test func originalValueRecordsAndRecoversItsConcreteType() {
        let erased = SBJEditorOriginalValue("before")
        #expect(ObjectIdentifier(erased.valueType) == ObjectIdentifier(String.self))
        #expect(erased.value(as: String.self) == "before")
    }
}
