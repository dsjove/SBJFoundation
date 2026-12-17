# SBJLayout — domain problems

## Export should not become a second UI engineering department

The product owner asks for a printable character sheet. The first PDF can use fixed coordinates. A later publisher template has more fields, localization produces longer labels, and QA adds a generated model definition report. Separate teams independently implement fitting, table widths, headers and pagination. Adding an inventory field now requires several templates to be repaired; a page-break bug can affect each report differently.

SBJLayout separates layout concerns from the data and business purpose of the document. Shared measurement, composable renderables, grids, tracks, directive-driven pagination and PDF hosting give developers a common way to address recurring output problems. An interactive PDF widget is not a SwiftUI control, and a definition report is not a character sheet. They can nevertheless share output infrastructure. Product and design still decide which content is included and where breaks are appropriate.

A consistent product does not need identical printed templates; it needs predictable rendering, readable content and a deliberate relationship between the information displayed on screen and the information selected for export. For a single fixed page, direct drawing may be simpler. When another team owns a variable-length export, compare the amount of sizing and pagination code it must write and maintain. QA should inspect actual PDFs with long localized labels, nested rows, different units and margins, and content that falls across page boundaries. A layout engine neither translates text nor determines business disclosure. The investment lets the company spend its print expertise on shared mechanics instead of repeatedly discovering the same edge cases.

The examples refer to the [shared development domain](../../../Documentation/DomainExample.md). For supported interfaces and implementation details, see the [package overview](../README.md) and its detailed guides.
