# Future architecture

The Swift source encoder's eventual home is undecided. It may remain in SBJStructure, move to a specialized encoding layer, or become part of reporting. `SBJStructured` currently inherits `SBJSwiftExpressionRepresentable`, whose method accepts the concrete `SBJSwiftEncoder`; moving the encoder unchanged would invert dependencies.

A possible boundary separates construction metadata (local/external initializer names, defaulted parameters, initializer availability and writable properties), typed runtime construction and source formatting. Both runtime construction and source generation could consume the same metadata without requiring runtime evaluation of Swift text. Keep existing default/member creation policies authoritative. Do not change stored source representations or relocate the encoder before these boundaries are established.

Future ownership semantics should describe cardinality, supported named/ordinal references and allowed operations rather than Swift collection names. Duplicate names must be preserved, positional references should be one-based externally, optional assignment can establish presence, and insertion depends on supported construction. Search/filter criteria and comprehensive initializer construction require further design. Ownership-first and sibling-first traversal are supported by [Semantic paths](SemanticPaths.md). Additional programmer-defined declaration priorities remain future work; depth itself is not a scoring penalty.

The placement of `SBJStructureSearch` is likewise open. Separate its structural access requirements from its matching and selection semantics before deciding where it belongs. No search implementation is relocated merely because its name suggests a semantic responsibility.
