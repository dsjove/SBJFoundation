# SBJFoundation agent instructions

These repository-wide instructions apply to all packages. Paths in this file are relative to the repository root. Package instructions supplement these rules; they do not silently override them.

## Required reading and documentation discovery

- Read [Coding standards](Documentation/CodingStandards.md) **before any source or test changes**. It is the normative shared policy for formatting (tabs and multiline declarations), explicit dependencies, access control, immutability, ownership, API evolution, persisted compatibility, testing and verification.
- Read the affected package's `Packages/<PackageName>/AGENTS.md` before working in it, even if your working directory is the umbrella root. For cross-package changes, read each affected package's instructions.
- Read the [root README](README.md) for the public overview and package selection. Each package root README summarizes its supported capabilities and links directly to detailed documents; each package AGENTS.md independently identifies the documents agents must consult.
- Read [Domain problem](Documentation/DomainProblem.md) and [Character sheet domain](Documentation/DomainExample.md) before architectural or behavioral changes that affect shared domain scenarios or package responsibilities. These explain why the libraries exist; the sample is illustrative, not a feature mandate or a replacement for the canonical structural test fixtures.
- Read [Semantic hierarchy](Documentation/SemanticHierarchy.md) for conceptual ownership across the semantic stack; [Package dependencies](Documentation/PackageDependencies.md) for actual manifest relationships; and [Testing](Documentation/Testing.md) for umbrella verification and the shared test plan when relevant to the task.
- Follow explicit links to relevant package design, interface and testing documents before changing the corresponding behavior. Do not assume that files other than the canonical `AGENTS.md` are automatically loaded. Read linked Markdown files directly from the checkout; external access is not necessary.

## Documentation conventions

- Every package and the umbrella have a root `AGENTS.md`, and a root `README.md`. Keep all permanent documentation under `Documentation/` except the root entry points. Use descriptive PascalCase filenames (for example `DomainProblem.md`, `Architecture.md`, `PublicInterfaces.md`, `APIReference.md`, `Testing.md`); only create a document when it has meaningful content. Keep additional feature guides under the same directory.
- `DomainProblem.md` explains the organizational and maintenance problems a package addresses, duplicated knowledge and technical debt, conventional alternatives, trade-offs and evidence of value. It does not prescribe features merely to satisfy the sample. `Architecture.md` explains component responsibilities; `PublicInterfaces.md` explains supported public usage; `APIReference.md` indexes declarations; `Testing.md` explains relevant verification. Where a package has no separate guide for a topic, its root README and AGENTS.md point to the relevant existing guides or shared testing document.
- The root README is the GitHub-facing introduction: summarize the problem, capabilities, practical usage, when to use or not use the package, and integration before linking to detailed documents. Do not create a subordinate Documentation/README.md. Both root README.md and AGENTS.md link directly to the owning documentation and describe its purpose; AGENTS.md also defines when to read it. Use relative paths and update both entry points and incoming links whenever files move or are renamed. Shared illustrative domains use the subject-first name DomainExample.md; package AGENTS.md files link directly to umbrella guidance. Keep package-specific detail at its owning package; the umbrella describes cross-package relationships, selection and the big test plan.
- Distinguish supported behavior, design proposals and acceptance evidence. Update the package problem and umbrella narrative only where the change affects their claims; maintain the authoritative feature documents with the code. Do not describe future integrations as implemented.

## Documentation and agent working materials

- Consumer documentation describes supported library APIs, architecture, behavior, usage and limitations. Do not duplicate executable instructional text, user-facing strings or other canonical literals from source in documentation; describe the contract and reference the owning declaration. API usage examples may demonstrate the public interface without copying implementation text. Do not add or modify consumer documentation to describe refactoring phases, agent progress, migration inventories or implementation work logs.
- If useful for agent work, keep temporary plans, audits, refactoring records and inventories in a git-ignored `/Documentation/temp/` directory at the relevant repository or package root. Do not make the library, tests or consumer documentation depend on those files. Preserve useful historical information locally rather than publishing it as consumer documentation.
- Keep repository-wide agent instructions at the repository root. Package-specific `AGENTS.md` files contain only constraints and guidance specific to that package; refer to the parent instructions rather than duplicating them.

## Umbrella documentation and testing

- Keep `Documentation/PackageDependencies.md` synchronized with the actual local package manifests. Maintain `Documentation/OneApplicationManyVoices.md` as a self-contained narrative, not an index or cross-reference list. Let concrete problems and their consequences motivate the abstractions; keep package-specific technical detail in its owning guides. Do not link to other documents from the narrative or depict proposed integrations as existing dependencies. Update the umbrella package manifest, shared test plan and testing workspace when package membership changes.

## Structural transaction ownership

Keep consumer-independent document identity, revision, isolation, validation, candidate authorization enforcement and verified commit coordination in SBJStructure. Application policy and persistence remain host-owned. Semantic address continuity belongs to SBJStructuredSemantics; consumer approval interaction belongs to the consumer. Do not require live-document transactions for ordinary detached transformations or direct local editing. Keep the shared recipe transaction regression tests in SBJStructure and consumer integration tests with their owners.
