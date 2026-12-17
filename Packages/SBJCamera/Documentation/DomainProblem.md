# SBJCamera — domain problems

## A small feature can create a surprising number of platform obligations

The character app's portrait team adds camera capture. Another feature team is asked to photograph handwritten references. Each can write a native picker and meet its initial requirements. But if those teams independently own platform checks, permission handling, cancellation and image conversion, the company now has multiple camera implementations to review, support and update. When an OS change or privacy issue is discovered, each team must fix its copy. Even incidental image re-encoding can change what is saved.

SBJCamera gives those teams a capture facade that selects a supported native or AVFoundation path and returns encoded bytes with their type. Specialized workflows can use lower-level capture and front-camera illumination where appropriate. The teams can concentrate on the different portrait and attachment workflows while sharing the common mechanics. The host still supplies privacy descriptions, permission UX and storage policy; available hardware is not permission to use it. System-picker options do not silently apply to custom AVFoundation capture.

For the customer, cancellation, unavailable capture and successful attachment acquisition should have coherent outcomes regardless of which feature initiated capture, even when native platform presentation differs. For one feature on one platform, using the native picker directly is probably sufficient. When the company introduces a second capture workflow or platform, compare how much capture code and QA must be repeated. Test cancellation, permission denial and media type handling across applicable paths, including that a cancelled replacement does not erase an existing attachment. Verify supported devices separately. There is no implied OCR or game-specific image interpretation.

The examples refer to the [shared development domain](../../../Documentation/DomainExample.md). For supported interfaces and implementation details, see the [package overview](../README.md) and its detailed guides.
