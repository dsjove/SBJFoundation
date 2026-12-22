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
- [Transport architecture](Documentation/IoTByJove/Architecture.md) and [Public interfaces](Documentation/IoTByJove/PublicInterfaces.md) — Read before changes to transport ownership or public behavior.
- [DeviceProperty](Documentation/IoTByJove/DeviceProperty.md) — Read before address factory or plugin changes.
- [Vendor adapters](Documentation/IoTVendors/VendorAdapters.md), [Circuit Cubes protocol](Documentation/IoTVendors/Circuit%20Cubes.pdf) and [Vendor testing](Documentation/IoTVendors/Testing.md) — Read before modifying adapter framing, timing, feedback or acceptance.
- [Facilities](Documentation/IoTFacilities/Facilities.md) — Read before registration, identity or lifecycle changes.
- [Power capabilities](Documentation/IoTFacilities/PowerCapabilities.md) and [Power Functions](Documentation/IoTFacilities/PowerFunctions.md) — Read before calibration, wiring, RFID routing or stop changes.
- [Presentation](Documentation/IoTFacilities/Presentation.md) — Read before editing reusable control and inspection views.
- [Assistant integration](Documentation/IoTAI/AI.md) — Read before changing assistant projections, permissions or reviewed routing.
- [Explorer](Documentation/IoTExplorer/Explorer.md) — Read before modifying application integration or persistence.
- [Testing](Documentation/Testing.md) and the relevant [transport](Documentation/IoTByJove/Testing.md), [facilities](Documentation/IoTFacilities/Testing.md), [AI](Documentation/IoTAI/Testing.md) or [Explorer](Documentation/IoTExplorer/Testing.md) guide — Read before changing tests or acceptance.
- [Future architecture](Documentation/FutureArchitecture.md) — Read when changing proposed boundaries; these are not implemented guarantees.

Keep the root README documentation links, domain problem and applicable feature guides synchronized with supported behavior. Update umbrella documents only when the corresponding cross-package contract changes. Distinguish supported behavior, proposed architecture and verification evidence.

## Package-specific guidance

Keep permanent documentation in target-named subdirectories under Documentation, with cross-target guidance at its root. Keep sample composition domain-neutral. Treat IoT Explorer as the hands-on acceptance test for the public API and real operations; keep automated regressions in the owning framework test targets, not in an Explorer test target. Preserve deployed transport identities independently of display names.

- Keep CoreBluetooth discovery, connection, identity and communication in Sources/IoTByJove/Transports/BLE and Bonjour discovery in Transports/Bonjour. Keep shared discovery contracts and binary codecs in Core. Keep vendor references out of the base target and its tests. Declare recognized Bluetooth SIG assigned numbers as typed BLE identities; do not add vendor or application UUID assignments to the transport.
- Keep vendor wire protocols and their structural constraints and nomenclature in IoTVendors. Preserve explicit requests and read-only reported registers; structural discovery must not create a second hardware write path. Compose equipment in IoTFacilities using typed component roles and shared connection leases. Keep composition resolution free of I/O and invalidate dependent entries before removing their source components. Keep reusable equipment controls and SBJGauge in IoTFacilities. Keep only information-source integration and reusable assistant presentation in IoTAI. Reuse shared structural traversal, semantic navigation and AI lifecycle contracts; do not add parallel schemas or command review machinery. Declare operations and nomenclature at their owning layer. The host owns permissions, lifecycle and device operations; the base and vendor layers must not depend on AI. Preserve typed scanner factories and test shared ownership, rediscovery and feedback continuity.
- Place product-specific wrappers in Sources/IoTVendors and their regression tests in IoTVendorsTests. Check SBJLego and Jove’s Landing when changing public contracts.
- Keep addressing, control and feedback independent of CoreBluetooth. Use SBJLocalization for clamping, nomenclature and UUID conversion; use SBJStructure for transport value and live-model metadata and explicit validation. Opt live resource owners out of equivalence when identity or command history cannot be meaningfully compared. Use default content semantics for data and component models; override or opt out only when absence, state or opaque ownership makes content classification misleading. Keep explicit validation. Read [Structural modeling](Documentation/StructuralModeling.md) before changing annotations. Use convention-based static nomenclature and type defaults, with explicit titles only for domain meaning or shared vocabulary. Do not turn a structural descriptor into authority to issue hardware operations. Keep RFID models independent of the reader adapter.
- Preserve hardware-verified wire bytes, timing, ordering, calibration and feedback semantics. Characterize existing behavior before changing it. Record any hardware checks that remain outstanding.
- Defer consumer migrations. Treat SBJLego and Jove’s Landing as references for a future application rewrite.
