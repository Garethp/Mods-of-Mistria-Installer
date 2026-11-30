// A break on a hook. The agent holds a list of hook names beside its
// conditions. A dispatch of a listed hook pauses the game and keeps the call
// stack of the dispatch. A hit changes nothing while the agent sits at a break,
// an entry can be off, and an entry marked once is removed when the game
// leaves the break it caused. A client sends the list in its control file, and
// the snapshot carries it.

mmapi_debug_set_enabled(true);
mmapi_log_set_sinks(false, true);
var debug = __mmapi_debug_state();

function hb_lines(needle) {
    var lines = mmapi_log_buffer_lines("mmapi");
    var found = 0;
    for (var i = 0; i < array_length(lines); i++) {
        if (string_pos(needle, lines[i]) > 0) { found += 1; }
    }
    return found;
}

// The agent as a resume leaves it.
function hb_resume(debug) {
    debug.paused = false;
    debug.active_break = undefined;
}

// -- with no hook breakpoint ---------------------------------------------------
mmapi_emit("hb.one", undefined);
deq("with no hook breakpoint a dispatch pauses nothing", debug.paused, false);
deq("  and is still counted", mmapi_hook_fired_count("hb.one"), 1);

// -- a break on a hook ----------------------------------------------------------
debug.hook_breakpoints = [{ hook: "hb.one", enabled: true }];
debug.game_frame = 40;
mmapi_emit("hb.two", undefined);
deq("a dispatch of another hook pauses nothing", debug.paused, false);
mmapi_emit("hb.one", undefined);
deq("a dispatch of the hook pauses the agent", debug.paused, true);
deq("  with a break of the hook kind", debug.active_break.kind, "hook");
deq("  that names the hook", debug.active_break.hook, "hb.one");
deq("  and the frame", debug.active_break.game_frame, 40);
dcheck("  and carries the stack of the dispatch", is_array(debug.active_break.stack));
deq("  and is the last break too", debug.last_break.hook, "hb.one");
deq("  with one line in the log", hb_lines("[break] hook hb.one @ game_frame 40"), 1);
deq("the entry stays in the list", array_length(debug.hook_breakpoints), 1);

// -- sitting at a break, a hit changes nothing ----------------------------------
array_push(debug.active_break.stack, "kept");
var kept = array_length(debug.active_break.stack);
mmapi_emit("hb.one", undefined);
dcheck("the same hook dispatched again keeps the first stack",
    array_length(debug.active_break.stack) == kept && debug.active_break.stack[kept - 1] == "kept");
deq("  and writes no second line", hb_lines("[break] hook hb.one"), 1);
array_push(debug.hook_breakpoints, { hook: "hb.three", enabled: true });
mmapi_emit("hb.three", undefined);
deq("another hook's hit does not take the break over", debug.active_break.hook, "hb.one");

// -- a frame let through by a step ----------------------------------------------
// The tick clears the break it stepped past and leaves the agent paused.
debug.active_break = undefined;
mmapi_emit("hb.three", undefined);
deq("with no break to sit at, a hit in a stepped frame fires", debug.active_break.hook, "hb.three");
deq("  with its own line", hb_lines("[break] hook hb.three"), 1);

// -- after a resume --------------------------------------------------------------
hb_resume(debug);
mmapi_emit("hb.one", undefined);
deq("the hook fires again after a resume", debug.paused, true);
deq("  with a second line", hb_lines("[break] hook hb.one"), 2);

// -- an entry that is off, and one that does not say ----------------------------
hb_resume(debug);
debug.hook_breakpoints = [{ hook: "hb.one", enabled: false }];
mmapi_emit("hb.one", undefined);
deq("an entry that is off does not fire", debug.paused, false);
debug.hook_breakpoints = [{ hook: "hb.one" }];
mmapi_emit("hb.one", undefined);
deq("an entry with no enabled field is on", debug.paused, true);

