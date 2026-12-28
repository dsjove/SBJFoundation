# SBJStructuredEditor — domain problems

## Model development should not wait for the final interface

Model engineers are ready to implement the character definition while the UX team is still working out navigation and visual design. QA wants to try incomplete drafts, nested equipment and read-only values. The usual choices are to wait for the UI, write temporary forms that will be discarded, or ask the model engineer to manipulate fixtures directly. Each temporary screen also has a chance to misrepresent the rules we want to test.

SBJStructuredEditor lets the team put the same structural declaration on screen: appropriate controls for types, annotations, contextual names, help and accessibility, optional and collection handling, read-only projection, search and diagnostics. Model developers can exercise their work, QA can investigate data, and UX can continue its work independently. The generated editor can also be a maintenance interface or a product feature where appropriate. It does not need to be the production character sheet.

## Reuse individual fields even in a bespoke design

The finished sheet may be quite carefully designed. The team should not have to choose between that design and all the benefits of declared metadata. A custom screen can place a public SBJEditField bound to a root and writable key path and let it obtain the property's metadata through the same default rendering path as the full editor.

Imagine QA finds that an integer field accepts a value outside its permitted range. Rather than opening separate tickets for the development editor, production sheet and maintenance screen, the model engineer can add the appropriate integer range annotation. The metadata-driven field can automatically use a range-aware numeric input and stepper wherever the default field composition is used. The UI team does not have to copy that range into another control. Exact-type registrations, whole-row replacements and proposal transforms allow specialized presentation; a hand-configured field or override that bypasses the common path must preserve the contract deliberately. The public field composition is the reusable boundary, not every internal numeric control.

This is not a replacement for model validation. A cross-field rule still requires executable validation; approval and persistence remain the host's responsibility. Comparison involving shared mutable references requires an independent snapshot supplied by the host.

## Spend UI effort on what is distinctive

When another property becomes read-only or a collection grows a new member type, a generic inspection tool can reflect the model without a new bespoke screen for every case. The custom sheet can keep its intentional layout. Shared diagnostics and comparison also reduce the cost of discovering which values changed instead of requiring every feature team to build a separate inspector.

The customer should not discover different constraints or accessibility meanings because two screens were produced by different teams. Reusing the default field behavior gives us consistency without imposing a uniform screen layout. A straightforward fixed form can be cheaper than adopting a generic editor. For a changing schema, measure whether model testing can begin sooner and whether a single declaration change reaches the generated view and the relevant custom fields. Verify accessibility and the complete validation rules separately. The benefit is parallel work and lower maintenance, not a mandate to make every screen look alike.

The examples refer to the [shared development domain](../../../Documentation/DomainExample.md). For supported interfaces and implementation details, see the [package overview](../README.md) and its detailed guides.
