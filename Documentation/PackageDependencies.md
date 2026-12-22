# Package dependencies

Arrows point from a package to its direct local manifest dependencies, including test-only dependencies. External packages and target-level details are omitted. The umbrella aggregates all local packages; select individual products as described in the [package index](../README.md).

```mermaid
flowchart TD
    IoTByJove["IoTByJove"]
    SBJCamera["SBJCamera"]
    SBJDocuments["SBJDocuments"]
    SBJFileResources["SBJFileResources"]
    SBJGauge["SBJGauge"]
    SBJHelp["SBJHelp"]
    SBJImaging["SBJImaging"]
    SBJLayout["SBJLayout"]
    SBJLocalization["SBJLocalization"]
    SBJLocation["SBJLocation"]
    SBJStructure["SBJStructure"]
    SBJStructuredAI["SBJStructuredAI"]
    SBJStructuredEditor["SBJStructuredEditor"]
    SBJStructuredReport["SBJStructuredReport"]
    SBJStructuredSemantics["SBJStructuredSemantics"]
    SBJTags["SBJTags"]
    SBJUIVocabulary["SBJUIVocabulary"]
    IoTByJove --> SBJLocalization
    IoTByJove --> SBJStructure
    IoTByJove --> SBJGauge
    IoTByJove --> SBJStructuredAI
    IoTByJove --> SBJStructuredSemantics
    SBJCamera --> SBJLocalization
    SBJDocuments --> SBJLocalization
    SBJDocuments --> SBJFileResources
    SBJFileResources --> SBJLocalization
    SBJGauge --> SBJLocalization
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
    SBJLayout --> SBJLocalization
    SBJLayout --> SBJFileResources
    SBJLayout --> SBJStructure
    SBJLayout --> SBJUIVocabulary
    SBJLocation --> SBJLocalization
    SBJStructure --> SBJLocalization
    SBJStructuredAI --> SBJLocalization
    SBJStructuredAI --> SBJStructure
    SBJStructuredAI --> SBJStructuredSemantics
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

The IoTByJove dependency on SBJStructuredSemantics is for tests. Consult the [IoT package architecture](../Packages/IoTByJove/Documentation/Architecture.md) for product-level relationships. The manifests are authoritative; update this diagram when local dependencies change.
