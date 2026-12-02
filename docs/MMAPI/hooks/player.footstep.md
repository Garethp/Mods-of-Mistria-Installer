# Hook: player.footstep

Know every footstep the player takes, whether or not its sound plays.

`player.footstep` is an **event** hook. Register a callback with `mmapi_on`. See [Hooks](../HOOKS.md) for how registration and dispatch work.

## Contract

Fires inside `try_play_footstep_at_position()` for every footstep of the player, right after the engine resolves the footstep kind at that position and before it plays the footstep's sound or spawns its particle. ctx is `{ owner, x, y, running, mount_cycle, landing, footstep_kind }`.

It fires whether or not the Play Footstep Sounds setting is on, because that setting gates only the sound.

| | |
| --- | --- |
| **Fires** | Inside `try_play_footstep_at_position()`, for every footstep of the player, after the footstep kind is resolved and before the sound and the particle. |
| **ctx** | `{ owner, x, y, running, mount_cycle, landing, footstep_kind }` |
| **Kind contract** | The callback observes the moment. Its return value is ignored. |

The movement that reaches this hook, and how often each fires.

| Movement | Fires |
| --- | --- |
| The player walks or runs. | Once per footstep. |
| The engine walks the player along a path, as a cutscene does. | Once per footstep. |
| The player walks out of a room. | Once per footstep. |
| The mount walks or runs. | Once per footstep of the mount. |
| A jump lands, on foot or mounted. | Once. |
| A jump lands in water. | Never. The player enters the Swim state. |
| A jump attack begins. | Never. The jump ends in `PlayerState.DownSmash` while the player is in the air. |
| A jump carries the player through a room exit. | Never. The landing starts the room exit. |
| The player swims. | Never. |
| The player rides out of a room. | Never during the exit. |
| The player's move is zero after collision. | Never, so walking into a wall is silent. |

### The ctx struct

