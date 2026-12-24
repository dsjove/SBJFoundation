import Foundation

// These conformances preserve the scalar/Foundation behavior that structural
// search historically handled with a concrete type switch.
extension String: SBJStructuralSearchAtomic, SBJAtomicStructuralValue {}
extension Character: SBJStructuralSearchAtomic, SBJAtomicStructuralValue {}
extension Bool: SBJStructuralSearchAtomic, SBJAtomicStructuralValue {}
extension Int: SBJStructuralSearchAtomic, SBJAtomicStructuralValue {}
extension Int8: SBJStructuralSearchAtomic, SBJAtomicStructuralValue {}
extension Int16: SBJStructuralSearchAtomic, SBJAtomicStructuralValue {}
extension Int32: SBJStructuralSearchAtomic, SBJAtomicStructuralValue {}
extension Int64: SBJStructuralSearchAtomic, SBJAtomicStructuralValue {}
extension UInt: SBJStructuralSearchAtomic, SBJAtomicStructuralValue {}
extension UInt8: SBJStructuralSearchAtomic, SBJAtomicStructuralValue {}
extension UInt16: SBJStructuralSearchAtomic, SBJAtomicStructuralValue {}
extension UInt32: SBJStructuralSearchAtomic, SBJAtomicStructuralValue {}
extension UInt64: SBJStructuralSearchAtomic, SBJAtomicStructuralValue {}
extension Float: SBJStructuralSearchAtomic, SBJAtomicStructuralValue {}
extension Double: SBJStructuralSearchAtomic, SBJAtomicStructuralValue {}
extension Decimal: SBJStructuralSearchAtomic, SBJAtomicStructuralValue {}
extension Date: SBJStructuralSearchAtomic, SBJAtomicStructuralValue {}
extension URL: SBJStructuralSearchAtomic, SBJAtomicStructuralValue {}
extension UUID: SBJStructuralSearchAtomic, SBJAtomicStructuralValue {}
extension Data: SBJStructuralSearchAtomic, SBJAtomicStructuralValue {}
