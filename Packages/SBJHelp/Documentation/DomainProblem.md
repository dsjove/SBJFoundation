# SBJHelp — domain problems

## Help authors should not have to reverse-engineer the application

The analyst changes the readiness rule. The product team updates the requirement, a developer changes validation, a designer changes the field hint and the technical writer revises several pages. Meanwhile the localization group has four descriptions of the same concept to translate and support links to an older explanation. When every feature also implements its own help viewer and navigation, a shared presentation correction turns into another round of feature-team work.

SBJHelp provides contextual help presentation and a rendering pipeline resolving bundled content, registered application metadata, nomenclature and symbols. Resource conventions and a shared stylesheet let writers focus on explanations and developers on application behavior. The canonical domain meaning can be reused instead of maintaining it as independent HTML text in each location. Product-specific instructions still belong to their authors; a renderer cannot infer missing rules or establish that the prose matches validation.

The result for the user is coherent guidance and terminology across the application, even when different authors own contextual instructions. A rule should not change meaning when the user opens Help. One static help view may be cheaper to build directly. When the company has several feature teams or products, reuse can reduce inconsistent terminology, repeated viewer work and maintenance handoffs. A useful test is to revise a shared concept's explanation and review the UI and help in the same build, along with missing-resource and navigation behavior on target platforms. Help is not a second executable rules engine or a source of edit authorization.

The examples refer to the [shared development domain](../../../Documentation/DomainExample.md). For supported interfaces and implementation details, see the [package overview](../README.md) and its detailed guides.
