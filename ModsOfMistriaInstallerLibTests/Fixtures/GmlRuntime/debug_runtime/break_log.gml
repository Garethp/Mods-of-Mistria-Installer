// A level breakpoint fires on every frame its condition holds, which is what
// keeps the agent paused at it. The log line is another matter. A break is
// logged when it pauses the agent and when its condition comes to hold during
// a pause, so an agent that sits at a breakpoint writes one line and not one
// per frame. An edge breakpoint logs once per firing.

var debug = __mmapi_debug_state();
mmapi_log_set_sinks(false, true);

function bl_lines(needle) {
    var lines = mmapi_log_buffer_lines("mmapi");
    var count = 0;
    for (var i = 0; i < array_length(lines); i++) {
        if (string_pos(needle, lines[i]) > 0) { count += 1; }
    }
    return count;
}

// One frame of the check, with the pause state the frame began in.
function bl_frame(debug) {
    debug.entry_paused = debug.paused;
    __mmapi_debug_check_breakpoints(debug);
}

// The pass that makes a resume. It began with the agent paused, and the
// resume is made inside it, ahead of the check.
function bl_resume_pass(debug) {
    debug.entry_paused = true;
    __mmapi_debug_resume(debug);
    __mmapi_debug_check_breakpoints(debug);
}

// The agent as a resume leaves it, set by hand between two cases.
function bl_resume(debug) {
    debug.paused = false;
    debug.step_request = false;
    debug.active_break = undefined;
    debug.entry_paused = false;
}

global.__bl = { level: 5, second: 1, edge: 0 };
debug.breakpoints = [{ path: "global.__bl.level", op: "==", value: 5, mode: "level", enabled: true }];
bl_resume(debug);

bl_frame(debug);
deq("a level breakpoint that holds pauses the agent", debug.paused, true);
deq("  and is logged once", bl_lines("[break] global.__bl.level"), 1);
for (var f = 0; f < 30; f++) { bl_frame(debug); }
deq("thirty more frames paused at it add no line", bl_lines("[break] global.__bl.level"), 1);
dcheck("  while it stays the active break", debug.active_break != undefined && debug.active_break.path == "global.__bl.level");
deq("  and the agent stays paused", debug.paused, true);

bl_resume(debug);
bl_frame(debug);
deq("after a resume the next pause is logged again", bl_lines("[break] global.__bl.level"), 2);

// Two level breakpoints that hold at once.
array_push(debug.breakpoints, { path: "global.__bl.second", op: "==", value: 1, mode: "level", enabled: true });
bl_frame(debug);
deq("a second breakpoint that holds during the pause is logged once", bl_lines("[break] global.__bl.second"), 1);
for (var g = 0; g < 10; g++) { bl_frame(debug); }
deq("two held at once add no further line for the second", bl_lines("[break] global.__bl.second"), 1);
deq("  nor for the first", bl_lines("[break] global.__bl.level"), 2);

// A condition that stops holding and then holds again, all during one pause.
global.__bl.level = 0;
bl_frame(debug);
global.__bl.level = 5;
bl_frame(debug);
deq("a condition that comes to hold again during the pause is logged", bl_lines("[break] global.__bl.level"), 3);

// An edge breakpoint fires on the change alone, so it logs once per firing.
debug.breakpoints = [{ path: "global.__bl.edge", op: "==", value: 9, mode: "edge", enabled: true }];
bl_resume(debug);
bl_frame(debug);
deq("a new edge breakpoint takes its baseline without firing", bl_lines("[break] global.__bl.edge"), 0);
global.__bl.edge = 9;
bl_frame(debug);
deq("it logs when its condition becomes true", bl_lines("[break] global.__bl.edge"), 1);
for (var h = 0; h < 10; h++) { bl_frame(debug); }
deq("  and not again while the condition stays true", bl_lines("[break] global.__bl.edge"), 1);
mmapi_log_set_sinks(false, false);

mmapi_debug_set_enabled(true);
mmapi_log_set_sinks(false, true);
debug.breakpoints = [];
// ── a resume and the frame it is owed ──────────────────────────────────────
// A resume is made inside the agent's pass, and the frame of that pass runs
// before a level breakpoint may pause the game again. The pass itself, with a
// resume asked for from inside the game, is run whole in pause_drive.gml.
debug.breakpoints = [{ path: "global.__bl.level", op: "==", value: 5, mode: "level", enabled: true }];
bl_resume(debug);
bl_frame(debug);
deq("a level breakpoint that holds pauses the agent again", debug.paused, true);
debug.entry_paused = true;
__mmapi_debug_resume(debug);
__mmapi_debug_check_breakpoints(debug);
deq("the frame of a resume made during the pass is let run", debug.paused, false);
bl_frame(debug);
deq("  and the breakpoint pauses on the one after", debug.paused, true);
bl_resume(debug);
debug.breakpoints = [];

