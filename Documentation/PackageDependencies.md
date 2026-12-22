# Package dependencies

Arrows point from a package to its direct local dependencies. This graph describes package manifests, not the conceptual semantic hierarchy. External build dependencies (such as SwiftSyntax), framework imports and target-level details are omitted. The group represents all seventeen local packages. The [umbrella manifest](../Package.swift) selects the `IoTByJove` product. Select `IoTVendors` directly from the [same package](../Packages/IoTByJove/README.md) for vendor support. Select `IoTFacilities` for the facility repository. IoTFacilities depends on the base, IoTVendors, SBJLocalization, SBJStructure and SBJGauge. IoTAI depends on IoTFacilities and IoTVendors, and integrates SBJStructuredAI on supported platforms. IoTAITests directly exercises SBJStructuredSemantics with real facility models. IoTByJove uses Swift Collections at runtime and SwiftSyntax for its compiler plugin.

```mermaid
flowchart TD
    F["SBJFoundation — Umbrella"]
    subgraph P["Local libraries aggregated by SBJFoundation"]
        IoTByJove["IoTByJove — device discovery and control"]
        SBJCamera["SBJCamera<br/>Camera capture"]
        SBJDocuments["SBJDocuments<br/>Document lifecycle"]
        SBJFileResources["SBJFileResources<br/>Files and resources"]
        SBJHelp["SBJHelp<br/>Contextual help"]
        SBJImaging["SBJImaging<br/>Media workflows"]
        SBJGauge["SBJGauge<br/>Gauges and controls"]
        SBJLayout["SBJLayout<br/>Print and pagination"]
        SBJLocalization["SBJLocalization<br/>Business meaning"]
        SBJLocation["SBJLocation<br/>Location measurements"]
        SBJStructure["SBJStructure<br/>Typed structure"]
        SBJStructuredAI["SBJStructuredAI<br/>Model interaction"]
        SBJStructuredEditor["SBJStructuredEditor<br/>Generated forms"]
        SBJStructuredReport["SBJStructuredReport<br/>Definition reports"]
        SBJStructuredSemantics["SBJStructuredSemantics<br/>Human concepts"]
        SBJTags["SBJTags<br/>Tagging"]
        SBJUIVocabulary["SBJUIVocabulary<br/>Reusable controls"]
    end
    F --> P
    IoTByJove --> SBJLocalization
    IoTByJove --> SBJStructure
    IoTByJove --> SBJGauge
    IoTByJove --> SBJStructuredAI
    IoTByJove --> SBJStructuredSemantics
    SBJCamera --> SBJLocalization
    SBJDocuments --> SBJLocalization
    SBJDocuments --> SBJFileResources
    SBJFileResources --> SBJLocalization
    SBJHelp --> SBJLocalization
    SBJHelp --> SBJFileResources
    SBJImaging --> SBJCamera
    SBJImaging --> SBJLocation
    SBJImaging --> SBJLocalization
    SBJImaging --> SBJFileResources
    SBJImaging --> SBJStructure
    SBJImaging --> SBJDocuments
    SBJImaging --> SBJUIVocabulary
    SBJImaging --> SBJHelp
    SBJImaging --> SBJTags
    SBJGauge --> SBJLocalization
    SBJLayout --> SBJLocalization
    SBJLayout --> SBJFileResources
    SBJLayout --> SBJStructure
    SBJLayout --> SBJUIVocabulary
    SBJLocation --> SBJLocalization
    SBJStructure --> SBJLocalization
    SBJStructuredAI --> SBJLocalization
    SBJStructuredAI --> SBJStructure
    SBJStructuredAI --> SBJUIVocabulary
    SBJStructuredEditor --> SBJLocalization
    SBJStructuredEditor --> SBJFileResources
    SBJStructuredEditor --> SBJStructure
    SBJStructuredEditor --> SBJUIVocabulary
    SBJStructuredEditor --> SBJLayout
    SBJStructuredEditor --> SBJHelp
    SBJStructuredEditor --> SBJStructuredReport
    SBJStructuredReport --> SBJLocalization
    SBJStructuredReport --> SBJStructure
    SBJStructuredReport --> SBJUIVocabulary
    SBJStructuredReport --> SBJLayout
    SBJStructuredSemantics --> SBJLocalization
    SBJStructuredSemantics --> SBJStructure
    SBJStructuredAI --> SBJStructuredSemantics
    SBJTags --> SBJLocalization
    SBJTags --> SBJDocuments
    SBJTags --> SBJUIVocabulary
    SBJTags --> SBJFileResources
    SBJTags --> SBJHelp
    SBJTags --> SBJStructure
    SBJTags --> SBJLayout
    SBJUIVocabulary --> SBJLocalization
    SBJUIVocabulary --> SBJFileResources
    SBJUIVocabulary --> SBJStructure
```

## Maintenance

Update this diagram whenever a local package dependency is added or removed. Check the actual `Package.swift` files rather than inferring dependencies from the semantic hierarchy. Keep the umbrella manifest and workspace test membership synchronized with the package inventory.

SBJStructuredSemantics depends on SBJLocalization and SBJStructure. SBJStructuredAI now depends on SBJStructuredSemantics, as described in the [semantic hierarchy](SemanticHierarchy.md). Swift encoding and structural search remain in SBJStructure pending architectural review.

## Direct dependencies

| Package | Local dependencies |
| --- | --- |
| IoTByJove | SBJLocalization, SBJStructure, SBJGauge, SBJStructuredAI, SBJStructuredSemantics (tests) |
| SBJCamera | SBJLocalization |
| SBJDocuments | SBJLocalization, SBJFileResources |
| SBJFileResources | SBJLocalization |
| SBJHelp | SBJLocalization, SBJFileResources |
| SBJImaging | SBJCamera, SBJLocation, SBJLocalization, SBJFileResources, SBJStructure, SBJDocuments, SBJUIVocabulary, SBJHelp, SBJTags |
| SBJGauge | SBJLocalization |
| SBJLayout | SBJLocalization |, SBJFileResources, SBJStructure, SBJUIVocabulary |
| SBJLocalization | None |
| SBJLocation | SBJLocalization |
| SBJStructure | SBJLocalization |
| SBJStructuredAI | SBJLocalization, SBJStructure, SBJUIVocabulary, SBJStructuredSemantics |
| SBJStructuredEditor | SBJLocalization, SBJFileResources, SBJStructure, SBJUIVocabulary, SBJLayout, SBJHelp, SBJStructuredReport |
| SBJStructuredReport | SBJLocalization, SBJStructure, SBJUIVocabulary, SBJLayout |
| SBJStructuredSemantics | SBJLocalization, SBJStructure |
| SBJTags | SBJLocalization, SBJDocuments, SBJUIVocabulary, SBJFileResources, SBJHelp, SBJStructure, SBJLayout |
| SBJUIVocabulary | SBJLocalization, SBJFileResources, SBJStructure |
