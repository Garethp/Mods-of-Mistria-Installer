# Hook: date.cooldown

Change the cooldown between dates with the same NPC.

`date.cooldown` is a **filter** hook. Register a callback with `mmapi_filter`. See [Hooks](../HOOKS.md) for how registration and dispatch work.

## Contract

Fires in `ari_eligible_for_date(npc, time_to_check)` (`Dates.gml`), once per eligibility check, before the date history is scanned. The filtered value is the date cooldown in game seconds, defaulting to `days(6)`, the cooldown the engine enforces between listed dates with the same NPC. ctx is `{ npc, time_to_check }`. Return a replacement duration, or `undefined` to keep the current value.

Return `0` to remove the per NPC cooldown. This does not allow a second date on the same day. A separate engine clause beside the cooldown rejects any date whose timestamp matches an existing history entry, and `CALENDAR.time` advances a whole day at a time, so every date taken on one day carries the same timestamp. That clause is not scoped to an NPC either, so once any date is taken, no further date is possible that day whatever this hook returns. A non-numeric return is dropped with a rate-limited warning and the vanilla cooldown applies.

Eligibility gates whether the Date option appears at all, so this hook runs upstream of [date.run](date.run.md). The engine checks eligibility from two places, the player's interactable scan and the end-of-day calendar.

Before it measures distance, the scan tests every interactable inside its detection box and stops at the first interaction each one has available. The box reaches `interaction/detection_radius` pixels each way from a point `interaction/nudge_distance` pixels ahead of the player in the direction the player faces. An NPC who can go on dates lists the date invitation after talk, quest turn-in, proposal, family planning, and gift, so the scan checks eligibility for that NPC whenever none of those is available.

While the player is mounted, talk, quest turn-in, and gift are all unavailable, so the scan checks eligibility for every such NPC in the box unless an engagement ring or mystical feather in hand makes a proposal or family planning available. On foot, talk closes for an NPC once a conversation has cleared that NPC's talk flag.

Unless Fire Breath is active, the scan then tests every interaction of the interactable it selects, so it checks eligibility for a selected NPC who can go on dates whatever that NPC's other interactions are.

At the end of a day whose next day is a date day, the calendar checks that day's eligibility for each NPC who can go on dates, and when any of them is eligible it checks each of them a second time.

| | |
| --- | --- |
| **Fires** | Inside `ari_eligible_for_date`, before the date history scan. |
| **Value** | The cooldown in game seconds, defaulting to `days(6)`. |
| **ctx** | `{ npc, time_to_check }` |
| **Kind contract** | Chained filter: return a replacement duration, or `undefined` to keep the current value. Later filters receive the current result. |

### The ctx struct

- `npc` - the `NpcId` whose eligibility is being checked.
- `time_to_check` - the calendar time the check is for, defaulting to `CALENDAR.time`.

> [!IMPORTANT]
> Hot path. This filter fires up to once per player state step for each NPC who can go on dates inside the interactable scan's detection box, and up to once more for whichever of them the scan selects, while the player is in `PlayerState.Default`, `PlayerState.Swim`, or `PlayerState.MountDefault`. Make the callback's first check its cheapest early-exit, and never log or read from a file inside it without latching.

## Usage

```gml
// date.cooldown is a FILTER: return a replacement cooldown in game seconds,
// or undefined to keep the current value (the vanilla six days, or another
// mod's earlier replacement).
function frequent_dates_date_cooldown(_value, _ctx) {
    // HOT PATH: up to once per player state step per NPC who can go on dates
    // inside the interactable scan's detection box, and up to once more for
    // whichever of them the scan selects, while the player is in
    // PlayerState.Default, PlayerState.Swim, or PlayerState.MountDefault. Make
    // your first check the cheapest one and get out early.
    if (_ctx.npc != NpcId.Celine) return undefined; // keep the current value
    return days(1); // one day between dates with Celine
}

// Inside your latched register function (see Mod Anatomy):
mmapi_filter("date.cooldown", frequent_dates_date_cooldown);
```

`days(n)` is the engine's own conversion to game seconds, so express durations with it rather than raw numbers. The gate on `_ctx.npc` shortens the cooldown for one partner and leaves every other NPC at the current value.

## Interactions

- The cooldown is one of several eligibility gates. Date days (`misc/date_days`), eligible statuses (`misc/statuses_eligible_for_dates`), and heart points (`misc/date_heart_points`) are fiddle data. Change those with a fiddle merge, not a handler.
- Dates flagged `unlisted` never enter the date history, so they neither consume nor respect the cooldown.
- Festival days and the day of the week gate still block dates regardless of the cooldown.
- One date per day is enforced separately from the cooldown and cannot be lifted from here. Dates are stamped with `CALENDAR.time`, which changes only at a day boundary, so the engine's timestamp match rejects every later date that day for every NPC.

## Engine Wiring

- Seam [`date_cooldown`](../seams/date_cooldown.md) dispatches from `gml/scripts/Dates.gml`, at the head of `ari_eligible_for_date`, and threads the filtered duration into the history comparison.

## See Also

- [date.run](date.run.md) - Take over a date the moment the player commits to it, after eligibility has passed.
- [date.cutscene](date.cutscene.md) - Swap which cutscene an accepted date plays.
