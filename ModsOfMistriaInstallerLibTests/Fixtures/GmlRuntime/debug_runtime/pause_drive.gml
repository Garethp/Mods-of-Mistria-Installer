// The agent's pass and its pause drive, run whole. The pass is the first thing
// in a frame, ahead of the game's clock. It holds the engine's pause flag
// while the agent is paused, lets one frame through for a step, and counts the
// frames whose logic ran. A resume is made inside the pass. One asked for from
// inside the game, by the pause key, the debug window, or the console, is made
// by the pass that follows, so the game never runs a part of the frame it was
// asked in. The one resume made outside a pass is the agent letting go of the
// game when it is switched off.

mmapi_debug_set_enabled(true);
mmapi_log_set_sinks(false, true);
var debug = __mmapi_debug_state();
// The first pass sets the agent up from the engine's key table and its files,
// which only the game has. It is marked done, so each pass here is a plain one.
debug.probed = true;
test_fs_reset();

// Whether the engine's pause flag is held, which is what freezes a frame.
function pd_held() { return PAUSE_STATUS != PauseStatus.EMPTY; }

// The agent as a fresh session has it, running, with no breakpoints.
function pd_reset(debug) {
    debug.paused = false;
    debug.step_request = false;
    debug.resume_request = false;
    debug.frame_held = false;
    debug.active_break = undefined;
    debug.once_spent = undefined;
    debug.each_seen = {};
    debug.breakpoints = [];
    debug.hook_breakpoints = [];
    debug.break_on_error = false;
    PAUSE_STATUS = PauseStatus.EMPTY;
}

// -- running, and a pause ------------------------------------------------------
pd_reset(debug);
debug.game_frame = 100;
mmapi_debug_tick();
deq("a pass of a running agent counts its frame", debug.game_frame, 101);
deq("  and leaves the game running", pd_held(), false);
debug.paused = true;
mmapi_debug_tick();
deq("a pass of a paused agent counts none", debug.game_frame, 101);
deq("  and holds the frame", pd_held(), true);

// -- a step --------------------------------------------------------------------
debug.step_request = true;
mmapi_debug_tick();
deq("a step lets one frame through", pd_held(), false);
deq("  which is counted", debug.game_frame, 102);
deq("  and leaves the agent paused", debug.paused, true);
mmapi_debug_tick();
deq("  so the frame after it is held", pd_held(), true);
deq("  and not counted", debug.game_frame, 102);

// -- a pause the game made itself ------------------------------------------------
// The agent holds and releases its own bit of the flag, and leaves a pause the
// game made as it found it.
pd_reset(debug);
PAUSE_STATUS = PauseStatus.MENU;
debug.paused = true;
mmapi_debug_tick();
deq("a paused agent adds its bit to a pause the game made", PAUSE_STATUS, PauseStatus.MENU | PauseStatus.WINDOW);
mmapi_debug_tick();
deq("  and adds it the once", PAUSE_STATUS, PauseStatus.MENU | PauseStatus.WINDOW);
debug.step_request = true;
mmapi_debug_tick();
deq("a step takes the agent's bit off and leaves the game's", PAUSE_STATUS, PauseStatus.MENU);
mmapi_debug_tick();
__mmapi_debug_request_resume(debug);
mmapi_debug_tick();
deq("a resume leaves the game's pause as well", PAUSE_STATUS, PauseStatus.MENU);
debug.paused = true;
mmapi_debug_tick();
mmapi_debug_set_enabled(false);
deq("and so does the agent letting go when it is switched off", PAUSE_STATUS, PauseStatus.MENU);
mmapi_debug_set_enabled(true);
pd_reset(debug);

