# IoTByJove

## Required reading and documentation discovery

All links are relative to this package root. Open the linked files directly from the checkout; do not assume arbitrary Markdown files are automatically loaded.

### Foundation-wide requirements

- [SBJFoundation AGENTS.md](../../AGENTS.md) — mandatory repository-wide instructions; read before working in this package. Local guidance supplements these rules.
- [CodingStandards.md](../../Documentation/CodingStandards.md) — mandatory formatting, coding style, API design, ownership, compatibility, testing and verification standards; read before source or test changes.
- [SemanticHierarchy.md](../../Documentation/SemanticHierarchy.md) — conceptual architecture and semantic-stack responsibility boundaries; read before changes affecting cross-package behavior or ownership.
- [PackageDependencies.md](../../Documentation/PackageDependencies.md) — actual package dependency graph; read before changing dependencies.
- [DomainProblem.md](../../Documentation/DomainProblem.md) — umbrella purpose and package selection; read when changing package scope.
- [DomainExample.md](../../Documentation/DomainExample.md) — shared illustrative domain and acceptance scenarios; read for domain examples, not as a replacement for canonical test fixtures.
- [Testing.md](../../Documentation/Testing.md) — umbrella test strategy and shared test plan; consult when planning verification.

### Package documentation

Read the [package README](README.md) for the public overview. Read the relevant owning documents below before changing the corresponding contracts, behavior, architecture or tests.

- [DomainProblem.md](Documentation/DomainProblem.md) — Organizational costs, duplicated knowledge, technical debt, package justification and tradeoffs in the shared domain. Read before changes affecting this subject.
- [Architecture.md](Documentation/Architecture.md) — Component responsibilities, ownership, dependencies and interactions. Read before changes affecting this subject.
- [PublicInterfaces.md](Documentation/PublicInterfaces.md) — Supported public API, usage and integration patterns. Read before changes affecting this subject.
- [APIReference.md](Documentation/APIReference.md) — Source-linked declaration reference and signatures. Read before changes affecting this subject.
- [Testing.md](Documentation/Testing.md) — Verification scope, regression coverage and limitations. Read before changes affecting this subject.
- [FutureArchitecture.md](Documentation/FutureArchitecture.md) — Proposed direction and boundaries; not implemented guarantees. Read before changes affecting this subject.
- [Explorer.md](Documentation/Explorer.md) — Read before changing the reusable views, device reports or assistant permissions.
- [PowerCapabilities.md](Documentation/PowerCapabilities.md) — Read before editing property feedback, calibrated controls, Cube wiring or stop order.
- [Facilities.md](Documentation/Facilities.md) — Read before changing registration, identity or lifecycle.
- [DeviceProperty.md](Documentation/DeviceProperty.md) — Static device address declaration and per-device property construction with the macro. Read before changes affecting this subject.

Keep the root README documentation links, domain problem and applicable feature guides synchronized with supported behavior. Update umbrella documents only when the corresponding cross-package contract changes. Distinguish supported behavior, proposed architecture and verification evidence.

## Package-specific guidance

Follow the shared [repository instructions](../../AGENTS.md). Use tabs for indentation.

- Keep CoreBluetooth discovery, connection, identity and communication in Sources/IoTByJove/Transports/BLE and Bonjour discovery in Transports/Bonjour. Keep shared discovery contracts and binary codecs in Core. Keep vendor references out of the base target and its tests.
- Keep vendor wire protocols in IoTVendors. Compose equipment in IoTFacilities. Keep reusable SwiftUI controls and SBJGauge in IoTFacilities; keep SBJStructuredAI in the sample app. Preserve typed scanner factories and test shared ownership, rediscovery and feedback continuity.
- Place product-specific wrappers in Sources/IoTVendors and their regression tests in IoTVendorsTests. Check SBJLego and Jove’s Landing when changing public contracts.
- Keep addressing, control and feedback independent of CoreBluetooth. Use SBJLocalization for clamping and UUID conversion. Keep RFID models independent of the reader adapter.
- Preserve hardware-verified wire bytes, timing, ordering, calibration and feedback semantics. Characterize existing behavior before changing it. Record any hardware checks that remain outstanding.
- Defer consumer migrations. Treat SBJLego and Jove’s Landing as references for a future application rewrite.
