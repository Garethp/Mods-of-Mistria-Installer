// A break on an error. With its switch on, the agent pauses the game when a
// mod's code throws inside a call the framework made, and keeps the call stack
// of the throw. The engine puts that stack in the error's text when the error
// crosses a native call, so while the switch is on the framework calls mod code
// through method_call, and the rows are read from the text.

mmapi_debug_set_enabled(true);
mmapi_log_set_sinks(false, true);
var debug = __mmapi_debug_state();

function eb_lines(needle) {
    var lines = mmapi_log_buffer_lines("mmapi");
    var found = 0;
    for (var i = 0; i < array_length(lines); i++) {
        if (string_pos(needle, lines[i]) > 0) { found += 1; }
    }
    return found;
}

// The agent as a resume leaves it.
function eb_resume(debug) {
    debug.paused = false;
    debug.active_break = undefined;
}

// The function that throws. Its handler is far below, so their two rows are
// told apart by which is further down the file. The lines the engine gives
// here are not exact, since the stand-ins ahead of this body hold characters
// outside ASCII, and two lines that sit together can read as one.
function eb_inner() { throw "eb: no such item"; }

// -- the backtrace in an error's text ----------------------------------------
// A caught error's text as the engine writes it, which is quoted, with each
// line break as a backslash and an n, and the frames numbered from the throw
// outward.
var recorded = "\"script error: `\\\"no such item\\\"`\\nVM backtrace:\\n   0: assets/gml/scripts/someauthor_warp_kit/core/Warp.gml:212\\n   1: assets/gml/scripts/someauthor_warp_kit/Handlers.gml:17\\n   2: <callback 0x2192ee88ca8>\\n   3: assets/gml/scripts/mmapi/mmapi_hooks.gml:356\\n  10: assets/gml/objects/Game.gml:571\"";
var entries = __mmapi_debug_backtrace_entries(recorded);
deq("an error's text gives the entries of its backtrace", array_length(entries), 5);
deq("  the innermost first", entries[0], "assets/gml/scripts/someauthor_warp_kit/core/Warp.gml:212");
deq("  a callback as the engine writes one", entries[2], "<callback 0x2192ee88ca8>");
deq("  and the last without the text's closing quote", entries[4], "assets/gml/objects/Game.gml:571");
var real_breaks = "boom\nVM backtrace:\n   0: assets/gml/scripts/Tango.gml:15\n   1: assets/gml/objects/Game.gml:571";
deq("a text with real line breaks reads the same way", array_length(__mmapi_debug_backtrace_entries(real_breaks)), 2);
dcheck("a text with no backtrace has no entries", __mmapi_debug_backtrace_entries("boom") == undefined);
var thrown_again = "inner\nVM backtrace:\n   0: assets/gml/scripts/Tango.gml:15\nVM backtrace:\n   0: assets/gml/scripts/Other.gml:3\n   1: assets/gml/scripts/Other.gml:9";
deq("the first block alone is read, which is the first throw's", array_length(__mmapi_debug_backtrace_entries(thrown_again)), 1);
dcheck("a line that is no frame is none", __mmapi_debug_backtrace_entry("VM backtrace:") == undefined && __mmapi_debug_backtrace_entry("") == undefined
    && __mmapi_debug_backtrace_entry("   x: nothing") == undefined);

// -- the quoting ---------------------------------------------------------------
// It is taken off whole. A quote and a backslash inside the text come back as
// they were, which a path on this machine needs.
deq("a quoted text loses its quotes", __mmapi_debug_unquote("\"plain\""), "plain");
deq("  and each mark inside it is put back", __mmapi_debug_unquote("\"say \\\"hi\\\" at C:\\\\temp\\\\notes.gml\\nnext\""), "say \"hi\" at C:\\temp\\notes.gml\nnext");
deq("  with a quote of the text's own at its end kept", __mmapi_debug_unquote("\"ends \\\"so\\\"\""), "ends \"so\"");
deq("a text that does not start with a quote is left alone", __mmapi_debug_unquote("C:\\temp\\notes.gml"), "C:\\temp\\notes.gml");
var on_this_machine = __mmapi_debug_backtrace_entries("\"boom\\nVM backtrace:\\n   0: C:\\\\temp\\\\notes.gml:12\"");
deq("a path with backslashes reads as the live stack gives it", on_this_machine[0], "C:\\temp\\notes.gml:12");

