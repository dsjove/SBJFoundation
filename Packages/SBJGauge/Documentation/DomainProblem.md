# Consistent readings across screens

In the [character sheet product](../../../Documentation/DomainExample.md), the encounter screen shows a character’s remaining stamina. The editor lets a player adjust it. A watch screen has room for a small dial and a number. All three teams agree that stamina ranges from zero to ten.

One team uses a clock face, where ten and zero share a position. Another rounds the number after dragging. A third hides every other label and accidentally drops the last tick. QA receives a report that a fully rested character looks exhausted. The rule is correct. Each screen made a separate decision about how to map that rule onto a display.

The product team can choose a partial arc with distinct endpoints, a common increment and a numeric accessibility value. The screens can then share those decisions and adapt their layouts independently. QA can verify the mapping once and check each screen for legibility and interaction.

The character model still decides whether a change is legal and what happens when equipment changes the maximum. The app supplies the current range and responds to input. For a simple progress bar the system control already covers the requirement and costs less to maintain.

[Package overview](../README.md) · [Implementation boundaries](Architecture.md)