// ── a condition on whether the path is found ───────────────────────────────
// A path that is not found holds no condition, except one whose value is the
// text a missing path reads as.
var missing = mmapi_debug_resolve("global.__bl_nowhere.x");
deq("a path that is not found holds no ordinary condition", __mmapi_debug_condition_holds(missing, "==", undefined), false);
deq("  an inequality included", __mmapi_debug_condition_holds(missing, "!=", 5), false);
deq("it holds an equality with the text a missing path reads as", __mmapi_debug_condition_holds(missing, "==", "<unresolved>"), true);
deq("  and not the inequality", __mmapi_debug_condition_holds(missing, "!=", "<unresolved>"), false);
deq("a path that is found holds the inequality", __mmapi_debug_condition_holds(5, "!=", "<unresolved>"), true);
deq("  and not the equality", __mmapi_debug_condition_holds(5, "==", "<unresolved>"), false);
deq("no other operator holds against that text", __mmapi_debug_condition_holds(missing, ">", "<unresolved>"), false);

// An edge breakpoint on it fires once, when the path stops being found.
bl_resume(debug);
global.__bl_gone = { x: 1 };
debug.breakpoints = [{ path: "global.__bl_gone.x", op: "==", value: "<unresolved>", mode: "edge", enabled: true }];
bl_frame(debug);
deq("an edge breakpoint on a path that is found does not fire", debug.paused, false);
global.__bl_gone = undefined;
bl_frame(debug);
deq("  and fires when the path stops being found", debug.paused, true);
deq("  with the missing path's text as what it read", debug.last_break.got, "<unresolved>");
bl_resume(debug);
bl_frame(debug);
deq("  and not again while the path stays missing", debug.paused, false);
debug.breakpoints = [];

// A label break in code that runs while the game is paused is reached again
// every frame. It is logged for the pause and not for each of those frames.
bl_resume(debug);
mmapi_debug_break_each("bl_each");
deq("a label break pauses the agent", debug.paused, true);
deq("  and is logged once", bl_lines("mmapi_debug_break_each('bl_each')"), 1);
for (var k = 0; k < 20; k++) { mmapi_debug_break_each("bl_each"); }
deq("reached twenty more times while paused at it, it adds no line", bl_lines("mmapi_debug_break_each('bl_each')"), 1);
mmapi_debug_break_each("bl_next");
deq("a different label reached during the pause is logged", bl_lines("mmapi_debug_break_each('bl_next')"), 1);
bl_resume(debug);
mmapi_debug_break_each("bl_each");
deq("after a resume the same label is logged again", bl_lines("mmapi_debug_break_each('bl_each')"), 2);

// -- a label's condition is read as an `if` reads it ---------------------------
bl_resume(debug);
mmapi_debug_break("bl_count", 2);
deq("a label whose condition is a count above one breaks", debug.paused, true);
bl_resume(debug);
mmapi_debug_break("bl_zero", 0);
deq("  and one whose condition is zero does not", debug.paused, false);
mmapi_debug_break("bl_none", undefined);
deq("  nor one whose condition is not there", debug.paused, false);
mmapi_debug_break("bl_count", 0);
mmapi_debug_break("bl_count", 3);
deq("a count that went to zero and came back breaks again", debug.paused, true);
bl_resume(debug);
// An `if` reads a value of any kind, and the condition is read the same way.
mmapi_debug_break("bl_text", "yes");
deq("a condition that is a text is true, as an `if` reads it", debug.paused, true);
bl_resume(debug);
mmapi_debug_break("bl_struct", { any: 1 });
deq("  and so is one that is a struct", debug.paused, true);
bl_resume(debug);
mmapi_debug_break("bl_half", 0.5);
deq("  and a half is not", debug.paused, false);
mmapi_debug_break("bl_minus", -1);
deq("  nor a number below zero", debug.paused, false);

// -- two conditions that read alike ---------------------------------------------
// Each breakpoint keeps its own edge memory. A number and the text of that
// number are two conditions, and a level breakpoint and an edge one on the
// same condition are two as well.
global.__bl.typed = 1;
debug.hook_breakpoints = [];
debug.breakpoints = [{ path: "global.__bl.typed", op: "==", value: 1, mode: "edge", enabled: true },
    { path: "global.__bl.typed", op: "==", value: "1", mode: "edge", enabled: true }];
