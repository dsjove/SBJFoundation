# SBJLocation — domain problems

## Let privacy and platform concerns have a defined owner

Suppose product proposes recording the real-world venue of a session in the character app, and another company product needs physical location too. The first team embeds a Core Location manager in a screen, the second in a persistence object, and the third tests only with a live device. All must independently account for unavailable readings, permission states and changes to platform behavior. The privacy reviewer and QA inherit several slightly different lifecycles.

SBJLocation offers a shared provider boundary and a Codable location measurement independent of a live manager. Acquisition behavior can be reused while business data remains free of the sensor's lifecycle. The host decides when to request access, what consent is necessary and whether a measurement is still useful. No fix or a stale fix is not a venue to invent. Fictional campaign map coordinates belong to a different domain and do not need a real-world provider.

Where more than one feature uses acquisition, the customer should encounter a coherent distinction between available, unavailable and outdated measurements rather than incompatible fallback behavior. A manually entered venue requires no acquisition library at all. If several features actually need location, reuse reduces repeated platform and test work. Verify authorization, updates, unavailable states, serialized measurements and privacy configuration on intended devices. The company still decides whether it should collect location in the first place.

The examples refer to the [shared development domain](../../../Documentation/DomainExample.md). For supported interfaces and implementation details, see the [package overview](../README.md) and its detailed guides.
