# Seam: ui_journal_portrait_gossip_card

Routes each gossip card's portrait through a filter as the card is built.

`ui_journal_portrait_gossip_card` is a **template seam** (`op = "filter"`). It feeds [ui.journal_portrait](../hooks/ui.journal_portrait.md). Mod authors never write seams. You register handlers for the hooks they dispatch. See [Seams](../SEAMS.md).

## Placement

| | |
| --- | --- |
| **File** | `gml/scripts/GossipMenu.gml` |
| **Locator** | structural target: `create_card`, at after `var portrait_sprite = NPCS[selection.npc].wardrobe.outfit_current.portraits.get("neutral") ?? NPCS[selection.npc].wardrobe.outfits.get(proto.fallback_outfit).portraits.get("neutral");` |
| **Op** | `filter` |
| **Feeds** | [`ui.journal_portrait`](../hooks/ui.journal_portrait.md) |
| **Value filtered** | `portrait_sprite`, the `neutral` portrait the lookup resolved |
| **ctx built** | `{ npc_id: selection.npc, npc: NPCS[selection.npc], source: "gossip_card" }` |
| **Marker** | `mmapi_ui_journal_portrait_gossip_card` |

## The Edit

`GossipMenu.create_card()` builds one gossip card, and the card carries the same framed portrait the NPC polaroid shows. Its first statements read the NPC's `journal_portrait_offset` and background color and look up the `neutral` portrait, with the same fallback outfit rule. The generated dispatch lands right after that lookup and before the card's nodes are built. It reassigns `portrait_sprite = mmapi_apply_filters("ui.journal_portrait", portrait_sprite, { npc_id: selection.npc, npc: NPCS[selection.npc], source: "gossip_card" })` in the uniform try/catch shape, so the value handlers return is the one the card's portrait node receives.

`create_card()` has two callers. `display_selections()` calls it once per offered selection, and `display_gift_sequence()` calls it once more for the card of the selection the player picked. The chain `display_gift_sequence()` then starts replaces that card's portrait at its last step, which is the site of [ui_journal_portrait_gossip_reveal](ui_journal_portrait_gossip_reveal.md). With zero handlers the filter returns `portrait_sprite` unchanged.

## See Also

- [ui.journal_portrait](../hooks/ui.journal_portrait.md) - This is the hook this seam dispatches.
- [ui_journal_portrait_npc_polaroid](ui_journal_portrait_npc_polaroid.md) - This is the `ui.journal_portrait` site on the NPC polaroid.
- [ui_journal_portrait_gossip_reveal](ui_journal_portrait_gossip_reveal.md) - This is the `ui.journal_portrait` site at the end of the gift sequence.
- [gossip_selections](gossip_selections.md) - This is the wrap that filters which NPCs get a card.
