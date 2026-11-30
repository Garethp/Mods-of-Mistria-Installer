// The last-good copy for mod save sidecars.
//
// save_json_file is single-shot: a crash partway through the save event leaves
// a truncated sidecar, try_read_json_file yields undefined, and load_fn receives
// undefined, which is indistinguishable from a fresh save. The mod's per-save
// state silently resets with nothing said, and a player loses progress with no
// error to report.
//
// Every path here is built by the framework's own mmapi_modsave_file and
// mmapi_mod_data_dir, off a stubbed CONFIG_DIRECTORY, so the tests never
// hardcode a layout the code could drift away from.

test_fs_reset();
mmapi_log_set_sinks(false, true);   // file sink on: these tests assert on log lines
mmapi_mod_declare("ms_test", "1.0.0");

global.ms_payload = { n: 1 };
global.ms_loaded = [];

function ms_save()      { return global.ms_payload; }
function ms_load(data)  { array_push(global.ms_loaded, data); }

mmapi_modsave_register("ms_test", ms_save, ms_load);

var save_path = "C:/saves/game-abc123-01.sav";
var sidecar = mmapi_modsave_file("ms_test", "abc123");
var backup = sidecar + ".bak";

// ── A fresh save writes the primary and no backup ───────────────────────────
// There is nothing to back up yet, so a .bak here would describe nothing.
mmapi_emit("save.game_saving", { save_path: save_path });
deq("a fresh save writes the sidecar", try_read_json_file(sidecar, undefined, false).n, 1);
dcheck("...and writes no .bak, because there was nothing to copy",
       file_exists(backup) == false);

// ── The second save copies the old contents to .bak, then writes the new ────
// The ordering is the design: .bak carries generation 1 while the primary moves
// to 2. A .bak written from the new payload would carry nothing worth keeping.
global.ms_payload = { n: 2 };
mmapi_emit("save.game_saving", { save_path: save_path });
deq("the primary advanced to the new payload",
    try_read_json_file(sidecar, undefined, false).n, 2);
deq("the .bak holds the PREVIOUS contents, not the new ones",
    try_read_json_file(backup, undefined, false).n, 1);

// ── A corrupt primary is recovered from .bak on load ────────────────────────
// The case the whole thing exists for. load_fn gets the last good state and
// the log says so, where without the copy it would get undefined and the mod
// would reset.
test_fs_corrupt(sidecar);
dcheck("the corrupt sidecar still EXISTS (that is what makes it dangerous)",
       file_exists(sidecar) == true);
dcheck("...and reads back as undefined, exactly like a truncated write",
       try_read_json_file(sidecar, undefined, false) == undefined);

global.ms_loaded = [];
mmapi_emit("save.game_loaded", { save_path: save_path });
deq("load_fn was called once", array_length(global.ms_loaded), 1);
dcheck("load_fn received the recovered data, NOT undefined",
       global.ms_loaded[0] != undefined);
deq("...and it is the last good generation", global.ms_loaded[0].n, 1);

var lines = mmapi_log_buffer_lines("ms_test");
var found = 0;
for (var i = 0; i < array_length(lines); i++) {
    if (string_pos("recovered the last-good copy", lines[i]) > 0) { found += 1; }
}
deq("the recovery was logged - a silent recovery is still a silent surprise",
    found, 1);

// ── A corrupt primary must not clobber the good .bak ────────────────────────
// Saving while the primary is corrupt must not copy garbage over the last good
// copy, which is the one thing standing between the player and data loss.
// __mmapi_backup_last_good bails when the old contents do not parse.
test_fs_corrupt(sidecar);
global.ms_payload = { n: 3 };
mmapi_emit("save.game_saving", { save_path: save_path });
deq("the .bak still holds the last GOOD generation, not the corruption",
    try_read_json_file(backup, undefined, false).n, 1);
deq("...and the primary was written normally",
    try_read_json_file(sidecar, undefined, false).n, 3);

// ── A fresh save is not handed a stale .bak ─────────────────────────────────
// The primary is absent, not corrupt: a fresh save, whose contract is that
// load_fn receives undefined. Resurrecting a .bak here would hand the mod
// another save's state.
test_fs_reset();
global.ms_payload = { n: 9 };
mmapi_emit("save.game_saving", { save_path: save_path });     // creates gen 9
global.ms_payload = { n: 10 };
mmapi_emit("save.game_saving", { save_path: save_path });     // .bak = 9, primary = 10
global.__fs[$ sidecar] = undefined;                           // primary deleted, .bak survives
dcheck("the primary is gone but the .bak remains", file_exists(backup) == true);
global.ms_loaded = [];
mmapi_emit("save.game_loaded", { save_path: save_path });
dcheck("an ABSENT primary still loads as undefined (a fresh save stays fresh)",
       global.ms_loaded[0] == undefined);