// -- an entry that fires once ----------------------------------------------------
// It is spent when it fires, and it stays in the list while the game sits at
// its break. A resume or a step removes it.
hb_resume(debug);
debug.hook_breakpoints = [{ hook: "hb.one", enabled: true, once: true }, { hook: "hb.two", enabled: true }];
mmapi_emit("hb.one", undefined);
deq("an entry marked once fires", debug.active_break.hook, "hb.one");
deq("  and stays in the list while the game sits at its break", array_length(debug.hook_breakpoints), 2);
mmapi_emit("hb.one", undefined);
deq("  where another dispatch changes nothing", array_length(debug.hook_breakpoints), 2);
__mmapi_debug_resume(debug);
deq("a resume removes it", array_length(debug.hook_breakpoints), 1);
deq("  leaving the other", debug.hook_breakpoints[0].hook, "hb.two");
mmapi_emit("hb.one", undefined);
deq("  so the hook does not fire again", debug.paused, false);

// A label break reached during the pause takes the active break over. The
// entry is still removed when the game leaves.
debug.hook_breakpoints = [{ hook: "hb.one", enabled: true, once: true }];
mmapi_emit("hb.one", undefined);
mmapi_debug_break_each("hb_over");
deq("a label break takes the active break over", debug.active_break.kind, "mmapi_debug_break_each");
deq("  with the entry that fired still listed", array_length(debug.hook_breakpoints), 1);
__mmapi_debug_resume(debug);
deq("  and removed on the resume all the same", array_length(debug.hook_breakpoints), 0);

// Only an entry marked once is removed.
debug.hook_breakpoints = [{ hook: "hb.one", enabled: true }, { hook: "hb.two", enabled: true, once: true }];
mmapi_emit("hb.one", undefined);
__mmapi_debug_resume(debug);
deq("an entry that is not marked once stays after it fires", array_length(debug.hook_breakpoints), 2);

// -- every kind of dispatch ------------------------------------------------------
debug.hook_breakpoints = [{ hook: "hb.filter" }, { hook: "hb.guard" }, { hook: "hb.override" }];
deq("a filter's dispatch returns its value", mmapi_apply_filters("hb.filter", 7, undefined), 7);
deq("  and fires", debug.active_break.hook, "hb.filter");
hb_resume(debug);
deq("a guard's dispatch allows", mmapi_check_guards("hb.guard", undefined), true);
deq("  and fires", debug.active_break.hook, "hb.guard");
hb_resume(debug);
mmapi_run_override("hb.override", undefined);
deq("an override's dispatch fires", debug.active_break.hook, "hb.override");

// -- the agent disabled -----------------------------------------------------------
hb_resume(debug);
mmapi_debug_set_enabled(false);
mmapi_emit("hb.filter", undefined);
deq("with the agent off nothing fires", debug.paused, false);
mmapi_debug_set_enabled(true);

// -- the control file ---------------------------------------------------------------
test_fs_reset();
debug.hook_breakpoints = [{ hook: "hb.one", enabled: true }];
save_json_file(__mmapi_debug_control_path(), { emit: true });
__mmapi_debug_poll_control(debug);
deq("a control file with no hook list leaves the agent's own", array_length(debug.hook_breakpoints), 1);
save_json_file(__mmapi_debug_control_path(), { hook_breakpoints: [{ hook: "hb.client", enabled: true }, { hook: "hb.two" }] });
__mmapi_debug_poll_control(debug);
deq("a file that carries the list is adopted", array_length(debug.hook_breakpoints), 2);
deq("  as written", debug.hook_breakpoints[0].hook, "hb.client");
deq("  and the conditions are left alone", array_length(debug.breakpoints), 0);
save_json_file(__mmapi_debug_control_path(), { hook_breakpoints: [] });
__mmapi_debug_poll_control(debug);
deq("an empty list empties it", array_length(debug.hook_breakpoints), 0);
global.__fs[$ __mmapi_debug_control_path()] = undefined;

