# Engine Fix: save_load_failure_report

Logs the error a save load threw, with the engine's backtrace, ahead of the invalid save popup and the return to the title screen.

`save_load_failure_report` is an **engine fix**, an anchored edit with no hook behind it. Nothing dispatches. It makes a load that throws say what was thrown and where, which the engine's own catch does not log. See [Seams](../SEAMS.md).

## Placement

| | |
| --- | --- |
| **File** | `gml/objects/Game.gml` |
| **Locator** | text anchor on the `try` around the `load_game` call in `Game`'s create, with its `catch` |
| **Feeds** | (no hook) |
| **Marker** | `mmapi_save_load_failure_report` |

## The Edit

The replace re-emits the `try` and its `catch` with two changes. The call to `load_game` is made through `method_call`, with the marker on that line. The `catch` sets `failure` as before and then hands the error it received to the framework helper `__mmapi_save_load_failed` in `mmapi/mmapi_save_load.gml`. The helper logs one warn that names the save's file and carries the whole text of the error.

`Game` runs `load_game` inside a `try` when a save is loaded. Its `catch` sets `failure`, and `Game` then shows the invalid save popup and returns to the title screen. The `catch` logs nothing, so a load that threw on a name the install no longer defines reads the same as one that threw anywhere else in the load.

The engine records a backtrace when an error is raised, and it puts the backtrace in the error's text only when the error crosses a native call on its way to the `catch`. A direct call gives the `catch` the message alone. `method_call` is a native, so the error the `catch` receives holds the message, the words `VM backtrace:`, and one numbered frame to a line, the line that threw first. A frame reads as a file's path in the archive and a line number, or as `<callback 0x...>` for a native that called back into script. The line numbers are those of the installed files, which carry the catalog's edits.

`load_game` is bound to no struct, and such a function keeps its caller's `self` and `other` through `method_call`, as it does in a direct call. The load therefore runs as it does in the engine's own call. `method_call` passes the function's result back, and `Game` does not read it.

The engine's error is a handle whose text is quoted, with each line break written as a backslash and an `n`. The helper takes the quoting off, so the frames read on lines of their own. The helper's body sits in a `try` of its own, because a throw inside the engine's `catch` would leave it and crash the game where it returns to the title screen.

The popup, the return to the title screen, and the save file are unchanged. A load file that is missing or does not parse sets the loader's `cannot_be_ran` without a throw, and the loader logs its own warn for it, so this fix adds no line there. The branch for `DEBUG_ASSERTIONS` calls `load_game` outside any `try`, and it is left as it is.

## See Also

- [save_load_chest_size_tolerance](save_load_chest_size_tolerance.md) - One of the fixes that keep a load from throwing on what a removed mod left in a save.
- [save_game_loaded](save_game_loaded.md) - The seam that announces each load from the head of `load_game`.
- [Troubleshooting](../TROUBLESHOOTING.md#when-a-save-silently-refuses-to-load) - Where the line is read when a save does not load.
