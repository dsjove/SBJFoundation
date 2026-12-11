import Testing
@testable import SBJStructure

private struct OvenCommand: SBJMethodProviding {
    static func methodNomenclature(for method: SBJMethodIdentifier) -> SBJNomenclature? {
        .init(title: "Start oven")
    }
    static func methodEffect(for method: SBJMethodIdentifier) -> SBJStructuralMethodEffect {
        method.sourceName == "start" ? .externalCommand : .unspecified
    }
}

struct SBJStructuralIsolationTests {
    @Test func aliasedReferenceRootIsRejected() {
        final class Stock { var quantity = 5 }
        let stock = Stock()
        #expect(throws: SBJStructuralIsolationError.sharedReferenceRoot) {
            try SBJStructuralIsolation<Stock>.valueSemantic.snapshot(of: stock)
        }
    }

    @Test func externalAndUnspecifiedMethodsCannotBeStaged() throws {
        for name in ["start", "unknown"] {
            var invoked = false
            let method = try #require(SBJMethodMetadata<OvenCommand>(
                sourceName: name, parameters: [], returnType: Void.self,
                isMutating: false, isThrowing: false, visibility: .publicAccess,
                invoke: { _, _ in invoked = true; return () }))
            #expect(throws: SBJStructuralExecutionError.methodNotStageable) {
                try method.invokingIsolated(on: OvenCommand(), arguments: [], isolation: .valueSemantic)
            }
            #expect(!invoked)
        }
    }
}