// -- what a display shows --------------------------------------------------------
// The engine wraps a thrown value in the words script error and two backticks,
// with a thrown text in double quotes. A display shows what the mod threw. An
// error of the engine's own has no such wrapper and is shown as it is.
deq("a display shows what was thrown, out of the engine's wrapper", __mmapi_debug_error_display(recorded), "no such item");
deq("  with a quote of the thrown text's own kept",
    __mmapi_debug_error_display("\"script error: `\\\"say \\\\\\\"hi\\\\\\\" twice\\\"`\\nVM backtrace:\\n   0: a.gml:1\""), "say \"hi\" twice");
deq("  and a thrown value that is no text shown as the engine writes it", __mmapi_debug_thrown_text("script error: `5`"), "5");
deq("an error of the engine's own is left as it is",
    __mmapi_debug_error_display("\"runtime error: no such field `\\\"count\\\"` in <object 0x1>\\nVM backtrace:\\n   0: a.gml:1\""),
    "runtime error: no such field `\"count\"` in <object 0x1>");
deq("a text that only starts like the wrapper is left as it is", __mmapi_debug_thrown_text("script error: `\"cut short"), "script error: `\"cut short");
deq("  and so is a wrapper with nothing in it", __mmapi_debug_thrown_text("script error: ``"), "script error: ``");
deq("a plain text is left as it is", __mmapi_debug_error_display("not callable"), "not callable");

// -- the rows ------------------------------------------------------------------
global.__mmapi_mod_folders = ["someauthor_warp_kit"];
global.__mmapi_mod_folder_set = undefined;
global.__mmapi_folder_mods = undefined;
__mmapi_note_mod_folder("warp_kit", "someauthor_warp_kit");
var rows = __mmapi_debug_error_stack(recorded);
deq("the entries become rows, with the callback left out", array_length(rows), 4);
deq("  the first is the line that threw", rows[0].line, 212);
deq("  in the mod's code", rows[0].owner, "warp_kit");
deq("  the framework's frame under the mod's is kept", rows[2].owner, "mmapi");
deq("  and the game's is last", rows[3].owner, "game");
dcheck("a text with no backtrace gives no rows", __mmapi_debug_error_stack("boom") == undefined);
var hidden = __mmapi_debug_hidden();
hidden.folders[$ "someauthor_warp_kit"] = true;
rows = __mmapi_debug_error_stack(recorded);
deq("an excluded mod's frames are hidden in these rows too", rows[0][$ "hidden"], true);
dcheck("  and carry no path", rows[1][$ "path"] == undefined);
deq("  while the frames under them are shown", rows[2].owner, "mmapi");
hidden.folders = {};
global.__mmapi_mod_folders = undefined;
global.__mmapi_mod_folder_set = undefined;
global.__mmapi_folder_mods = undefined;

