# Architecture

SBJStructuredSemantics applies human concepts to structured information. It provides a common vocabulary for declared meaning, contextual names, possession, reference, identity and operations on information without requiring the caller to reason about its implementation types.

SBJLocalization owns nomenclature. SBJStructure owns generated metadata, typed access, construction, constraints, isolation, structural mutation primitives and revision-bound transaction coordination. SBJStructuredSemantics owns two complementary responsibilities: operational semantics and projection semantics. Operational semantics encompasses semantic catalogs, runtime occurrences, exact navigation, ranking, grouped candidate evidence, typed value conversion, and human-oriented operations and capabilities. Projection semantics encompasses purposeful views of declared and current information, including static terminology selection and consolidation. Neither responsibility defines a consumer communication language or representation. Dependencies point toward the two foundational packages; neither depends on this package.

A semantic operation receives explicit structured inputs and a declared type or a supplied snapshot. It does not determine intent from prose, authorize access or persist a document. Semantic method invocation returns local or detached results; the caller owns execution policy and persistence. A live mutation can use the optional SBJStructure transaction contract. Semantic address selection and continuity are separate from structural document identity and revision checks. The exact-path assignment adapter, `SBJStructuralTransaction.stageWrite`, resolves the address against detached state and delegates the transaction lifecycle to Structure. See [Semantic transactions](SemanticTransactions.md).

`SBJNomenclature.semanticType` names domain meaning, not storage. Explicit property metadata overrides type metadata; otherwise the nominal readable type name supplies the default for nomenclature-providing types. Optional and many-valued wrappers propagate owned meaning. A title is a contextual name, not necessarily a unique member reference.

Declared meaning and current information are distinct. A semantic description provides nomenclature and immediate keys, while an occurrence and typed value establish current information. A caller chooses which knowledge it needs. No language processing makes that choice inside the package.

See [Ownership](Ownership.md) for the intended human-oriented ownership vocabulary and the limits of the current contract.
