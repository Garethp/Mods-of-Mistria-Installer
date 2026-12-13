# Hook: spells.can_cast

Take over whether a spell can be cast.

`spells.can_cast` is an **override** hook. Register a callback with `mmapi_override`. See [Hooks](../HOOKS.md) for how registration and dispatch work. This override is **claim-scoped**: many mods may register, but return `undefined` for targets you do not own. Any non-`undefined` return claims the whole interaction.

## Contract

Fires at the top of `can_cast_spell()`. ctx is the spell id. Return a non-`undefined` value to replace the entire can-cast result. `undefined` defers to the normal checks, including the mana test, which [spells.cost](spells.cost.md) filters. A claim skips every engine check, so `true` here makes the spell castable regardless of mana.

Two engine sites call `can_cast_spell()`, and both pass the pinned spell. The HUD's spell pin calls it on every frame on which the HUD is set to show. The engine sets the HUD to hide while `MIST.is_running()` is true, while `ARI.end_of_day_status` is set, or while an open menu has `hides_hud` set, and a [ui.hud_should_show](ui.hud_should_show.md) handler can change that answer. `PlayerState.Default` calls it on every step on which no animal is carried, unless that step ends first for a faint, a death, a menu opening, or a mount.

| | |
| --- | --- |
| **Fires** | At the top of `can_cast_spell(spell)`, before any engine check runs. |
| **ctx** | The spell id. |
| **Kind contract** | The first callback to return a non-`undefined` value replaces the engine's behavior. Return `undefined` to defer. |

### The ctx parameter

- This is the spell id being tested, the `spell` argument `can_cast_spell()` received.

> [!IMPORTANT]
> Hot path. This override fires up to once per frame for the HUD's spell pin, and up to once more on every step of `PlayerState.Default`, while a spell is pinned. Make the callback's first check its cheapest early-exit.

## Usage

```gml
// spells.can_cast is an OVERRIDE: return a value to replace the game's whole
// answer; return undefined to let the game (or another mod) decide.
function arcane_license_spells_can_cast(_ctx) {
    // _ctx is the spell id being tested.
    // HOT PATH: up to once per frame, and up to once more per step of
    // PlayerState.Default, while a spell is pinned. Make your first check the
    // cheapest one and get out early.
    if (!__arcane_license_runtime().enabled) return undefined;
    // if (!arcane_license_owns(_ctx)) return undefined; // defer: not ours   [claim-scoped]
    // return true; // castable regardless of mana or any engine check
    return undefined;
}

mmapi_override("spells.can_cast", arcane_license_spells_can_cast);
```

## Engine Wiring

- Seam [`spells_can_cast`](../seams/spells_can_cast.md) dispatches from `gml/scripts/Spells.gml`, at the head of `can_cast_spell(spell)`. A non-`undefined` override return becomes `can_cast_spell`'s return value.

## See Also

- [spells.cast](spells.cast.md) - Replace the cast itself.
- [spells.cost](spells.cost.md) - Change the mana cost the deferred-to engine check reads.
- [spells.cast_done](spells.cast_done.md) - Know when a spell cast completes.