// -- the second frame of a try ----------------------------------------------------
// The engine shows a try as its body's frame, a callback, and the frame around
// it. A backtrace's callbacks cannot be told apart, so a frame is left out only
// where the stack read at the catch proves it is a try's. These are the entries
// of a real backtrace, three calls in a mod under two hooks, run from the debug
// window, with the stack as it stood at the catch.
var eb_mod = "assets/gml/scripts/someauthor_warp_kit/Kit.gml:";
var eb_hooks = "assets/gml/scripts/mmapi/mmapi_hooks.gml:";
var eb_agent = "assets/gml/scripts/mmapi/mmapi_debug.gml:";
var eb_window = "assets/gml/scripts/mmapi/mmapi_window.gml:";
var eb_try = "<callback 0x7770>";
var traced = [
    eb_mod + "334", eb_mod + "338", eb_mod + "347",
    "<callback 0x101>", eb_hooks + "314", "<callback 0x102>", eb_hooks + "312",
    eb_mod + "352", eb_mod + "357",
    "<callback 0x103>", eb_hooks + "291", "<callback 0x104>", eb_hooks + "290",
    eb_mod + "361", eb_mod + "419",
    "<callback 0x105>", eb_agent + "1073", eb_agent + "1128", "<callback 0x106>", eb_agent + "1127",
    eb_window + "2147", "<callback 0x107>", eb_window + "2146",
    "assets/gml/objects/Game.gml:583",
];
var live = [
    "<callback 0x1>", eb_agent + "1700", eb_agent + "1760", eb_hooks + "440",
    eb_hooks + "331",
    eb_mod + "352", eb_mod + "357",
    "<callback 0x201>", eb_hooks + "291", eb_try, eb_hooks + "290",
    eb_mod + "361", eb_mod + "419",
    "<callback 0x202>", eb_agent + "1073", eb_agent + "1128", eb_try, eb_agent + "1127",
    eb_window + "2147", eb_try, eb_window + "2146",
    "assets/gml/objects/Game.gml:583",
];
function eb_has(list, value) {
    for (var i = 0; i < array_length(list); i++) {
        if (list[i] == value) { return true; }
    }
    return false;
}
var folded = __mmapi_debug_backtrace_fold(traced, live, eb_try);
deq("a backtrace loses the second frame of each try it can prove", array_length(folded), array_length(traced) - 4);
dcheck("  the catching function's, which the live stack has at its catch", eb_has(folded, eb_hooks + "312") == false);
dcheck("  and each try outside the catch, by the session's try callback", eb_has(folded, eb_hooks + "290") == false
    && eb_has(folded, eb_agent + "1127") == false && eb_has(folded, eb_window + "2146") == false);
dcheck("  with the body's frame of each kept", eb_has(folded, eb_hooks + "314") && eb_has(folded, eb_hooks + "291")
    && eb_has(folded, eb_agent + "1128") && eb_has(folded, eb_window + "2147"));
// The same shape, where the callback out past the catch is not a try's.
var same_file = [eb_mod + "10", "<callback 0x301>", eb_hooks + "314", "<callback 0x302>", eb_hooks + "312",
    eb_agent + "1915", "<callback 0x303>", eb_agent + "1073", "assets/gml/objects/Game.gml:583"];
var same_file_live = ["<callback 0x1>", eb_hooks + "331",
    eb_agent + "1915", "<callback 0x401>", eb_agent + "1073", "assets/gml/objects/Game.gml:583"];
folded = __mmapi_debug_backtrace_fold(same_file, same_file_live, eb_try);
dcheck("two functions of one file with a native between them both stay", eb_has(folded, eb_agent + "1915") && eb_has(folded, eb_agent + "1073"));
dcheck("  while the catching function's second frame goes", eb_has(folded, eb_hooks + "312") == false);
deq("with no try callback learned, the catching function's is still proved", array_length(__mmapi_debug_backtrace_fold(traced, live, "")), array_length(traced) - 1);
deq("a live stack that matches nowhere leaves the backtrace whole", array_length(__mmapi_debug_backtrace_fold(traced, ["<callback 0x1>", "elsewhere.gml:3"], eb_try)), array_length(traced));
deq("  and so does none at all", array_length(__mmapi_debug_backtrace_fold(traced, undefined, eb_try)), array_length(traced));

// -- the message ---------------------------------------------------------------
deq("a thrown text's message is the text", __mmapi_debug_error_message("no such item"), "no such item");
deq("  without the backtrace it carries", __mmapi_debug_error_message(real_breaks), "boom");