- `owner` - the player instance. `owner.cardinal` is the player's facing, which the engine uses to orient the footstep's particle.
- `x`, `y` - the room position of the footstep in pixels. It is the player's position.
- `running` - whether the engine plays the running variant of the footstep.
- `mount_cycle` - a `MountCycle` value. It is `MountCycle.None` on foot, and `MountCycle.Front` or `MountCycle.Back` for a mount's footstep.
- `landing` - `true` when the footstep is the landing of a jump, and `false` for a footstep of walking, running, or riding.
- `footstep_kind` - the `FootstepKind` the sound and the particle are about to use, such as `FootstepKind.Grass` or `FootstepKind.Wood`, or `undefined` when the position has none. See [Reading the footstep kind](#reading-the-footstep-kind).

> [!IMPORTANT]
> Check that a footstep has a kind with `footstep_kind != undefined`, not with `if (footstep_kind)`. `FootstepKind.Grass` has a value of `0`, which counts as false in the second form.

What ctx carries for each footstep that reaches the hook.

| Footstep | `running` | `mount_cycle` | `landing` | Player State |
| --- | --- | --- | --- | --- |
| The player walks. | `false` | `MountCycle.None` | `false` | `PlayerState.Default` |
| The player runs. | `true` | `MountCycle.None` | `false` | `PlayerState.Default` |
| The engine walks the player along a path. | `true` when the player's animation is `AnimationName.Run` | `MountCycle.None` | `false` | `PlayerState.Pathfind` |
| The player walks out of a room. | `true` when the player's animation is `AnimationName.Run` | `MountCycle.None` | `false` | `PlayerState.Dummy` |
| The mount walks. | `false` | `MountCycle.Front` or `MountCycle.Back` | `false` | `PlayerState.MountDefault` |
| The mount runs. | `true` | `MountCycle.Front` or `MountCycle.Back` | `false` | `PlayerState.MountDefault` |
| A jump on foot lands. | `false` | `MountCycle.None` | `true` | `PlayerState.Jump` |
| A mounted jump lands. | `true` | `MountCycle.Back` | `true` | `PlayerState.MountJump` |

The Player State column is what `owner.fsm.current_state_id()` returns inside the handler.

## Usage

```gml
// player.footstep is an EVENT: the return value is ignored.
function pedometer_player_footstep(_ctx) {
    // _ctx is { owner, x, y, running, mount_cycle, landing, footstep_kind }.
    //   .landing       - true for the landing of a jump, false for a step.
    //   .mount_cycle   - MountCycle.None on foot, Front or Back on a mount.
    //   .footstep_kind - the FootstepKind the engine resolved, or undefined.
    // Count steps, not landings, and keep the mount's steps separate.
    if (_ctx.landing) return;
    var _rt = __pedometer_runtime();
    if (_ctx.mount_cycle == MountCycle.None) {
        _rt.steps_on_foot += 1;
    } else {
        _rt.steps_mounted += 1;
    }
}

// inside your latched register function (see Mod Anatomy):
mmapi_on("player.footstep", pedometer_player_footstep);
```

### Reading the footstep kind

`footstep_kind` is a number. The example reads its name and the engine's entry for it.

```gml
function pedometer_read_footstep_kind(_ctx) {
    // Compare with undefined to skip only a missing kind.
    if (_ctx.footstep_kind == undefined) return;
    var _name = footstep_kind_to_string(_ctx.footstep_kind); // "grass", "wood", "sand", ...
    var _entry = FOOTSTEPS[_ctx.footstep_kind];              // the engine's entry for the kind

    // The sound name the engine uses for this footstep on foot. It is the
    // string audio.play_guard sees. A mount's footstep uses the mount_ fields.
    var _sound = _ctx.running ? _entry.run_sound : _entry.walk_sound;

    // Only some kinds leave a footprint, which the engine calls a particle.
    // Sand has one all year. Snow has only the winter set.
    var _has_footprint = (_entry.particle_sprites != undefined
        || _entry.winter_particle_sprites != undefined);
}
```

The kind is the one the engine chose for the footstep's sound and particle, which is not always the tile under the player:

- A cutscene can force one kind for every footstep, through the `footstep_override` entry on its blackboard.
- An `obj_sticky_patch` or `obj_hot_patch` under the player gives `FootstepKind.Mud`, whatever the tile is.
- In winter, `FootstepKind.Grass` and `FootstepKind.DarkGrass` become `FootstepKind.Snow`.

Only the landing of a jump can carry an `undefined` kind. Walking, running, and riding never do. The engine plays no sound and spawns no particle for it.

### Changing a kind's sound

The engine reads `FOOTSTEPS` on every footstep, so a write to an entry changes the sound from the next footstep on.

```gml
// Make wooden floors sound like stone.
function pedometer_wood_sounds_like_stone() {
    FOOTSTEPS[FootstepKind.Wood].walk_sound = FOOTSTEPS[FootstepKind.Stone].walk_sound;
    FOOTSTEPS[FootstepKind.Wood].run_sound  = FOOTSTEPS[FootstepKind.Stone].run_sound;
}
```

The write applies to every footstep of that kind and lasts until the game restarts. To undo the swap, keep the original names and write them back.

> [!IMPORTANT]
> Run the write from a handler or a tick. The engine builds `FOOTSTEPS` in its `Setup` object, which does not exist yet at a mod's top level.

## Interactions

- The footstep's sound plays through `TANGO.play` after this hook. [audio.play_guard](audio.play_guard.md) fires for it only when the Play Footstep Sounds setting is on and `footstep_kind` is not `undefined`, while this hook fires in every case.
- A veto in `audio.play_guard` silences the footstep's sound. This hook has already fired, and the footstep's particle still spawns for a kind that has one.
- A sound a handler plays with `TANGO.play` passes through `audio.play_guard` like any other sound. The engine does not apply the Play Footstep Sounds setting to it, so a handler that plays its own footstep sound should read `SETTINGS.get("sound_footsteps")` itself.
- At a landing, the transition out of the jump is queued and not yet applied, so [fsm.transition](fsm.transition.md) fires for it after this hook.

## Engine Wiring

- Seam [`player_footstep`](../seams/player_footstep.md) dispatches from `gml/scripts/Player/Footsteps.gml`, inside `try_play_footstep_at_position()`, right after the footstep kind lookup.

## See Also

- [audio.play_guard](audio.play_guard.md) - Block any sound effect before it plays.
- [fsm.transition](fsm.transition.md) - Redirect or cancel any state transition in the game's shared FSMs.