// -- a resume asked for from inside the game ----------------------------------
// At a level breakpoint whose condition always holds, each resume moves the
// game one frame. That frame is a whole one. The frame the resume was asked in
// stays held, and the next pass makes the resume and counts its frame once.
pd_reset(debug);
global.__pd = { level: 5 };
debug.breakpoints = [{ path: "global.__pd.level", op: "==", value: 5, mode: "level", enabled: true }];
debug.game_frame = 200;
mmapi_debug_tick();
deq("a level breakpoint that holds pauses the agent in the pass", debug.paused, true);
deq("  which holds the frame", pd_held(), true);
deq("  and counts none", debug.game_frame, 200);
__mmapi_debug_request_resume(debug);
deq("a resume asked for leaves the agent paused", debug.paused, true);
deq("  and the frame it was asked in held", pd_held(), true);
deq("  and waits for the next pass", debug.resume_request, true);
mmapi_debug_tick();
deq("the next pass makes the resume", debug.paused, false);
deq("  lets its frame run", pd_held(), false);
deq("  and counts that frame once", debug.game_frame, 201);
deq("  with nothing left asked for", debug.resume_request, false);
mmapi_debug_tick();
deq("the pass after it pauses at the breakpoint again", debug.paused, true);
deq("  with one frame run for the resume", debug.game_frame, 201);
for (var pd_r = 0; pd_r < 3; pd_r++) {
    __mmapi_debug_request_resume(debug);
    mmapi_debug_tick();
    mmapi_debug_tick();
}
deq("three more resumes run three more frames", debug.game_frame, 204);
deq("  and end paused at the breakpoint", debug.paused, true);

// The pause key asks the same way, so its resume is one frame as well.
__mmapi_debug_hotkey_toggle_pause();
deq("the pause key asks for the resume of a paused agent", debug.resume_request, true);
mmapi_debug_tick();
mmapi_debug_tick();
deq("  which runs one frame", debug.game_frame, 205);

// The pause key on a running game pauses it at once.
pd_reset(debug);
__mmapi_debug_hotkey_toggle_pause();
deq("the pause key pauses a running game", debug.paused, true);

// A resume asked for of a game that is running is nothing.
pd_reset(debug);
__mmapi_debug_request_resume(debug);
deq("a resume asked for of a running game asks for nothing", debug.resume_request, false);

// -- a hook that is dispatched on every frame ---------------------------------
// A draw hook is dispatched while the game is paused as well. A breakpoint on
// it pauses again one frame after each resume, and not in the frame the resume
// was asked in, where no frame has run yet.
pd_reset(debug);
debug.hook_breakpoints = [{ hook: "pd.draw", enabled: true }];
debug.game_frame = 300;
mmapi_debug_tick();
mmapi_emit("pd.draw", undefined);
deq("a dispatch of the hook pauses the agent", debug.paused, true);
deq("  in a frame that was counted", debug.game_frame, 301);
mmapi_debug_tick();
mmapi_emit("pd.draw", undefined);
var pd_first = debug.active_break;
__mmapi_debug_request_resume(debug);
mmapi_emit("pd.draw", undefined);
dcheck("a dispatch in the frame the resume was asked in changes nothing", debug.active_break == pd_first && debug.paused == true);
mmapi_debug_tick();
deq("the next pass resumes", debug.paused, false);
deq("  and counts its frame", debug.game_frame, 302);
mmapi_emit("pd.draw", undefined);
deq("the dispatch of that frame pauses the agent again", debug.paused, true);
dcheck("  at a break of its own", debug.active_break != pd_first && debug.active_break.hook == "pd.draw");
deq("  on the frame the resume ran", debug.active_break.game_frame, 302);
mmapi_debug_tick();
deq("  and the pass after it holds", pd_held(), true);
deq("  so each resume moved the game one frame", debug.game_frame, 302);

// A run to a hook, asked for at a pause with no break. The entry that fires
// once is not spent by a dispatch in the frame it was asked in.
pd_reset(debug);
debug.paused = true;
mmapi_debug_tick();
array_push(debug.hook_breakpoints, { hook: "pd.draw", enabled: true, once: true });
__mmapi_debug_request_resume(debug);
mmapi_emit("pd.draw", undefined);
dcheck("a dispatch in the frame the run was asked in does not spend the entry", debug.once_spent == undefined && debug.active_break == undefined);
mmapi_debug_tick();
deq("the next pass resumes", debug.paused, false);
deq("  with the entry still listed", array_length(debug.hook_breakpoints), 1);
mmapi_emit("pd.draw", undefined);
deq("  and the dispatch of the frame that ran stops the game at it", debug.active_break.hook, "pd.draw");
deq("  as the entry that fired once", debug.once_spent, "pd.draw");

