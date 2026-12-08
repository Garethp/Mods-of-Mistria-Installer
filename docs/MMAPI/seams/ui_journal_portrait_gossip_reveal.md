# Seam: ui_journal_portrait_gossip_reveal

Routes the portrait the gift sequence puts on the picked gossip card through a filter.

`ui_journal_portrait_gossip_reveal` is a **template seam** (`op = "filter"`). It feeds [ui.journal_portrait](../hooks/ui.journal_portrait.md). Mod authors never write seams. You register handlers for the hooks they dispatch. See [Seams](../SEAMS.md).

## Placement

| | |
| --- | --- |
| **File** | `gml/scripts/GossipMenu.gml` |
| **Locator** | pristine context between the `gossip.portrait` lookup and `card.portrait.set_sprite(portrait_sprite)` |
| **Op** | `filter` |
| **Feeds** | [`ui.journal_portrait`](../hooks/ui.journal_portrait.md) |
| **Value filtered** | `portrait_sprite`, the current outfit's portrait for the NPC's `gossip.portrait` expression |
| **ctx built** | `{ npc_id: selection.npc, npc: npc, source: "gossip_reveal" }` |
| **Marker** | `mmapi_ui_journal_portrait_gossip_reveal` |

## The Edit

`GossipMenu.display_gift_sequence()` runs after the player picks a gossip card. It builds a card for the picked selection through `create_card()` and starts a chain that plays the `GossipGiftReveal` sound, fades the cover off the gift's icon, and slides the popup. The chain's last link replaces the card's portrait. It reads the expression name from the NPC's `gossip.portrait` fiddle field, looks that expression up in the NPC's current outfit, and passes the result to `card.portrait.set_sprite()`. The generated dispatch lands between the lookup and that call. It reassigns `portrait_sprite = mmapi_apply_filters("ui.journal_portrait", portrait_sprite, { npc_id: selection.npc, npc: npc, source: "gossip_reveal" })` in the uniform try/catch shape, so the value handlers return is the one the card's portrait node receives.

The link is an unnamed function, so the seam is located by pristine context, which also pins the `set_sprite` call the value feeds. Inside it `npc` is already the `Npc` data struct, so the ctx passes it as is and reads the `NpcId` from `selection.npc`. This lookup has no fallback outfit, unlike the `neutral` lookup at the other two sites, so the value is `undefined` when the current outfit has no portrait of that name. The engine then passes `undefined` to `card.portrait.set_sprite()`, which throws, and the game crashes unless a handler has returned a sprite.

The dispatch runs from the chain and not from the menu build. `GossipMenu.on_close()` cancels a running chain, so a menu that closes before the chain reaches its last link never dispatches here. With zero handlers the filter returns `portrait_sprite` unchanged.

## See Also

- [ui.journal_portrait](../hooks/ui.journal_portrait.md) - This is the hook this seam dispatches.
- [ui_journal_portrait_gossip_card](ui_journal_portrait_gossip_card.md) - This is the `ui.journal_portrait` site that builds the card this seam later changes.
- [ui_journal_portrait_npc_polaroid](ui_journal_portrait_npc_polaroid.md) - This is the `ui.journal_portrait` site on the NPC polaroid.