// -- the break in words --------------------------------------------------------
deq("the break in words is the mod and the hook",
    __mmapi_debug_error_break_text({ kind: "error", error_kind: "hook", mod_name: "eb_mod", hook: "eb.hook" }), "error in eb_mod on eb.hook");
deq("  or the kind of call, when it was no hook",
    __mmapi_debug_error_break_text({ kind: "error", error_kind: "installer", mod_name: "eb_mod" }), "error in eb_mod installer");
deq("  and a function run by path has no mod",
    __mmapi_debug_error_break_text({ kind: "error", error_kind: "call" }), "error in (path call)");

// -- a handler that throws -----------------------------------------------------
function eb_handler(ctx) { eb_inner(); }
mmapi_mod_declare("eb_mod", "1");
mmapi_on("eb.hook", eb_handler);

deq("the switch starts off", debug.break_on_error, false);
mmapi_emit("eb.hook", undefined);
deq("with the switch off a handler's error pauses nothing", debug.paused, false);
deq("  and is counted", __mmapi_failure_counts()[$ "hook"], 1);

debug.break_on_error = true;
debug.game_frame = 77;
mmapi_emit("eb.hook", undefined);
deq("with the switch on it pauses the agent", debug.paused, true);
deq("  with a break of the error kind", debug.active_break.kind, "error");
deq("  that names the kind of call", debug.active_break.error_kind, "hook");
deq("  the mod", debug.active_break.mod_name, "eb_mod");
deq("  the hook", debug.active_break.hook, "eb.hook");
deq("  and the frame", debug.active_break.game_frame, 77);
deq("  and is the last break too", debug.last_break.kind, "error");
var message = debug.active_break.message;
deq("  with the error's message as the mod threw it, without the backtrace", message, "eb: no such item");
var stack = debug.active_break.stack;
deq("  and the stack of the throw: the throw, the handler's call, the dispatcher once, and this body", array_length(stack), 4);
dcheck("  whose first row is the throw and whose second is the handler's call, further down this file", stack[1].line > stack[0].line);
dcheck("  with the dispatcher under them, which is far up in the framework", stack[2].line < stack[0].line);
dcheck("  and this body last, further down than the throw", stack[3].line > stack[0].line);
// The function the traced call went through is in the error's own backtrace,
// and has no row.
var eb_traced = __mmapi_debug_traced_frames();
var eb_traced_rows = 0;
for (var et = 0; et < array_length(stack); et++) {
    if (eb_traced[$ stack[et].path + ":" + string(stack[et].line)] == true) { eb_traced_rows += 1; }
}
deq("  and no row for the function the traced call went through", eb_traced_rows, 0);
deq("    which is one the session learned", array_length(struct_get_names(eb_traced)), 6);
deq("  and one line in the log", eb_lines("[break] error in eb_mod on eb.hook @ game_frame 77"), 1);
deq("the error is still counted", __mmapi_failure_counts()[$ "hook"], 2);

// -- sitting at a break, a second error changes nothing -----------------------
var kept = debug.active_break;
mmapi_emit("eb.hook", undefined);
dcheck("a second error while the agent sits at the break leaves the break", debug.active_break == kept);
deq("  and writes no second line", eb_lines("[break] error in eb_mod on eb.hook"), 1);
deq("  though it is counted", __mmapi_failure_counts()[$ "hook"], 3);
eb_resume(debug);
mmapi_emit("eb.hook", undefined);
deq("after a resume the next error breaks again", eb_lines("[break] error in eb_mod on eb.hook"), 2);