// -- nothing else breaks in a held frame while a resume is asked for ----------
// No frame has run since the resume was asked for, so such a break waits.
pd_reset(debug);
debug.paused = true;
debug.break_on_error = true;
mmapi_debug_tick();
__mmapi_debug_request_resume(debug);
__mmapi_debug_error_hit("hook", "pd_mod", "pd.draw", "pd: thrown in a draw");
dcheck("an error in that time takes no break", debug.active_break == undefined);
mmapi_debug_break_each("pd.each");
dcheck("  nor does a label that is reached every time", debug.active_break == undefined);
mmapi_debug_break("pd.label", true);
dcheck("  nor a label with its condition", debug.active_break == undefined);
mmapi_debug_tick();
deq("the pass resumes", debug.paused, false);
mmapi_debug_break("pd.label", true);
deq("a label reached in the frame that ran breaks then, its edge untouched", debug.active_break.label, "pd.label");
pd_reset(debug);

// -- a break in a frame that runs stands ----------------------------------------
// A break waits only in a held frame. A step lets its frame run, so a break
// reached in it is taken, and it drops a resume that was asked for.
pd_reset(debug);
debug.hook_breakpoints = [{ hook: "pd.rare", enabled: true }];
debug.paused = true;
mmapi_debug_tick();
debug.step_request = true;
mmapi_debug_tick();
__mmapi_debug_request_resume(debug);
mmapi_emit("pd.rare", undefined);
deq("a hook dispatched in a stepped frame breaks, though a resume was asked for in it", debug.active_break.hook, "pd.rare");
deq("  and the resume is dropped", debug.resume_request, false);
mmapi_debug_tick();
deq("  so the next pass holds at the break", debug.paused, true);
deq("  with its frame held", pd_held(), true);
pd_reset(debug);

// -- the agent switched off ------------------------------------------------------
// Its pass no longer runs, so nothing would end a pause it held. The agent lets
// go of the game when it is switched off, and its keys do nothing.
pd_reset(debug);
debug.paused = true;
mmapi_debug_tick();
debug.step_request = true;
__mmapi_debug_request_resume(debug);
deq("the agent holds a paused game", pd_held(), true);
mmapi_debug_set_enabled(false);
deq("switched off, the agent resumes the game", debug.paused, false);
deq("  and releases the frame", pd_held(), false);
deq("  with no resume left asked for", debug.resume_request, false);
deq("  and no step", debug.step_request, false);
var pd_off_frame = debug.game_frame;
mmapi_debug_tick();
deq("the pass of an agent that is off does nothing", debug.game_frame, pd_off_frame);
__mmapi_debug_hotkey_toggle_pause();
deq("the pause key does nothing while the agent is off", debug.paused, false);
debug.paused = true;
__mmapi_debug_hotkey_step();
deq("  and neither does the step key", debug.step_request, false);
__mmapi_debug_hotkey_toggle_pause();
deq("  nor the pause key on a pause it finds", debug.resume_request, false);
debug.paused = false;
mmapi_debug_set_enabled(true);
mmapi_debug_tick();
deq("switched on again, the agent runs the game as it left it", debug.paused, false);
pd_reset(debug);