// ── A throwing save_fn is isolated, and costs no other mod its save ─────────
// run_save loops every registered mod. One mod's save_fn throwing must not stop
// the mods behind it from saving, and the thrower's own previous sidecar must
// survive untouched: a save_fn that threw produced no data, and overwriting a
// good sidecar with nothing is the worst outcome available.
test_fs_reset();
global.ms_payload = { n: 7 };

// The line a function was called from, as a call stack gives it.
function ms_called_from() { return __mmapi_debug_stack_rows(debug_get_callstack(), "")[1].line; }
function ms_boom_save()      { global.ms_boom_line = ms_called_from(); throw "save_fn exploded"; }
function ms_boom_load(data)  { throw "load_fn exploded"; }
function ms_other_save()     { return { m: 1 }; }
function ms_other_load(data) { global.ms_other_loaded = true; }

// The good mod saves first so it has a sidecar to protect, then a thrower joins.
mmapi_emit("save.game_saving", { save_path: save_path });
deq("the good mod's sidecar exists before the thrower registers",
    try_read_json_file(sidecar, undefined, false).n, 7);

mmapi_modsave_register("boom_mod", ms_boom_save, ms_boom_load);
mmapi_modsave_register("other_mod", ms_other_save, ms_other_load);
var boom_sidecar = mmapi_modsave_file("boom_mod", "abc123");
var other_sidecar = mmapi_modsave_file("other_mod", "abc123");

global.ms_payload = { n: 8 };
mmapi_emit("save.game_saving", { save_path: save_path });
dcheck("a throwing save_fn did not propagate out of run_save", true);
deq("  the mod registered BEFORE it still saved",
    try_read_json_file(sidecar, undefined, false).n, 8);
deq("  the mod registered AFTER it still saved",
    try_read_json_file(other_sidecar, undefined, false).m, 1);
dcheck("  and the thrower wrote no sidecar of its own (no data to write)",
       file_exists(boom_sidecar) == false);
var boom_lines = mmapi_log_buffer_lines("boom_mod");
var boom_save_errors = 0;
for (var bl = 0; bl < array_length(boom_lines); bl++) {
    if (string_pos("[ERROR] mmapi modsave: save_fn from boom_mod failed", boom_lines[bl]) > 0) { boom_save_errors += 1; }
}
deq("  and the failure is logged as an error", boom_save_errors, 1);

// ── A throwing load_fn is isolated too ──────────────────────────────────────
global.ms_other_loaded = false;
global.ms_loaded = [];
mmapi_emit("save.game_loaded", { save_path: save_path });
dcheck("a throwing load_fn did not propagate out of run_load", true);
dcheck("  and the mod behind it still loaded", global.ms_other_loaded == true);
boom_lines = mmapi_log_buffer_lines("boom_mod");
var boom_load_errors = 0;
for (var bl = 0; bl < array_length(boom_lines); bl++) {
    if (string_pos("[ERROR] mmapi modsave: load_fn from boom_mod failed", boom_lines[bl]) > 0) { boom_load_errors += 1; }
}
deq("  and the failure is logged as an error", boom_load_errors, 1);
var ms_kinds = __mmapi_failure_counts();
deq("the save_fn and the load_fn are two save failures", ms_kinds[$ "save"], 2);

// A mod whose data cannot be written is that mod's failure and no one else's.
// The first mod's write throws here, as the engine's does for data that holds
// a function, and the mod registered after it still saves.
var ms_before_write = __mmapi_failure_counts()[$ "save"];
global.__fs[$ other_sidecar] = undefined;
global.ms_payload = { n: 21 };
test_fs_throw_on_write(sidecar);
mmapi_emit("save.game_saving", { save_path: save_path });
test_fs_throw_on_write("");
dcheck("a mod whose data cannot be written does not stop the mod after it", try_read_json_file(other_sidecar, undefined, false) != undefined);
var ms_write_lines = mmapi_log_buffer_lines("ms_test");
var ms_write_errors = 0;
for (var mw = 0; mw < array_length(ms_write_lines); mw++) {
    if (string_pos("the save data of ms_test could not be written", ms_write_lines[mw]) > 0) { ms_write_errors += 1; }
}
deq("  and the failure is logged against the mod whose data it was", ms_write_errors, 1);
deq("  and counted as a save failure, beside the save_fn that throws", __mmapi_failure_counts()[$ "save"], ms_before_write + 2);