// -- every kind of dispatch, called through the native ------------------------
function eb_filter_throws(value, ctx) { throw "eb: filter"; }
function eb_guard_throws(ctx) { throw "eb: guard"; }
function eb_override_throws(ctx) { throw "eb: override"; }
function eb_filter_doubles(value, ctx) { return value * 2; }
function eb_guard_vetoes(ctx) { return false; }
function eb_override_answers(ctx) { return "answered"; }
mmapi_filter("eb.filter", eb_filter_throws);
mmapi_guard("eb.guard", eb_guard_throws);
mmapi_override("eb.override", eb_override_throws);
mmapi_filter("eb.doubles", eb_filter_doubles);
mmapi_guard("eb.vetoes", eb_guard_vetoes);
mmapi_override("eb.answers", eb_override_answers);
eb_resume(debug);
deq("a filter that throws keeps the value", mmapi_apply_filters("eb.filter", 7, undefined), 7);
deq("  and breaks", debug.active_break.hook, "eb.filter");
eb_resume(debug);
deq("a guard that throws allows", mmapi_check_guards("eb.guard", undefined), true);
deq("  and breaks", debug.active_break.hook, "eb.guard");
eb_resume(debug);
dcheck("an override that throws answers nothing", mmapi_run_override("eb.override", undefined) == undefined);
deq("  and breaks", debug.active_break.hook, "eb.override");
eb_resume(debug);
deq("with the switch on a filter still gives its value", mmapi_apply_filters("eb.doubles", 4, undefined), 8);
deq("  a guard still vetoes", mmapi_check_guards("eb.vetoes", undefined), false);
deq("  an override still answers", mmapi_run_override("eb.answers", undefined), "answered");
deq("  and none of them pauses", debug.paused, false);

// -- a handler's self, with the switch off and on -------------------------------
// The framework calls a handler as a field of its registration's record, so a
// handler that is a plain function runs with that record as its self. The call
// through the native keeps that. A bare name in a handler then reads and writes
// the same struct with the switch on as with it off, and never the struct
// whose code dispatched the hook, which in the game is one of the game's own.
global.__eb_selves = [];
function eb_self_event(ctx) { array_push(global.__eb_selves, self); }
function eb_self_filter(value, ctx) { array_push(global.__eb_selves, self); return value; }
function eb_self_guard(ctx) { array_push(global.__eb_selves, self); return true; }
function eb_self_override(ctx) { array_push(global.__eb_selves, self); return undefined; }
mmapi_on("eb.self_event", eb_self_event);
mmapi_filter("eb.self_filter", eb_self_filter);
mmapi_guard("eb.self_guard", eb_self_guard);
mmapi_override("eb.self_override", eb_self_override);
var eb_site = {
    dispatch: function() {
        mmapi_emit("eb.self_event", undefined);
        mmapi_apply_filters("eb.self_filter", 1, undefined);
        mmapi_check_guards("eb.self_guard", undefined);
        mmapi_run_override("eb.self_override", undefined);
    },
};
debug.break_on_error = false;
eb_site.dispatch();
debug.break_on_error = true;
eb_site.dispatch();
var eb_selves = global.__eb_selves;
deq("each kind of handler ran with the switch off and with it on", array_length(eb_selves), 8);
var eb_same_self = true;
var eb_site_seen = false;
for (var eb_s = 0; eb_s < 4; eb_s++) {
    if (eb_selves[eb_s] != eb_selves[eb_s + 4]) { eb_same_self = false; }
    if (eb_selves[eb_s] == eb_site || eb_selves[eb_s + 4] == eb_site) { eb_site_seen = true; }
}
dcheck("each one's self is the same struct with the switch on as with it off", eb_same_self);
dcheck("  and is never the struct whose code dispatched the hook", eb_site_seen == false);
// A handler that leaves out var writes to its record, with the switch off and
// with it on.
function eb_bare_write(ctx) { eb_leaked = 7; }
mmapi_on("eb.bare_write", eb_bare_write);
var eb_writer = { dispatch: function() { mmapi_emit("eb.bare_write", undefined); } };
debug.break_on_error = false;
eb_writer.dispatch();
dcheck("a bare write in a handler does not land on the struct that dispatched", eb_writer[$ "eb_leaked"] == undefined);
debug.break_on_error = true;
eb_writer.dispatch();
dcheck("  with the switch on either", eb_writer[$ "eb_leaked"] == undefined);