// A function a client's command calls can switch the agent off in the middle
// of a pass. The pass lets go and ends there, so a pause later in the batch or
// a breakpoint that holds does not leave the game held with the agent off.
function pd_switch_off() { mmapi_debug_set_enabled(false); return "off"; }
mmapi_debug_register_fn("pd_switch_off", pd_switch_off);
pd_reset(debug);
global.__fs[$ __mmapi_debug_state_path()] = undefined;
save_json_file(__mmapi_debug_control_path(), { rev: debug.applied_rev + 1, commands: [{ op: "call", fn: "pd_switch_off" }, { op: "pause" }] });
debug.control_count = debug.control_every;
mmapi_debug_tick();
deq("a batch that switches the agent off and then pauses leaves the agent off", debug.enabled, false);
deq("  with the game running", debug.paused, false);
deq("  and no frame held", pd_held(), false);
dcheck("  and a snapshot that says the game runs", string_pos("\"paused\":false", string(global.__fs[$ __mmapi_debug_state_path()])) > 0);
// The batch still gets its write, whatever the snapshot's switch says, so its
// revision lasts across a restart and the answer of its call can be read.
mmapi_debug_set_enabled(true);
pd_reset(debug);
global.__fs[$ __mmapi_debug_state_path()] = undefined;
var pd_off_rev = debug.applied_rev + 1;
save_json_file(__mmapi_debug_control_path(), { rev: pd_off_rev, commands: [{ op: "call", fn: "pd_switch_off" }] });
debug.control_count = debug.control_every;
mmapi_debug_tick();
var pd_off_text = string(global.__fs[$ __mmapi_debug_state_path()]);
deq("a batch that switches the agent off leaves it off", debug.enabled, false);
dcheck("  and still writes its snapshot, with its revision", string_pos("\"applied_rev\":" + string(pd_off_rev) + ",", pd_off_text) > 0);
dcheck("  and the answer of its call", string_pos("\"result\":\"off\"", pd_off_text) > 0);
// Switched off while it holds a pause, with the snapshot on, the agent writes
// once more, so the file does not go on saying that the game is paused.
mmapi_debug_set_enabled(true);
pd_reset(debug);
var pd_emit_was = debug.emit;
debug.emit = true;
debug.paused = true;
mmapi_debug_tick();
dcheck("a paused agent whose snapshot is on writes that it is paused", string_pos("\"paused\":true", string(global.__fs[$ __mmapi_debug_state_path()])) > 0);
mmapi_debug_set_enabled(false);
dcheck("switched off, it writes that the game runs", string_pos("\"paused\":false", string(global.__fs[$ __mmapi_debug_state_path()])) > 0);
debug.emit = pd_emit_was;
// The step key pressed after a resume was asked for takes its frame as a step.
mmapi_debug_set_enabled(true);
pd_reset(debug);
debug.paused = true;
mmapi_debug_tick();
__mmapi_debug_request_resume(debug);
__mmapi_debug_hotkey_step();
deq("the step key drops a resume that was asked for", debug.resume_request, false);
mmapi_debug_tick();
deq("  so the next pass lets one frame through", pd_held(), false);
deq("  and leaves the agent paused", debug.paused, true);
mmapi_debug_set_enabled(true);
global.__fs[$ __mmapi_debug_control_path()] = undefined;
pd_reset(debug);
mmapi_debug_tick();

// -- a label that is reached on every paused frame, and a step -----------------
// Code that runs while the game is paused reaches its label again on every
// frame. Reached again during the same pause it changes nothing, so a step
// that was asked for takes its frame.
pd_reset(debug);
debug.game_frame = 400;
mmapi_debug_tick();
mmapi_debug_break_each("pd.frozen");
deq("a label reached in a frame pauses the agent", debug.active_break.label, "pd.frozen");
var pd_label_break = debug.active_break;
mmapi_debug_tick();
mmapi_debug_break_each("pd.frozen");
dcheck("reached again in the paused frame it leaves the break as it is", debug.active_break == pd_label_break);
debug.step_request = true;
mmapi_debug_break_each("pd.frozen");
deq("  and leaves a step that was asked for", debug.step_request, true);
mmapi_debug_tick();
deq("the step takes its frame", pd_held(), false);
deq("  which is counted", debug.game_frame, 402);
mmapi_debug_break_each("pd.frozen");
dcheck("the label reached in the stepped frame breaks afresh", debug.active_break != pd_label_break && debug.active_break.label == "pd.frozen");
deq("  on the frame the step ran", debug.active_break.game_frame, 402);
mmapi_debug_tick();
deq("  and the pass after it holds", pd_held(), true);
deq("  with no further frame counted", debug.game_frame, 402);

// The labels are forgotten on a resume too. A label reached during one pause
// fires again in a later pause that began some other way.
__mmapi_debug_request_resume(debug);
mmapi_debug_tick();
deq("a resume leaves the label's pause", debug.paused, false);
debug.paused = true;
mmapi_debug_tick();
dcheck("a later pause that began another way has no break", debug.active_break == undefined);
mmapi_debug_break_each("pd.frozen");
dcheck("the label reached during that pause breaks, since the earlier pause is over",
    is_struct(debug.active_break) && debug.active_break.label == "pd.frozen");

