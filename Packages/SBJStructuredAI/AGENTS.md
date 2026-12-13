# SBJStructuredAI implementation instructions (normative)

Follow the repository-level `AGENTS.md` in SBJFoundation first. This file adds package-specific constraints. Read `Documentation/DesignPrinciples.md` before changing this package. These rules apply to every provider, strategy, adapter, tool, fallback, test-driven change and future feature.

## Non-negotiable ownership

- AI: natural-language understanding, intent, references, semantic relevance, informational needs, target/operation selection, reasoning and response composition.
- Bridge: typed communication, provider adaptation, resource measurement, projection/encoding, lifecycle and audit. Transport free-form language as opaque content; delegate semantic processing to AI.
- Deterministic actor: authoritative declarations, relationships, nomenclature, runtime identities, explicit address resolution, typed validation, authorization, transactions, execution and evidence.
- Domain/host: domain meaning, behavior, invariants, policy and persistence. Human: request, clarification and explicit confirmation of actual candidate changes.

Do not implement handcrafted natural-language processing anywhere in production framework or bridge: no tokenization of human expressions for meaning, stop words, possessives, stemming, typo/phrase matching, pronoun or entity extraction, intent regexes, ordinal inference from prose, linguistic relevance scoring or language-dependent semantic recovery. Calling it retrieval, ranking or a hint does not exempt it. No lexical fallback on unsupported hardware, missing embeddings, failure or language mismatch. Optional semantic retrieval must delegate language processing to a trained model/service; ordinary vector arithmetic and score ordering are permitted. Structural discovery must work without semantic retrieval.

Explicit identifier comparison, documented title resolution, typed numeric parsing, schema encoding, wire decoding and token/byte measurements are legitimate deterministic operations. Do not confuse a model-selected structured selector with a human sentence. Do not infer missing arguments or substitute an address. Keep expression text out of deterministic execution dependencies wherever practical. Preserve structural ambiguity and stale-state checks.

## Preserve and improve

Preserve declaration paths, concrete addresses, wildcard/member selectors, numbered declaration IDs, identity enumeration/realization, historical reference revalidation, structured operation validation, authorization and review/commit behavior. Do not discard lessons about smaller models or tests of legitimate structural contracts. Preserve speech/presentation behavior outside the scope of an architectural change.

Supply sufficient structural understanding through progressive disclosure of schema, relationships, types, nomenclature, capabilities and runtime identities. Neither full schema dumps nor minimal delivery is the goal. Preserve navigation and requested knowledge under resource limits; disclose partial results and continuations. Projection, encoding, communication strategy and provider are independent concerns. Productive discovery is not an error retry. Do not create parallel mechanisms or marker protocols without a concrete technical justification.

## Before changing code

Identify the owning participant, the typed boundary, inputs and outputs, existing mechanisms to reuse, capabilities to preserve, and tests. Check all paths including provider failure and fallback. No model-specific workaround in common code, domain-specific trigger, unrelated refactor, or unnecessary public API change. Do not weaken these rules to pass a test. Deterministic tests cover structural behavior; model evaluation measures language comprehension. Report actual delivered context and verification limitations. Existing legacy violations are migration work, not precedent or permission to expand them.

## Preservation baseline

When available, consult the local preservation inventory in `Documentation/temp/` before changing structural behavior. Temporary records are optional working materials, not a dependency of the library or its tests. Mixed tests require traceable preservation of structural assertions, not wholesale removal. Historical lexical expectations are not normative. A recorded inventory is not proof of a passing test run.

## Presentation and semantic retrieval

Apply the repository-wide explicit SwiftUI dependency and extension guidelines. In particular, pass assistant vocabulary and configuration explicitly, including adaptive presentations and feedback sheets. Use `SBJAINoSemanticMatching` or an explicitly configured model-backed semantic service. Keep the structured address and discovery contracts.

## Documentation scope

Consumer documentation describes supported APIs, architecture, behavior, configuration and limitations, not implementation phases. Keep temporary reviews, refactoring plans, baseline inventories and agent working records in the git-ignored `Documentation/temp/` directory. Do not require consumers to consult that directory.
