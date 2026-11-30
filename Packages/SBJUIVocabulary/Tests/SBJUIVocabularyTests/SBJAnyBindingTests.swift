#if !os(tvOS) && !os(watchOS)
import SwiftUI
import Testing
@testable import SBJUIVocabulary

struct SBJAnyBindingTests {
    @MainActor
    @Test func anyBindingErasesOnceAndRecoversTypedBinding() {
        var storage = 12
        let source = Binding<Int>(
            get: { storage },
            set: { storage = $0 }
        )

        let erased = SBJAnyBinding(source)
        #expect(ObjectIdentifier(erased.valueType) == ObjectIdentifier(Int.self))

        let recovered = erased.binding(as: Int.self)
        #expect(recovered.wrappedValue == 12)

        recovered.wrappedValue = 42
        #expect(storage == 42)
    }
    @MainActor
    @Test func sameTypeBindingPreservesReadAndWrite() {
        var storage = 7
        let source = Binding<Int>(get: { storage }, set: { storage = $0 })
        let recovered = source.sbjBinding(as: Int.self)
        #expect(recovered.wrappedValue == 7)
        recovered.wrappedValue = 9
        #expect(storage == 9)
    }
}
#endif