// -- an entry that fires once, in a client's file --------------------------------
// The agent takes the list from the file again on every poll, so an entry the
// client leaves there would come back unspent. Once the game has left the
// break, the agent leaves that entry out of the list it takes, for as long as
// the file carries it.
//
// The file stand-in keeps the very struct it is given, where the game reads
// the file anew on each poll. So the client's file is written fresh before
// every poll here, and a poll never hands the agent a list it changed itself.
var hb_control = __mmapi_debug_control_path();
function hb_client_file() {
    save_json_file(__mmapi_debug_control_path(), { hook_breakpoints: [{ hook: "hb.once", once: true }, { hook: "hb.two" }] });
}
function hb_client_poll(debug) {
    hb_client_file();
    __mmapi_debug_poll_control(debug);
}

hb_resume(debug);
hb_client_poll(debug);
mmapi_emit("hb.once", undefined);
deq("a once entry from a client's file fires", debug.active_break.hook, "hb.once");
hb_client_poll(debug);
deq("  and stays in the list while the game sits at its break", array_length(debug.hook_breakpoints), 2);
__mmapi_debug_resume(debug);
deq("the resume takes it out", array_length(debug.hook_breakpoints), 1);
hb_client_poll(debug);
deq("the next poll does not bring it back, though the file still carries it", array_length(debug.hook_breakpoints), 1);
deq("  which leaves the client's other entry", debug.hook_breakpoints[0].hook, "hb.two");
mmapi_emit("hb.once", undefined);
deq("  so the hook does not fire again", debug.paused, false);
for (var hp = 0; hp < 5; hp++) { hb_client_poll(debug); }
deq("  however many polls follow", array_length(debug.hook_breakpoints), 1);
mmapi_emit("hb.two", undefined);
deq("the client's other entry still fires", debug.active_break.hook, "hb.two");
__mmapi_debug_resume(debug);
hb_client_poll(debug);
deq("  and is not spent, since it is not marked once", debug.hook_breakpoints[0].hook, "hb.two");

// The client takes the entry out, and that arms the hook again.
save_json_file(hb_control, { hook_breakpoints: [{ hook: "hb.two" }] });
__mmapi_debug_poll_control(debug);
hb_client_poll(debug);
deq("an entry the client took out of its file for one poll is taken when the file carries it again", array_length(debug.hook_breakpoints), 2);
mmapi_emit("hb.once", undefined);
deq("  and it fires", debug.active_break.hook, "hb.once");
__mmapi_debug_resume(debug);
hb_client_poll(debug);
deq("  and is spent again after the resume", array_length(debug.hook_breakpoints), 1);

// An entry of that hook that is not marked once is taken as it is.
save_json_file(hb_control, { hook_breakpoints: [{ hook: "hb.once" }] });
__mmapi_debug_poll_control(debug);
deq("an entry of the same hook that is not marked once is taken", array_length(debug.hook_breakpoints), 1);
mmapi_emit("hb.once", undefined);
deq("  and it fires", debug.active_break.hook, "hb.once");
__mmapi_debug_resume(debug);

// The entry is spent once more, and a poll that finds no file forgets it.
hb_client_poll(debug);
mmapi_emit("hb.once", undefined);
__mmapi_debug_resume(debug);
global.__fs[$ hb_control] = undefined;
__mmapi_debug_poll_control(debug);

// A client that takes the entry out of its file together with its resume has
// nothing left there to bring back. So the hook is not kept as spent, and the
// entry fires when the client puts it in again, however soon that is.
hb_client_poll(debug);
mmapi_emit("hb.once", undefined);
deq("a once entry from a client's file fires once more", debug.active_break.hook, "hb.once");
save_json_file(hb_control, { hook_breakpoints: [{ hook: "hb.two" }], rev: debug.applied_rev + 1, commands: [{ op: "resume" }] });
__mmapi_debug_poll_control(debug);
deq("a file that drops the entry and resumes in one write resumes the game", debug.paused, false);
hb_client_poll(debug);
deq("the entry put in again on the very next poll is taken", array_length(debug.hook_breakpoints), 2);
mmapi_emit("hb.once", undefined);
deq("  and it fires", debug.active_break.hook, "hb.once");
__mmapi_debug_resume(debug);
global.__fs[$ hb_control] = undefined;
__mmapi_debug_poll_control(debug);

