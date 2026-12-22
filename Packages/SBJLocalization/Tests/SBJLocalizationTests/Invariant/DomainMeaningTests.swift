import Foundation
import Testing
@testable import SBJLocalization

private struct DomainValue: HasContentCheckable, SBJInvariantCheckable {
    let text: String
    var hasContent: Bool { !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    func invariant(at keyPath: SBJValidationKeyPath) throws {
        try SBJInvariantCheck.require(hasContent, at: keyPath, "content required")
    }
}

private struct IdentityBased: Equatable, Encodable, SBJStructuralComparable {
    let identity: Int
    let payload: String
    static func == (lhs: Self, rhs: Self) -> Bool { lhs.identity == rhs.identity }
    func sbjStructuralEquals(_ other: Self) -> Bool {
        identity == other.identity && SBJStructuralCompare.equals(payload, other.payload)
    }
}

struct DomainMeaningTests {
    @Test func contentCanDifferFromContainerEmptiness() {
        let list = [DomainValue(text: "   ")]
        #expect(!list.isEmpty)
        #expect(!list.hasContent)
        #expect([DomainValue(text: "word")].hasContent)
    }

    @Test func invariantsUseMeaningfulPaths() {
        let value = DomainValue(text: " ")
        #expect(throws: SBJValidationError.self) {
            try value.invariant(at: .root.appending(\DomainValue.text))
        }
    }

    @Test func structuralComparisonIsIndependentOfApplicationEquality() {
        let left = IdentityBased(identity: 1, payload: "A")
        let right = IdentityBased(identity: 1, payload: "B")
        #expect(left == right)
        #expect(!SBJStructuralCompare.equals(left, right))
    }
}

private struct ValidationOnlyValue: SBJInvariantCheckable, Hashable {
	let quantity: Int

	func invariant(at keyPath: SBJValidationKeyPath) throws {
		try SBJInvariantCheck.require(quantity >= 0, at: keyPath, "quantity must not be negative")
	}
}

extension DomainMeaningTests {
	@Test
	func contentAndInvariantProtocolsAreIndependent() throws {
		let invalid = ValidationOnlyValue(quantity: -1)
		let content: Any = "present"
		#expect(content is any HasContentCheckable)
		#expect(!(content is any SBJInvariantCheckable))
		#expect(!((invalid as Any) is any HasContentCheckable))
		try SBJInvariantCheck.validate(ValidationOnlyValue(quantity: 1), at: .root)
		let containers: [Any] = [
			invalid,
			Optional.some(invalid) as Any,
			[invalid],
			Set([invalid]),
			["bad": invalid],
			[Optional.some(invalid)],
		]
		for container in containers {
			#expect(throws: SBJValidationError.self) {
				try SBJInvariantCheck.validate(container, at: .root)
			}
		}
		try SBJInvariantCheck.validate(Optional<ValidationOnlyValue>.none, at: .root)
	}
}
