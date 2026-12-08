# Hook: ui.journal_portrait

Swap the portrait on an NPC's polaroid and gossip cards.

`ui.journal_portrait` is a **filter** hook. Register a callback with `mmapi_filter`. See [Hooks](../HOOKS.md) for how registration and dispatch work.

## Contract

Fires wherever the engine sets the portrait on an NPC polaroid or a gossip card, after the lookup and before the sprite node is set. The polaroid is the framed NPC portrait on the journal's relationships page. `npc_polaroid_ui()` builds it, and `RelationshipsMenu` keeps it as its `polaroid` field. A gossip card carries the same framed portrait. `ctx.source` names the dispatch site. The filtered value is the portrait sprite the engine looked up. ctx is `{ npc_id, npc, source }`. Return the replacement sprite, or `undefined` to keep the current value.

| | |
| --- | --- |
| **Fires** | Wherever the engine sets the portrait on an NPC polaroid or a gossip card, after the lookup and before the sprite node is set. |
| **Value** | The portrait sprite the engine looked up. The table below gives it for each site. |
| **ctx** | `{ npc_id, npc, source }` |
| **Kind contract** | The callback receives the current value and returns a replacement, or `undefined` to keep the current value. |

The table lists each site that dispatches, the value it carries, and how often it fires.

| `source` | Site | Value | Fires |
| --- | --- | --- | --- |
| `"npc_polaroid"` | The polaroid on the journal's relationships page. | The `neutral` portrait of the NPC's current outfit, or of the fallback outfit when the current outfit has none. | Once as the page is built, for `NpcId.Adeline`, the NPC the page opens on. Once more for each tap on a met NPC's row. |
| `"gossip_card"` | A gossip card as it is built. | The same `neutral` lookup. | Once per card built. That covers each card the gossip menu offers and the card `display_gift_sequence()` builds for the one the player picks. |
| `"gossip_reveal"` | The picked card, at the last step of `display_gift_sequence()`'s chain. | The current outfit's portrait for the expression the NPC's `gossip.portrait` fiddle field names. It has no fallback, so it is `undefined` when the outfit has no such portrait. The engine then passes `undefined` to the card and the game crashes, unless a handler returns a sprite. | Once per picked card. Never when the menu closes before the chain ends. |

> [!IMPORTANT]
> Return a sprite or `undefined`. The engine uses the returned value unchecked. A value that is not a sprite, such as a sprite's name in a string, crashes the game.

A portrait draws only while its atlas is loaded. The engine loads the current season's portrait atlas and unloads the previous season's. A portrait from another season's outfit therefore draws nothing, with no error, until `portrait_atlas_load()` loads its atlas. `sprite_get_atlas()` names a sprite's atlas.

The node shows the sprite's first frame at the NPC's `journal_portrait_offset`, inside a canvas clipped to the background sprite. The engine sets no speed on the node, so the portrait does not animate. The game's own NPC portraits all share one frame size, so another expression of the same NPC lines up with no change to the offset.

Dialogue portraits and date photos resolve their sprites elsewhere and never dispatch. The test suite's menu stress builds both menus, so handlers also fire there.

### The ctx struct

- `npc_id` - the `NpcId` of the NPC on the polaroid or the card.
- `npc` - that NPC's `Npc` data struct. `npc.wardrobe.outfit_current.portraits` is the `Map` of the current outfit's portraits by expression name.
- `source` - names the dispatch site: `"npc_polaroid"`, `"gossip_card"`, or `"gossip_reveal"`.

## Usage

```gml
// ui.journal_portrait is a FILTER: you receive (value, ctx) and return a
// replacement, or undefined to keep the game's value.
function sunny_photos_journal_portrait(_value, _ctx) {
    // _value is the portrait sprite the engine looked up.
    // _ctx is { npc_id, npc, source }.
    //   .npc_id - the NpcId of the NPC on the polaroid or the card.
    //   .npc    - that NPC's Npc data struct.
    //   .source - "npc_polaroid", "gossip_card", or "gossip_reveal".
    if (_value == undefined) return undefined; // test undefined BEFORE anything else
    if (_ctx.npc_id != NpcId.Celine) return undefined;

    // Leave the expression the gift sequence ends on to the engine.
    if (_ctx.source == "gossip_reveal") return undefined;

    // Another expression of the outfit the NPC is wearing, so its atlas is
    // loaded. get() returns undefined when the outfit has no such portrait,
    // and undefined keeps the game's value.
    return _ctx.npc.wardrobe.outfit_current.portraits.get("happy");
}

// inside your latched register function (see Mod Anatomy):
mmapi_filter("ui.journal_portrait", sunny_photos_journal_portrait);
```

## Interactions

- The polaroid's first dispatch comes from inside the menu constructor, after every [ui.relationship_row_built](ui.relationship_row_built.md) emit of that build and before the build's [ui.menu_opened](ui.menu_opened.md).
- The ctx of [ui.relationship_row_built](ui.relationship_row_built.md) has a field that is also named `portrait`. That field is the NPC sprite on a row of the page's list, which is a different node, and this hook never dispatches for it.
- [gossip.selections](gossip.selections.md) decides which NPCs the gossip menu offers, so it decides which NPCs dispatch at the two gossip sites.
- A handler that returns its sprite at `gossip_reveal` keeps the card's portrait through the gift sequence. A handler that returns `undefined` there lets the engine show the `gossip.portrait` expression, which is fiddle content.
- An outfit with no portrait for the NPC's `gossip.portrait` expression crashes the game at the end of the gift sequence, because the lookup there has no fallback.
- In an NPC's fiddle entry, `portraits` lists the outfits that have each expression. An outfit missing from the list for the `gossip.portrait` expression has no such portrait, so an NPC or an outfit a mod adds can crash the gift sequence.
- A handler that returns a sprite at `gossip_reveal` when the value is `undefined` prevents the crash at the end of the gift sequence.

## Engine Wiring

- Seam [`ui_journal_portrait_npc_polaroid`](../seams/ui_journal_portrait_npc_polaroid.md) dispatches from `gml/scripts/UI/Anchor/anchor_utils.gml`, in the `set_to_npc` method that `npc_polaroid_ui()` builds, between the portrait lookup and the polaroid node's `set_sprite` (`source: "npc_polaroid"`).
- Seam [`ui_journal_portrait_gossip_card`](../seams/ui_journal_portrait_gossip_card.md) dispatches from `gml/scripts/GossipMenu.gml`, in `create_card()`, right after the portrait lookup and before the card is built (`source: "gossip_card"`).
- Seam [`ui_journal_portrait_gossip_reveal`](../seams/ui_journal_portrait_gossip_reveal.md) dispatches from the same file, in the last step of `display_gift_sequence()`'s chain, between the `gossip.portrait` lookup and the card's `set_sprite` (`source: "gossip_reveal"`).

## See Also

- [ui.relationship_row_built](ui.relationship_row_built.md) - Add custom nodes to each NPC row in the relationships journal.
- [gossip.selections](gossip.selections.md) - Change which NPCs the day's gossip offers.
- [ui.menu_opened](ui.menu_opened.md) - Know the moment a menu opens.
- [ui.backplate_sprite](ui.backplate_sprite.md) - Swap the backplate sprites behind the mines menu and spell cards.