// A handler bound to a struct of its own keeps that struct as its self.
var eb_owner = { tag: "owner" };
global.__eb_bound_selves = [];
function eb_bound_event(ctx) { array_push(global.__eb_bound_selves, self); }
mmapi_on("eb.self_bound", method(eb_owner, eb_bound_event));
var eb_bound_site = { dispatch: function() { mmapi_emit("eb.self_bound", undefined); } };
debug.break_on_error = false;
eb_bound_site.dispatch();
debug.break_on_error = true;
eb_bound_site.dispatch();
dcheck("a handler bound to its own struct keeps it, with the switch off and with it on",
    global.__eb_bound_selves[0] == eb_owner && global.__eb_bound_selves[1] == eb_owner);

// What a handler is given is the same through the native.
global.__eb_given = [];
function eb_given_event(ctx) { array_push(global.__eb_given, ctx); }
function eb_given_filter(value, ctx) { array_push(global.__eb_given, value); array_push(global.__eb_given, ctx); return value; }
function eb_given_guard(ctx) { array_push(global.__eb_given, ctx); return true; }
function eb_given_override(ctx) { array_push(global.__eb_given, ctx); return undefined; }
mmapi_on("eb.given_event", eb_given_event);
mmapi_filter("eb.given_filter", eb_given_filter);
mmapi_guard("eb.given_guard", eb_given_guard);
mmapi_override("eb.given_override", eb_given_override);
var eb_ctx = { tag: "ctx" };
mmapi_emit("eb.given_event", eb_ctx);
mmapi_apply_filters("eb.given_filter", 41, eb_ctx);
mmapi_check_guards("eb.given_guard", eb_ctx);
mmapi_run_override("eb.given_override", eb_ctx);
var eb_given = global.__eb_given;
deq("with the switch on each kind of handler is still called", array_length(eb_given), 5);
dcheck("  an event's with its context", eb_given[0] == eb_ctx);
dcheck("  a filter's with the value and its context", eb_given[1] == 41 && eb_given[2] == eb_ctx);
dcheck("  a guard's with its context", eb_given[3] == eb_ctx);
dcheck("  and an override's with its context", eb_given[4] == eb_ctx);

// -- an error with no backtrace -------------------------------------------------
// One that crossed no native call. The stack at the catch stands in.
__mmapi_debug_error_hit("hook", "eb_mod", "eb.direct", "a plain text");
deq("an error with no backtrace still breaks", debug.active_break.hook, "eb.direct");
deq("  with its text as the message", debug.active_break.message, "a plain text");
dcheck("  and the stack as it stands at the catch", is_array(debug.active_break.stack));

// One whose backtrace holds no frame that can be read. The stack at the catch
// stands in for it as well, so the break still says what led to the call.
eb_resume(debug);
__mmapi_debug_error_hit("hook", "eb_mod", "eb.unread", "boom\nVM backtrace:\n   0: a frame of a kind that is not known");
deq("an error whose frames cannot be read still breaks", debug.active_break.hook, "eb.unread");
dcheck("  with the rows of the stack as it stands at the catch", is_array(debug.active_break.stack) && array_length(debug.active_break.stack) > 0);

// -- a session that keeps no stack ---------------------------------------------
hidden.stack_off = true;
eb_resume(debug);
mmapi_emit("eb.hook", undefined);
deq("in a session that keeps no stack the break still fires", debug.active_break.hook, "eb.hook");
dcheck("  with no stack", debug.active_break.stack == undefined);
hidden.stack_off = false;

