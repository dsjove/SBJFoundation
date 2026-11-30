# Architecture

Resource lookup belongs to SBJFileResources. `SBJHelpConfiguration` supplies application information, symbols, nomenclature and shared content. `SBJHelpTemplateRenderer` expands templates without owning navigation. Format-specific presenters implement `SBJHelpContentPresenter`; the sheet selects a presenter. Link/button/trigger views manage visibility and first-use presentation. Application help authors own trusted content; SBJLocalization owns its shared semantic vocabulary.

## Package dependencies

[SBJLocalization](../../SBJLocalization/README.md), [SBJFileResources](../../SBJFileResources/README.md)

See [Public interfaces](PublicInterfaces.md) for usage and [API reference](APIReference.md) for source declarations.