// ── A failing backup must never cost the real save ──────────────────────────
// The guard's purpose: if the .bak write throws, the save still lands.
test_fs_reset();
global.ms_payload = { n: 1 };
mmapi_emit("save.game_saving", { save_path: save_path });
global.ms_payload = { n: 2 };
test_fs_throw_on_write(backup);
mmapi_emit("save.game_saving", { save_path: save_path });
deq("the primary still saved even though the .bak write threw",
    try_read_json_file(sidecar, undefined, false).n, 2);
dcheck("...and the failure was logged rather than swallowed",
       array_length(mmapi_log_buffer_lines("ms_test")) > 0);

// With the debug agent's break on an error on, a throwing save_fn pauses the
// game, as an error of the save kind, and the mods beside it still save.
mmapi_debug_set_enabled(true);
var ms_agent = __mmapi_debug_state();
ms_agent.break_on_error = true;
global.ms_payload = { n: 11 };
mmapi_emit("save.game_saving", { save_path: save_path });
deq("with the break on an error on, a throwing save_fn pauses the agent", ms_agent.paused, true);
deq("  as an error of the save kind", ms_agent.active_break.error_kind, "save");
deq("  from the mod whose function threw", ms_agent.active_break.mod_name, "boom_mod");
dcheck("  with the message", string_pos("save_fn exploded", ms_agent.active_break.message) > 0);
// The stack of the throw starts in the save_fn that threw, and the row under
// it is the framework's, which called it. The save_fn took its own line just
// ahead of its throw. The engine's line for a row can run a little ahead of
// the true one, so the first row is held to be no earlier than that line, and
// the framework's row, which is far up in the file, to be before it. The
// stack read at the catch, which stands in when an error carries none, starts
// in the framework.
var ms_stack = ms_agent.active_break.stack;
dcheck("  and the stack of the throw, the save_fn first with the framework's row under it",
    is_array(ms_stack) && array_length(ms_stack) >= 2 && ms_stack[0].line >= global.ms_boom_line && ms_stack[1].line < global.ms_boom_line);
deq("  and the mod beside it still saved", try_read_json_file(sidecar, undefined, false).n, 11);
// Data that cannot be written is an error of the same kind, from the mod whose
// data it was.
ms_agent.paused = false;
ms_agent.active_break = undefined;
test_fs_throw_on_write(sidecar);
mmapi_emit("save.game_saving", { save_path: save_path });
test_fs_throw_on_write("");
deq("with the break on an error on, data that cannot be written pauses the agent", ms_agent.paused, true);
deq("  as an error of the save kind", ms_agent.active_break.error_kind, "save");
deq("  from the mod whose data it was", ms_agent.active_break.mod_name, "ms_test");

// A save_fn and a load_fn run with their registration's entry as self, since
// each is called as a field of that entry. That holds with the switch on as
// with it off, and it is never the struct whose code saved or loaded.
global.ms_selves = [];
global.ms_self_loaded = [];
function ms_self_save()     { array_push(global.ms_selves, self); return { kept: 5 }; }
function ms_self_load(data) { array_push(global.ms_selves, self); array_push(global.ms_self_loaded, data); }
mmapi_modsave_register("self_mod", ms_self_save, ms_self_load);
// The two loops are run from the struct itself, so its self is the one the
// native would hand a function that it did not call as a field.
var ms_site = {
    save_and_load: function(path) {
        mmapi_modsave_run_save(path);
        mmapi_modsave_run_load(path);
    },
};
ms_agent.break_on_error = false;
ms_site.save_and_load(save_path);
ms_agent.break_on_error = true;
ms_site.save_and_load(save_path);
deq("a save_fn and a load_fn each ran with the switch off and with it on", array_length(global.ms_selves), 4);
dcheck("  each with the same self both times", global.ms_selves[0] == global.ms_selves[2] && global.ms_selves[1] == global.ms_selves[3]);
dcheck("  which is never the struct whose code saved or loaded",
    global.ms_selves[0] != ms_site && global.ms_selves[1] != ms_site && global.ms_selves[2] != ms_site && global.ms_selves[3] != ms_site);
dcheck("  and the load_fn is given what was saved, with the switch on as with it off",
    global.ms_self_loaded[0].kept == 5 && global.ms_self_loaded[1].kept == 5);
ms_agent.break_on_error = false;
ms_agent.paused = false;
ms_agent.active_break = undefined;
mmapi_debug_set_enabled(false);
