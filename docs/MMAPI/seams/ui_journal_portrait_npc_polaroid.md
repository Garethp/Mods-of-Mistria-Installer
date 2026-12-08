# Seam: ui_journal_portrait_npc_polaroid

Routes the NPC polaroid's portrait through a filter.

`ui_journal_portrait_npc_polaroid` is a **template seam** (`op = "filter"`). It feeds [ui.journal_portrait](../hooks/ui.journal_portrait.md). Mod authors never write seams. You register handlers for the hooks they dispatch. See [Seams](../SEAMS.md).

## Placement

| | |
| --- | --- |
| **File** | `gml/scripts/UI/Anchor/anchor_utils.gml` |
| **Locator** | pristine context between the `portrait_sprite` lookup and the `self.portrait.set_sprite(portrait_sprite)` chain |
| **Op** | `filter` |
| **Feeds** | [`ui.journal_portrait`](../hooks/ui.journal_portrait.md) |
| **Value filtered** | `portrait_sprite`, the `neutral` portrait the lookup resolved |
| **ctx built** | `{ npc_id: npc, npc: NPCS[npc], source: "npc_polaroid" }` |
| **Marker** | `mmapi_ui_journal_portrait_npc_polaroid` |

## The Edit

`npc_polaroid_ui()` builds the NPC polaroid, the framed portrait on the journal's relationships page, and returns a struct of its nodes with a `set_to_npc` method. The method looks up the `neutral` portrait of the NPC's current outfit, falls back to the NPC's fallback outfit, and then sets the polaroid's sprite node and background color. The generated dispatch lands between the lookup and the `set_sprite` chain. It reassigns `portrait_sprite = mmapi_apply_filters("ui.journal_portrait", portrait_sprite, { npc_id: npc, npc: NPCS[npc], source: "npc_polaroid" })` in the uniform try/catch shape, so the value handlers return is the one the node receives.

The method is an unnamed function, so the seam is located by pristine context, which also pins the `set_sprite` call the value feeds. Inside the method `npc` is the `NpcId` it was called with, which is why the ctx names that value `npc_id` and carries the `Npc` data struct as `npc`. The position and background color lines below the dispatch are untouched, so the polaroid draws the filtered sprite at the NPC's `journal_portrait_offset`.

`RelationshipsMenu` is the only caller of `npc_polaroid_ui()`, and it keeps the returned struct as its `polaroid` field. Its `set_to_npc_id()` runs once as the last statement of the constructor, for `NpcId.Adeline`, and once for each tap on a met NPC's row. The source is named for the polaroid and not for that menu, because the polaroid is the site the seam patches. With zero handlers the filter returns `portrait_sprite` unchanged.

## See Also

- [ui.journal_portrait](../hooks/ui.journal_portrait.md) - This is the hook this seam dispatches.
- [ui_journal_portrait_gossip_card](ui_journal_portrait_gossip_card.md) - This is the `ui.journal_portrait` site on a gossip card as it is built.
- [ui_journal_portrait_gossip_reveal](ui_journal_portrait_gossip_reveal.md) - This is the `ui.journal_portrait` site at the end of the gift sequence.
- [ui_relationship_row_built](ui_relationship_row_built.md) - This is the emit for each NPC row of the same page.
