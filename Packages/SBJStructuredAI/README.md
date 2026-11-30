# SBJStructuredAI

Explore natural-language interaction with annotated SBJStructure models without coupling the host UI to Apple Foundation Models. This is a prototype: current sessions receive the declared YAML hierarchy; live-value and mutation tools are not registered.

## Example

```swift
let assistant = SBJAIAvailability.makeAssistant(
    snapshot: { currentDocument },
    domainInstructions: "The business domain is an inventory."
)
assistant?.prewarm()
```
Here `currentDocument` is the host's optional `SBJAssistantDocument` snapshot. Call from the main actor. The current build supplies the declared hierarchy only; live reads and mutations are disabled.

## Documentation

- [Public interfaces](Documentation/PublicInterfaces.md)
- [Architecture](Documentation/Architecture.md)
- [API reference](Documentation/APIReference.md)