// Two labels that are both reached on every paused frame settle the same way.
function pd_each_lines() {
    var lines = mmapi_log_buffer_lines("mmapi");
    var found = 0;
    for (var i = 0; i < array_length(lines); i++) {
        if (string_pos("mmapi_debug_break_each('pd.left')", lines[i]) > 0 || string_pos("mmapi_debug_break_each('pd.right')", lines[i]) > 0) { found += 1; }
    }
    return found;
}
pd_reset(debug);
mmapi_debug_tick();
for (var pd_f = 0; pd_f < 6; pd_f++) {
    mmapi_debug_break_each("pd.left");
    mmapi_debug_break_each("pd.right");
    mmapi_debug_tick();
}
deq("two labels reached on six paused frames write one line each", pd_each_lines(), 2);
debug.step_request = true;
mmapi_debug_break_each("pd.left");
mmapi_debug_break_each("pd.right");
deq("  and leave a step that was asked for", debug.step_request, true);
mmapi_debug_tick();
mmapi_debug_break_each("pd.left");
deq("after the step each is reached afresh", pd_each_lines(), 3);
pd_reset(debug);

// A new break does cancel a step that was asked for, since the game stops at
// the break.
pd_reset(debug);
debug.paused = true;
mmapi_debug_tick();
debug.step_request = true;
mmapi_debug_break_each("pd.new");
deq("a label first reached during a pause cancels a step that was asked for", debug.step_request, false);
pd_reset(debug);

// -- a fire-once entry from a client's file, through the pass -------------------
// The file is written anew ahead of each pass, as a client's is read anew, and
// a pass of a running game is made to poll.
function pd_client_once(debug) {
    save_json_file(__mmapi_debug_control_path(), { hook_breakpoints: [{ hook: "pd.once", once: true }] });
    debug.control_count = debug.control_every;
}
pd_reset(debug);
pd_client_once(debug);
mmapi_debug_tick();
mmapi_emit("pd.once", undefined);
deq("a once entry from a client's file fires", debug.active_break.hook, "pd.once");
pd_client_once(debug);
mmapi_debug_tick();
deq("  and is listed while the game sits at its break", array_length(debug.hook_breakpoints), 1);
// A step leaves the break, which removes the entry, and the file that still
// carries it does not bring it back.
debug.step_request = true;
pd_client_once(debug);
mmapi_debug_tick();
deq("a step removes the entry that fired", array_length(debug.hook_breakpoints), 0);
pd_client_once(debug);
mmapi_debug_tick();
deq("  and the next pass does not take it from the file again", array_length(debug.hook_breakpoints), 0);
mmapi_emit("pd.once", undefined);
dcheck("  so it does not fire a second time", debug.active_break == undefined);
// A resume asked for from inside the game is made ahead of the poll, on the
// list the last poll took.
global.__fs[$ __mmapi_debug_control_path()] = undefined;
pd_reset(debug);
mmapi_debug_tick();
pd_client_once(debug);
mmapi_debug_tick();
mmapi_emit("pd.once", undefined);
pd_client_once(debug);
mmapi_debug_tick();
__mmapi_debug_request_resume(debug);
pd_client_once(debug);
mmapi_debug_tick();
deq("a resume asked for inside the game leaves the break", debug.paused, false);
deq("  and removes the entry, which the file's copy does not bring back", array_length(debug.hook_breakpoints), 0);
mmapi_emit("pd.once", undefined);
deq("  so it does not fire again", debug.paused, false);
global.__fs[$ __mmapi_debug_control_path()] = undefined;
pd_reset(debug);

// -- a client's command in the pass that makes the resume ----------------------
// The resume was asked for a frame ago, so a command the file carries now
// comes after it.
pd_reset(debug);
debug.paused = true;
mmapi_debug_tick();
__mmapi_debug_request_resume(debug);
save_json_file(__mmapi_debug_control_path(), { rev: debug.applied_rev + 1, commands: [{ op: "pause" }] });
debug.control_count = debug.control_every;
mmapi_debug_tick();
deq("a client's pause in the same pass stands", debug.paused, true);
deq("  and the frame is held", pd_held(), true);
__mmapi_debug_request_resume(debug);
save_json_file(__mmapi_debug_control_path(), { rev: debug.applied_rev + 1, commands: [{ op: "step" }] });
debug.control_count = debug.control_every;
var pd_client_frame = debug.game_frame;
var pd_client_rev = debug.applied_rev + 1;
mmapi_debug_tick();
deq("a client's step in the pass that makes a resume is read", debug.applied_rev, pd_client_rev);
deq("  and finds the game running", debug.paused, false);
deq("  and asks for nothing", debug.step_request, false);
deq("  with the frame counted once", debug.game_frame, pd_client_frame + 1);
global.__fs[$ __mmapi_debug_control_path()] = undefined;
pd_reset(debug);
mmapi_log_set_sinks(false, false);
