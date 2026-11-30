# Architecture

The dependency root owns semantic declarations (`SBJNomenclature`, nomenclature sets, symbols), runtime text presentation and accessibility composition, invariant/content/comparison contracts, search and general formatting. Static declaration metadata is separate from instance presentation; UI and rendering consumers choose how to use the semantics. There is no implemented universal context resolver: see [Future Architecture](FutureArchitecture.md). Application and generic utility adapters do not depend on higher SBJ packages.

## Package dependencies

No other SBJ package declared as a direct dependency.

See [Public interfaces](PublicInterfaces.md) for usage and [API reference](APIReference.md) for source declarations.