bl_resume(debug);
bl_frame(debug);
var bl_fired = 0;
for (var bt = 0; bt < 6; bt++) {
    bl_resume(debug);
    bl_frame(debug);
    if (debug.paused) { bl_fired += 1; }
}
deq("an edge breakpoint that holds from the start, beside one on the text of its number, fires on no frame", bl_fired, 0);
global.__bl.typed = 0;
debug.breakpoints = [{ path: "global.__bl.typed", op: "==", value: 1, mode: "level", enabled: true },
    { path: "global.__bl.typed", op: "==", value: 1, mode: "edge", enabled: true }];
bl_resume(debug);
bl_frame(debug);
global.__bl.typed = 1;
bl_frame(debug);
deq("an edge breakpoint behind a level one on the same condition fires on its change", debug.active_break.kind, "edge");
// A value that is live data stands still in the key.
var bl_live = { ticks: 0 };
var bl_key = __mmapi_debug_bp_signature({ path: "global.x", op: "==", value: bl_live });
bl_live.ticks = 50;
deq("a value that is a struct keys by its kind, whatever it holds", __mmapi_debug_bp_signature({ path: "global.x", op: "==", value: bl_live }), bl_key);
var bl_list = [1, 2];
var bl_list_key = __mmapi_debug_bp_signature({ path: "global.x", op: "==", value: bl_list });
array_push(bl_list, 3);
deq("  and one that is an array the same way", __mmapi_debug_bp_signature({ path: "global.x", op: "==", value: bl_list }), bl_list_key);
dcheck("  under another key than a struct has", bl_list_key != bl_key);
bl_resume(debug);
debug.breakpoints = [];

// -- a condition while the agent sits at another kind of break ---------------
// A break on a hook, an error, or a label keeps its place and its call stack.
// A condition that should fire is skipped for as long as the agent sits there,
// and it is checked again after the resume.
global.__bl.level = 5;
global.__bl.edge = 0;
bl_resume(debug);
debug.breakpoints = [];
debug.hook_breakpoints = [{ hook: "bl.held", enabled: true }];
mmapi_emit("bl.held", undefined);
deq("a hook breakpoint pauses the agent", debug.active_break.kind, "hook");
var bl_before = bl_lines("[break] global.__bl.level");
debug.breakpoints = [{ path: "global.__bl.level", op: "==", value: 5, mode: "level", enabled: true }];
for (var m = 0; m < 5; m++) { bl_frame(debug); }
deq("a level condition that holds does not take a hook break over", debug.active_break.kind, "hook");
dcheck("  which keeps its call stack", is_array(debug.active_break.stack));
deq("  and stays the last break", debug.last_break.kind, "hook");
deq("  with no line for the condition", bl_lines("[break] global.__bl.level"), bl_before);
deq("  and the agent still paused", debug.paused, true);
bl_resume_pass(debug);
deq("the frame of the resume is let run", debug.paused, false);
bl_frame(debug);
deq("  and the condition fires on the one after", debug.active_break.path, "global.__bl.level");
deq("  with its line", bl_lines("[break] global.__bl.level"), bl_before + 1);

// An edge condition that turned true during the stop is not marked as seen.
bl_resume(debug);
debug.hook_breakpoints = [{ hook: "bl.held", enabled: true }];
debug.breakpoints = [{ path: "global.__bl.edge", op: "==", value: 9, mode: "edge", enabled: true }];
bl_frame(debug);
deq("an edge condition that is false takes its baseline", debug.paused, false);
mmapi_emit("bl.held", undefined);
global.__bl.edge = 9;
for (var n = 0; n < 5; n++) { bl_frame(debug); }
deq("an edge that turns true during a hook break does not take it over", debug.active_break.kind, "hook");
bl_resume_pass(debug);
bl_frame(debug);
deq("  and fires after the resume, since it still holds", debug.active_break.path, "global.__bl.edge");
deq("  as an edge", debug.active_break.kind, "edge");

// One that stopped holding before the resume does not fire.
bl_resume(debug);
global.__bl.edge = 0;
bl_frame(debug);
mmapi_emit("bl.held", undefined);
global.__bl.edge = 9;
bl_frame(debug);
global.__bl.edge = 0;
bl_frame(debug);
bl_resume_pass(debug);
bl_frame(debug);
deq("an edge that turned true and false again during the stop does not fire", debug.paused, false);

// A label break holds its place the same way, and a manual pause does not.
debug.hook_breakpoints = [];
debug.breakpoints = [{ path: "global.__bl.level", op: "==", value: 5, mode: "level", enabled: true }];
bl_resume(debug);
mmapi_debug_break_each("bl_held_label");
bl_frame(debug);
deq("a level condition does not take a label break over", debug.active_break.kind, "mmapi_debug_break_each");
bl_resume(debug);
debug.paused = true;
bl_frame(debug);
deq("a condition that holds during a manual pause becomes the break", debug.active_break.path, "global.__bl.level");
bl_resume(debug);
debug.breakpoints = [];
mmapi_log_set_sinks(false, false);
