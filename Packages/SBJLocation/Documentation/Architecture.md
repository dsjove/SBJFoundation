# Architecture

`LocationFactory` creates the Core Location-backed `LocationProvider`. Authorization and acquisition are provider concerns; the caller retains the provider and observation token. `LocationValue` is a separate Codable measurement, allowing persistence without retaining a live location service. Localization supplies meaningful-content semantics; application-specific accuracy and age policy belong to the host.

## Package dependencies

[SBJLocalization](../../SBJLocalization/README.md)

See [Public interfaces](PublicInterfaces.md) for usage and [API reference](APIReference.md) for source declarations.