// A client may also take the entry out and put it back while the game still
// sits at the break. The agent read the file without it in between, so the
// entry that comes back is a new one. The leave does not remove it, and it
// fires.
hb_client_poll(debug);
mmapi_emit("hb.once", undefined);
deq("a once entry from a client's file fires again", debug.active_break.hook, "hb.once");
save_json_file(hb_control, { hook_breakpoints: [{ hook: "hb.two" }] });
__mmapi_debug_poll_control(debug);
dcheck("a file without the entry, read at the break, lets the spent entry go", debug.once_spent == undefined);
save_json_file(hb_control, { hook_breakpoints: [{ hook: "hb.once", once: true }, { hook: "hb.two" }], rev: debug.applied_rev + 1, commands: [{ op: "resume" }] });
__mmapi_debug_poll_control(debug);
deq("the entry put back with the resume is not removed by it", array_length(debug.hook_breakpoints), 2);
hb_client_poll(debug);
mmapi_emit("hb.once", undefined);
deq("  and it fires", debug.active_break.hook, "hb.once");
__mmapi_debug_resume(debug);
global.__fs[$ hb_control] = undefined;
__mmapi_debug_poll_control(debug);

// -- the snapshot ------------------------------------------------------------------
debug.hook_breakpoints = [{ hook: "hb.shown", enabled: true }];
mmapi_emit("hb.shown", undefined);
debug.engine_frame += 1;
__mmapi_debug_emit_state(debug, true);
var written = global.__fs[$ __mmapi_debug_state_path()];
dcheck("the snapshot carries the list", is_string(written) && string_pos("\"hook_breakpoints\":[", written) > 0
    && string_pos("hb.shown", written) > 0);
dcheck("  and the break, with its kind", string_pos("\"kind\":\"hook\"", written) > 0);
dcheck("  beside the conditions' own list", string_pos("\"breakpoints\":[]", written) > 0);

// -- a break's line is written at once ------------------------------------------
// An info line waits for a batch of twenty. A break's line does not, since a
// break pauses the game and that is when its line is looked for. File IO is
// marked ready here, as the first install drain marks it in the game.
var log_path = mmapi_mod_data_dir("mmapi") + "/logs/mmapi.log";
mmapi_log_flush("mmapi");
global.__mmapi_io_ready = true;
test_fs_reset();
hb_resume(debug);
mmapi_log_info("mmapi", "an info line that waits for the batch");
dcheck("an info line alone writes no file", global.__fs[$ log_path] == undefined);
debug.hook_breakpoints = [{ hook: "hb.logged" }];
mmapi_emit("hb.logged", undefined);
var flushed = global.__fs[$ log_path];
dcheck("a break on a hook writes the log file at once", is_string(flushed) && string_pos("[break] hook hb.logged", flushed) > 0);
dcheck("  with the line that was waiting", string_pos("an info line that waits for the batch", flushed) > 0);
test_fs_reset();
hb_resume(debug);
mmapi_debug_break("hb_label", true);
flushed = global.__fs[$ log_path];
dcheck("a break made from mod code does the same", is_string(flushed) && string_pos("[break] mmapi_debug_break('hb_label')", flushed) > 0);
test_fs_reset();
mmapi_debug_set_enabled(false);
mmapi_log_info("mmapi", "[break] a line of that shape with the agent off");
dcheck("with the agent off a line of that shape waits like any other", global.__fs[$ log_path] == undefined);
mmapi_debug_set_enabled(true);
global.__mmapi_io_ready = undefined;
mmapi_log_set_sinks(false, false);