// -- the control file and the snapshot -----------------------------------------
test_fs_reset();
save_json_file(__mmapi_debug_control_path(), { emit: true });
__mmapi_debug_poll_control(debug);
deq("a control file without the switch leaves it as it is", debug.break_on_error, true);
save_json_file(__mmapi_debug_control_path(), { break_on_error: false });
__mmapi_debug_poll_control(debug);
deq("a file that carries it turns it off", debug.break_on_error, false);
save_json_file(__mmapi_debug_control_path(), { break_on_error: true });
__mmapi_debug_poll_control(debug);
deq("  and on", debug.break_on_error, true);
global.__fs[$ __mmapi_debug_control_path()] = undefined;
debug.engine_frame += 1;
__mmapi_debug_emit_state(debug, true);
var written = global.__fs[$ __mmapi_debug_state_path()];
dcheck("the snapshot carries the switch", is_string(written) && string_pos("\"break_on_error\":true", written) > 0);
dcheck("  and the break, with its kind and its mod", string_pos("\"kind\":\"error\"", written) > 0 && string_pos("\"mod_name\":\"eb_mod\"", written) > 0);

// -- the agent disabled ----------------------------------------------------------
eb_resume(debug);
mmapi_debug_set_enabled(false);
mmapi_emit("eb.hook", undefined);
deq("with the agent off nothing breaks", debug.paused, false);
mmapi_debug_set_enabled(true);

// -- an installer ----------------------------------------------------------------
// The framework's own installers throw off the engine, and the first error is
// the one kept. So the mod's installer is run with nothing beside it.
function eb_called_from() { return __mmapi_debug_stack_rows(debug_get_callstack(), "")[1].line; }
function eb_tick() { global.__eb_tick_line = eb_called_from(); throw "eb: tick"; }
mmapi_register(eb_tick);
eb_resume(debug);
var eb_all_installs = global.__mmapi_installs;
global.__mmapi_installs = [{ fn: eb_tick, mod_name: "eb_mod" }];
mmapi_run_installs();
global.__mmapi_installs = eb_all_installs;
deq("an installer that throws breaks", debug.active_break.kind, "error");
deq("  as its own kind of call", debug.active_break.error_kind, "installer");
deq("  from the mod whose installer it is", debug.active_break.mod_name, "eb_mod");
deq("  with the thrown text as its message", debug.active_break.message, "eb: tick");
dcheck("  with no hook", debug.active_break.hook == undefined);
var eb_tick_stack = debug.active_break.stack;
// The installer took its own line just ahead of its throw. The first row is
// held to be no earlier than that line, since the engine's line for a row can
// run a little ahead of the true one, and the framework's row under it, which
// is far up in the file, to be before it. The stack read at the catch starts
// in the framework.
dcheck("  and the stack of the throw, the installer first with the framework's row under it",
    is_array(eb_tick_stack) && array_length(eb_tick_stack) >= 2 && eb_tick_stack[0].line >= global.__eb_tick_line && eb_tick_stack[1].line < global.__eb_tick_line);
eb_resume(debug);
mmapi_run_installs();
// An installer's self is its record as well, with the switch off and on.
global.__eb_tick_selves = [];
function eb_self_tick() { array_push(global.__eb_tick_selves, self); }
mmapi_register(eb_self_tick);
var eb_game = { step_begin: function() { mmapi_run_installs(); } };
debug.break_on_error = false;
eb_game.step_begin();
debug.break_on_error = true;
eb_game.step_begin();
deq("an installer ran with the switch off and with it on", array_length(global.__eb_tick_selves), 2);
dcheck("  with the same self both times", global.__eb_tick_selves[0] == global.__eb_tick_selves[1]);
dcheck("  which is not the struct whose code ran the installers", global.__eb_tick_selves[0] != eb_game && global.__eb_tick_selves[1] != eb_game);
debug.break_on_error = false;
eb_resume(debug);
mmapi_log_set_sinks(false, false);
