# Hook: audio.play_guard

Block any sound before it plays.

`audio.play_guard` is a **guard** hook. Register a callback with `mmapi_guard`. See [Hooks](../HOOKS.md) for how registration and dispatch work.

## Contract

Fires at the top of `TANGO.play(asset_name, ...)`, before the sound starts. Return `false` to suppress the sound (`play` returns `undefined`). Every other return allows. This guard fires once per `TANGO.play` call. Music and ambience start through that call too, so the guard also sees asset names under `Music/` and `Ambience/`.

A spirit projectile (`obj_monster_spirit_projectile`) calls `TANGO.play` for its loop sound on every unpaused frame on which `TANGO.instance_alive()` returns `false` for that loop, and an enchantern (`obj_monster_enchantern`) does the same in `EnchanternState.Charge`. A vetoed play returns `undefined`, and `TANGO.instance_alive(undefined)` returns `false`, so while a handler vetoes one of those loops, this guard fires on every unpaused frame for that instance.

| | |
| --- | --- |
| **Fires** | At the top of `TANGO.play(asset_name, ...)`, before the sound starts. |
| **ctx** | `{ asset_name }` |
| **Kind contract** | Only the Boolean value `false` vetoes. Every other return allows. Guards fail open: a callback that throws counts as allow. |

### The ctx struct

- `asset_name` - the sound's TANGO asset path, exactly as the engine passed it to `play()`, e.g. `"SoundEffects/Entrances/LadderDescend"`.

## Usage

```gml
// audio.play_guard is a GUARD: return Boolean false to block it;
// every other return allows. Guards fail OPEN - if your handler crashes, the action happens.
function quiet_farm_audio_play_guard(_ctx) {
    // _ctx is { asset_name }.
    //   .asset_name - the sound's TANGO asset path.
    if (!__quiet_farm_runtime().enabled) return undefined;
    // if (<your condition>) {
    //     return false; // veto - the engine then runs: return undefined;
    // }
    return undefined; // allow everything else
}

// inside your latched register function (see Mod Anatomy):
mmapi_guard("audio.play_guard", quiet_farm_audio_play_guard);
```

## Interactions

- The player's footstep sound reaches this guard only while the Play Footstep Sounds setting is on, and only at a position that has a footstep kind. Otherwise the engine skips its `TANGO.play` call, so a handler that matches footstep asset names here misses those footsteps. The same sound assets also play for other characters, so an asset name does not single out the player. [player.footstep](player.footstep.md) fires for every footstep of the player, whatever the setting.

## Engine Wiring

- Seam [`audio_play_guard`](../seams/audio_play_guard.md) dispatches from `gml/scripts/Tango.gml`, at the head of `play()`. On veto the engine runs `return undefined;`.

## See Also

- [audio.music_selector](audio.music_selector.md) - Swap the dungeon biome music track.
- [player.footstep](player.footstep.md) - Know every footstep the player takes, whether or not its sound plays.
