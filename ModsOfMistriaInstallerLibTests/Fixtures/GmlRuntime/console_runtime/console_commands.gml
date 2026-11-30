// The mmapi command tree, driven through the console's own parser. It carries
// the agent's switches and reports.

test_console_reset();
mmapi_debug_set_enabled(true);
var cs = __mmapi_console_state();
cs.mode = "auto";
mmapi_console_tick();
var debug = __mmapi_debug_state();

global.__cc_target = { value: 5, nested: { a: 1, b: [10, 20] } };

// ── usage ──────────────────────────────────────────────────────────────────
mmapi_console_execute("mmapi");
dcheck("mmapi alone prints the usage", test_console_find("Commands: status, pause"));
test_console_clear();
mmapi_console_execute("mmapi bogus");
dcheck("an unknown subcommand prints the usage", test_console_find("Commands: status, pause"));
test_console_clear();
mmapi_console_execute("mmapi help");
var help_lines = global.__bugger.cli.lines;
deq("help is a heading, one line per subcommand, and a closing line", array_length(help_lines), 14);
deq("  the heading first", help_lines[0], "Commands:");
deq("  then the subcommands in a fixed order", help_lines[1], "  status [console]: The agent's state, or the console's");
dcheck("  each with the way it is typed and its choices", test_console_find("  hooks [stats|wiring <hook>|liveness]: Hook reports"));
dcheck("  a required argument in angle brackets", test_console_find("  log <level>: Set the log level"));
dcheck("  and a fixed hotkey beside the command that shares it", test_console_find("  step: Advance one frame while paused (F10)"));
deq("  the closing line last", help_lines[13], "`mmapi <command> help` describes one.");
deq("a hotkey that is turned off is left out", __mmapi_console_with_key("The debug bar", "off"), "The debug bar");
deq("  and one that is set is shown", __mmapi_console_with_key("The debug bar", "F7"), "The debug bar (F7)");
test_console_clear();
mmapi_console_execute("mmapi hooks help");
help_lines = global.__bugger.cli.lines;
deq("a subcommand's help is one line", array_length(help_lines), 1);
dcheck("  the way it is typed, then what it does in full", string_pos("hooks [stats|wiring <hook>|liveness]: Hook reports. `stats` counts", help_lines[0]) == 1);
test_console_clear();
mmapi_console_execute("mmapi emit help");
deq("each subcommand has its own", global.__bugger.cli.lines[0], "emit <on|off>: Turn the state.json snapshot on or off.");
deq("  on one line", array_length(global.__bugger.cli.lines), 1);

// ── the literal parser ─────────────────────────────────────────────────────
// It is public. The debug window's value fields and a mod's own command
// read a typed value through it.
deq("a number is read as one", mmapi_console_parse_value("42"), 42);
deq("  a negative fraction too", mmapi_console_parse_value("-1.5"), -1.5);
deq("true is the Boolean", mmapi_console_parse_value("true"), true);
deq("  and so is false", mmapi_console_parse_value("false"), false);
dcheck("null is undefined", mmapi_console_parse_value("null") == undefined);
deq("anything else is text", mmapi_console_parse_value("hello"), "hello");
deq("  a version with two points included", mmapi_console_parse_value("1.2.3"), "1.2.3");
var ref = mmapi_console_parse_value("@global.__cc_target.nested.a");
dcheck("an @path is a reference to a live value", is_struct(ref) && ref[$ "$ref"] == "global.__cc_target.nested.a");
deq("a value that is not text passes through", mmapi_console_parse_value(7), 7);

// ── pause, step, resume ────────────────────────────────────────────────────
debug.game_frame = 40;
test_console_clear();
mmapi_console_execute("mmapi pause");
deq("pause sets the agent's pause", debug.paused, true);
dcheck("  and says so in the debug window's words", test_console_find("Paused: game_frame 40"));
mmapi_console_execute("mmapi step");
deq("step requests one frame while paused", debug.step_request, true);
// A resume typed here is asked for, and the agent's next pass makes it, so the
// game never runs a part of the frame the line was typed in.
test_console_clear();
mmapi_console_execute("mmapi resume");
dcheck("resume says so", test_console_find("Resumed"));
deq("  and asks the agent for it", debug.resume_request, true);
deq("  which stays paused until its next pass", debug.paused, true);
__mmapi_debug_take_resume_request(debug);
deq("the pass that follows clears the pause", debug.paused, false);
deq("  and the step request", debug.step_request, false);
deq("  and what was asked for", debug.resume_request, false);
// A pause typed after a resume, ahead of the pass, is the newer wish, and so
// is a step.
mmapi_console_execute("mmapi pause");
mmapi_console_execute("mmapi resume");
mmapi_console_execute("mmapi pause");
deq("a pause typed after a resume drops the resume that was asked for", debug.resume_request, false);
deq("  and leaves the agent paused", debug.paused, true);
mmapi_console_execute("mmapi resume");
mmapi_console_execute("mmapi step");
deq("a step typed after a resume asks for the step", debug.step_request, true);
deq("  and drops the resume", debug.resume_request, false);
// The status line reads a resume that is asked for as made, and names no break
// for a game that is on its way.
debug.active_break = { kind: "hook", hook: "game.one", game_frame: 40 };
debug.step_request = false;
test_console_clear();
mmapi_console_execute("mmapi status");
dcheck("status at a break names it", test_console_find("Agent: paused") && test_console_find("Break: hook game.one"));
mmapi_console_execute("mmapi resume");
test_console_clear();
mmapi_console_execute("mmapi status");
dcheck("status after a resume was asked for reads running", test_console_find("Agent: running"));
deq("  and names no break", test_console_find("Break: hook game.one"), false);
__mmapi_debug_take_resume_request(debug);
test_console_clear();
mmapi_console_execute("mmapi step");
dcheck("step while running is refused", test_console_find("Cannot step: not paused"));
deq("  and asks for no frame", debug.step_request, false);
debug.game_frame = 41;
mmapi_console_execute("mmapi pause");
test_console_clear();
mmapi_console_execute("mmapi step");
dcheck("a step names the frame it leaves and the one it reaches", test_console_find("Stepped: game_frame 41 -> 42"));
mmapi_console_execute("mmapi resume");
__mmapi_debug_take_resume_request(debug);
test_console_clear();
mmapi_console_execute("mmapi resume");
dcheck("resume of a game that is running says the same", test_console_find("Resumed"));

// ── status ─────────────────────────────────────────────────────────────────
test_console_clear();
mmapi_console_execute("mmapi status");
dcheck("status is one line on the agent", test_console_find("Agent: running, game_frame 41, emit off"));
deq("  and nothing else while no break is active", array_length(global.__bugger.cli.lines), 1);
debug.paused = true;
debug.emit = true;
debug.active_break = { path: "global.__cc_target.value", op: ">=", value: 3, got: 5, game_frame: 41 };
test_console_clear();
mmapi_console_execute("mmapi status");
dcheck("a paused agent with emit on reads so", test_console_find("Agent: paused, game_frame 41, emit on"));
dcheck("  with the breakpoint it is paused at on a second line", test_console_find("Break: global.__cc_target.value >= 3"));
debug.active_break = { kind: "mmapi_debug_break", label: "wave_three", game_frame: 41 };
test_console_clear();
mmapi_console_execute("mmapi status");
dcheck("a break made from mod code is shown by its label", test_console_find("Break: wave_three"));
debug.active_break = { kind: "hook", hook: "game.clock_tick", game_frame: 41 };
test_console_clear();
mmapi_console_execute("mmapi status");
dcheck("a break on a hook is shown by the hook's name", test_console_find("Break: hook game.clock_tick"));
debug.active_break = { kind: "error", error_kind: "hook", mod_name: "warp_kit", hook: "items.use_guard", game_frame: 41 };
test_console_clear();
mmapi_console_execute("mmapi status");
dcheck("a break on an error is shown by the mod and the hook", test_console_find("Break: error in warp_kit on items.use_guard"));
debug.paused = false;
debug.emit = false;
debug.active_break = undefined;
debug.client_emit = true;
test_console_clear();
mmapi_console_execute("mmapi status");
dcheck("emit a client asked for reads as on", test_console_find("Agent: running, game_frame 41, emit on"));
debug.client_emit = false;
test_console_clear();
mmapi_console_execute("mmapi status console");
dcheck("status console reports the bridge", test_console_find("Console: built by the game, mode auto, launch flag on"));
dcheck("  and what it bridged", test_console_find("Bridged: 1 instance, 0 mod commands"));
dcheck("  with no word on the agent", test_console_find("Agent:") == false);
test_console_clear();
mmapi_console_execute("mmapi status sideways");
dcheck("an unknown topic prints the usage", test_console_find("Usage: mmapi status [console]"));

// ── hooks ──────────────────────────────────────────────────────────────────
function cc_handler(ctx) {}
mmapi_on("cc.event", cc_handler);
test_console_clear();
mmapi_console_execute("mmapi hooks");
dcheck("hooks stats counts the hooks with handlers", test_console_find("Hooks: ") && test_console_find(" with handlers"));
dcheck("  and lists each", test_console_find("  cc.event: 1"));
test_console_clear();
mmapi_console_execute("mmapi hooks wiring cc.event");
dcheck("hooks wiring names the hook and counts its handlers", test_console_find("Handlers: cc.event, 1 in dispatch order"));
dcheck("  and lists each", test_console_find("event priority"));
test_console_clear();
mmapi_console_execute("mmapi hooks wiring cc.nothing");
dcheck("hooks wiring of an unhandled hook says so", test_console_find("No handlers: cc.nothing"));
test_console_clear();
mmapi_console_execute("mmapi hooks liveness");
dcheck("hooks liveness reports", test_console_find("Liveness: "));
dcheck("  and points at no list when there is none", test_console_find("Full list") == false);

// With a catalog installed, the hooks that never dispatched are silent. There
// are more of them than the console holds, so every name goes to the log and
// the console says where.
function cc_log_lines(needle) {
    var lines = mmapi_log_buffer_lines("mmapi");
    var count = 0;
    for (var i = 0; i < array_length(lines); i++) {
        if (string_pos(needle, lines[i]) > 0) { count += 1; }
    }
    return count;
}
var catalog = {};
for (var c = 0; c < 40; c++) { catalog[$ "cc.quiet_" + string(c)] = { kind: "event" }; }
catalog[$ "cc.event"] = { kind: "event" };
global.__mmapi_hook_catalog = catalog;
mmapi_emit("cc.event", undefined);
mmapi_emit("cc.stray", undefined);
mmapi_log_set_sinks(false, true);
test_console_clear();
mmapi_console_execute("mmapi hooks liveness");
dcheck("the console keeps to the summary", test_console_find("40 silent, 1 undeclared"));
dcheck("  and names no hook", test_console_find("cc.quiet_") == false);
dcheck("  and says where the lists are", test_console_find("Full list: mmapi.log"));
deq("the log has the summary", cc_log_lines("40 silent, 1 undeclared"), 1);
deq("  every silent hook, eight to a line", cc_log_lines("[liveness] silent: "), 5);
dcheck("  the last of them included", cc_log_lines("cc.quiet_39") == 1 && cc_log_lines("cc.quiet_0,") == 1);
deq("  and the hooks that dispatched outside the catalog", cc_log_lines("[liveness] undeclared: cc.stray"), 1);
mmapi_console_execute("mmapi log warn");
test_console_clear();
mmapi_console_execute("mmapi hooks liveness");
dcheck("with the log level above info the console says nothing was written", test_console_find("Full list: not written"));
mmapi_console_execute("mmapi log info");
mmapi_log_set_sinks(false, false);
global.__mmapi_hook_catalog = undefined;

// ── mods, log, emit ────────────────────────────────────────────────────────
mmapi_mod_declare("cc_mod", "1.2.3");
test_console_clear();
mmapi_console_execute("mmapi mods");
dcheck("mods counts the declared mods", test_console_find("Mods: "));
dcheck("  and lists each with its version", test_console_find("  cc_mod 1.2.3"));

mmapi_console_execute("mmapi log warn");
deq("log sets the shared level", mmapi_log_get_level(), MmapiLogLevel.Warn);
mmapi_console_execute("mmapi log info");
deq("  and back", mmapi_log_get_level(), MmapiLogLevel.Info);
test_console_clear();
mmapi_console_execute("mmapi log loud");
dcheck("log rejects an unknown level", test_console_find("Usage: mmapi log <trace|debug|info|warn|error>"));

test_console_clear();
mmapi_console_execute("mmapi emit on");
deq("emit on sets the session's switch", debug.emit, true);
dcheck("  and says so", test_console_find("Emit: on"));
test_console_clear();
mmapi_console_execute("mmapi emit off");
deq("emit off clears it", debug.emit, false);
dcheck("  and says so", test_console_find("Emit: off"));
debug.client_emit = true;
test_console_clear();
mmapi_console_execute("mmapi emit off");
dcheck("with a client still asking, emit off says it stays on", test_console_find("Emit: on, a client is asking for it"));
debug.client_emit = false;
test_console_clear();
mmapi_console_execute("mmapi emit sideways");
dcheck("anything else prints the usage", test_console_find("Usage: mmapi emit <on|off>"));

// The agent's own switch. The mmapi tree stays on the console while the agent
// is off, which is how a typed line switches the agent back on.
// The command runs with its own struct as self, and lets go of a game the
// agent holds paused.
debug.paused = true;
PAUSE_STATUS = PauseStatus.WINDOW;
test_console_clear();
mmapi_console_execute("mmapi agent off");
deq("agent off disables the agent for the session", debug.enabled, false);
dcheck("  and says that a paused game runs on", test_console_find("Agent: disabled. A paused game runs on."));
deq("  and resumes a game the agent held paused", debug.paused, false);
deq("  whose frame is held no longer", PAUSE_STATUS, PauseStatus.EMPTY);
// Pause, resume, and step are made by the agent's pass, which does not run
// while the agent is off. Each says so and changes nothing.
test_console_clear();
mmapi_console_execute("mmapi pause");
dcheck("pause with the agent off says the agent is off", test_console_find("The agent is off. `mmapi agent on` turns it on."));
deq("  and pauses nothing", debug.paused, false);
debug.paused = true;
test_console_clear();
mmapi_console_execute("mmapi step");
dcheck("step with the agent off says so too", test_console_find("The agent is off."));
deq("  and asks for no frame", debug.step_request, false);
test_console_clear();
mmapi_console_execute("mmapi resume");
dcheck("and so does resume", test_console_find("The agent is off."));
deq("  which asks for nothing", debug.resume_request, false);
debug.paused = false;
mmapi_console_execute("mmapi agent on");
deq("agent on enables it again", debug.enabled, true);
dcheck("  and says when it takes hold", test_console_find("Agent: enabled from the next frame"));
test_console_clear();
mmapi_console_execute("mmapi agent sideways");
dcheck("anything else prints the usage", test_console_find("Usage: mmapi agent <on|off>"));

// ── long lines wrap to the console's width ─────────────────────────────────
// The stand-in measures six pixels per character, and the bridge keeps a
// sixteen pixel margin, so a window of 316 holds fifty characters.
global.__bugger.cli.window.width = 316;
test_console_clear();
mmapi_console_execute("mmapi");
var wrapped = global.__bugger.cli.lines;
dcheck("a long sentence wraps into several lines", array_length(wrapped) >= 3);
var widest = 0;
for (var i = 0; i < array_length(wrapped); i++) {
    if (string_length(wrapped[i]) > widest) { widest = string_length(wrapped[i]); }
}
dcheck("  each within the console's width", widest <= 50);
dcheck("  continuation lines are indented", string_copy(wrapped[1], 1, 2) == "  ");
dcheck("  and break at spaces", string_char_at(wrapped[0], string_length(wrapped[0])) != " " && string_pos(" ", wrapped[0]) > 0);
var rejoined = wrapped[0];
for (var j = 1; j < array_length(wrapped); j++) {
    rejoined += " " + string_copy(wrapped[j], 3, string_length(wrapped[j]) - 2);
}
deq("  and the pieces rejoin to the original line", rejoined,
    "Commands: status, pause, resume, step, hooks, errors, mods, log, emit, agent, bar, window. `mmapi help` describes each.");

test_console_clear();
mmapi_console_echo("0123456789012345678901234567890123456789012345678901234567890123456789");
var hard = global.__bugger.cli.lines;
dcheck("a line without spaces is cut at the width", array_length(hard) >= 2);
widest = 0;
for (var k = 0; k < array_length(hard); k++) {
    if (string_length(hard[k]) > widest) { widest = string_length(hard[k]); }
}
dcheck("  within the console's width", widest <= 50);

// The game's own lines wrap too, because the bridge replaces the menu's post
// on each instance. Its help command joins every name into one string, and
// its catch echoes an error through the menu's own echo, which calls post.
test_console_clear();
global.__bugger.cli.post("Here is a list of available commands: schlep, anchor, t2, story_enabled, manana, warp_kit, show_room_transitions, profile_message, interact, show_instance_bbox, cull, grid, noclip");
var vanilla = global.__bugger.cli.lines;
dcheck("a line the game posts itself wraps", array_length(vanilla) >= 3);
widest = 0;
for (var v = 0; v < array_length(vanilla); v++) {
    if (string_length(vanilla[v]) > widest) { widest = string_length(vanilla[v]); }
}
dcheck("  within the console's width", widest <= 50);
dcheck("  with its continuation lines indented", string_copy(vanilla[1], 1, 2) == "  ");
test_console_clear();
global.__bugger.cli.echo("error: a message the console's own catch echoes through the menu's echo, which reaches the replaced post from inside the menu");
var echoed = global.__bugger.cli.lines;
dcheck("a line the game echoes wraps as well", array_length(echoed) >= 2);
widest = 0;
for (var e = 0; e < array_length(echoed); e++) {
    if (string_length(echoed[e]) > widest) { widest = string_length(echoed[e]); }
}
dcheck("  within the console's width", widest <= 50);

global.__bugger.cli.window.width = 2000;
test_console_clear();
mmapi_console_execute("mmapi");
deq("a wide window keeps the line whole", array_length(global.__bugger.cli.lines), 1);

// ── the hooks report's error section ───────────────────────────────────────
// It comes after the liveness checks, since its hooks would change their
// counts.
test_console_clear();
mmapi_console_execute("mmapi hooks");
// The handler failures follow the hook list as a section of their own.
function cc_line_index(needle) {
    var lines = global.__bugger.cli.lines;
    for (var i = 0; i < array_length(lines); i++) {
        if (string_pos(needle, lines[i]) > 0) { return i; }
    }
    return -1;
}
function cc_boom_a(ctx) { throw "cc a exploded"; }
function cc_boom_b(ctx) { throw "cc b exploded"; }
dcheck("with no handler failed there is no error section", test_console_find("Errors:") == false);
mmapi_on("cc.fail_one", cc_boom_a, { mod_name: "cc_quiet" });
mmapi_emit("cc.fail_one", undefined);
test_console_clear();
mmapi_console_execute("mmapi hooks");
dcheck("one mod failing on one hook reads in the singular", test_console_find("Errors: 1 mod, 1 hook"));
dcheck("  with the mod and its count on a row", test_console_find("  cc_quiet: 1"));
dcheck("  and the hook it failed on under it", cc_line_index("    cc.fail_one: 1") == cc_line_index("  cc_quiet: 1") + 1);
dcheck("  after the hook list", cc_line_index("Errors: 1 mod, 1 hook") > cc_line_index("  cc.event: 1"));
mmapi_on("cc.fail_one", cc_boom_b, { mod_name: "cc_loud" });
mmapi_on("cc.fail_two", cc_boom_b, { mod_name: "cc_loud" });
mmapi_emit("cc.fail_one", undefined);
mmapi_emit("cc.fail_two", undefined);
mmapi_emit("cc.fail_two", undefined);
test_console_clear();
mmapi_console_execute("mmapi hooks");
dcheck("two mods failing over two hooks read in the plural, with a hook both failed on counted once", test_console_find("Errors: 2 mods, 2 hooks"));
dcheck("  each mod with its count", test_console_find("  cc_loud: 3") && test_console_find("  cc_quiet: 2"));
dcheck("  the most failures first", cc_line_index("  cc_loud: 3") < cc_line_index("  cc_quiet: 2")
    && cc_line_index("  cc_loud: 3") > cc_line_index("Errors: 2 mods, 2 hooks"));
var cc_loud_row = cc_line_index("  cc_loud: 3");
dcheck("a mod's hooks follow its row, the most failures first",
    cc_line_index("    cc.fail_two: 2") == cc_loud_row + 1 && cc_line_index("    cc.fail_one: 1") == cc_loud_row + 2);
dcheck("  and the next mod's row comes after them", cc_line_index("  cc_quiet: 2") == cc_loud_row + 3);
dcheck("  with its own hook under it", cc_line_index("    cc.fail_one: 2") == cc_loud_row + 4);

// A mod that fails on more than five hooks shows five and says how many more.
for (var cm = 1; cm <= 7; cm++) {
    mmapi_on("cc.many_" + string(cm), cc_boom_a, { mod_name: "cc_many" });
    mmapi_emit("cc.many_" + string(cm), undefined);
}
test_console_clear();
mmapi_console_execute("mmapi hooks");
dcheck("the heading counts every hook that failed", test_console_find("Errors: 3 mods, 9 hooks"));
var cc_many_row = cc_line_index("  cc_many: 7");
dcheck("the mod with the most failures is now first", cc_many_row == cc_line_index("Errors: 3 mods, 9 hooks") + 1);
dcheck("  with five of its hooks, by name within the tie",
    cc_line_index("    cc.many_1: 1") == cc_many_row + 1 && cc_line_index("    cc.many_5: 1") == cc_many_row + 5);
dcheck("  and no sixth", test_console_find("    cc.many_6: 1") == false);
dcheck("  and a line for the rest", cc_line_index("    2 more not shown") == cc_many_row + 6);
dcheck("  before the next mod", cc_line_index("  cc_loud: 3") == cc_many_row + 7);

// ── mmapi errors ───────────────────────────────────────────────────────────
// The failures above were all hook handlers, with cc_many at 7, cc_loud at 3,
// and cc_quiet at 2.
test_console_clear();
mmapi_console_execute("mmapi errors");
dcheck("errors counts the mods and the failures", test_console_find("Errors: 3 mods, 12 errors"));
var cc_err_many = cc_line_index("  cc_many: 7");
dcheck("  the mod with the most first", cc_err_many == cc_line_index("Errors: 3 mods, 12 errors") + 1);
dcheck("  with its kinds under it, in the plural above one", cc_line_index("    hooks: 7") == cc_err_many + 1);
dcheck("  then the next mod", cc_line_index("  cc_loud: 3") == cc_err_many + 2 && cc_line_index("    hooks: 3") == cc_err_many + 3);
dcheck("  and no hook names", test_console_find("cc.many_1") == false);

// More kinds for one mod, and a method the agent calls by path. The method was
// registered by nobody, so its failure is counted and belongs to no mod.
__mmapi_failure_count("call", "cc_quiet");
__mmapi_failure_count("hotkey", "cc_quiet");
global.__cc_boom_target = { boom: function() { throw "cc path exploded"; } };
var cc_before_path = __mmapi_errors().total;
__mmapi_debug_apply_call({ path: "global.__cc_boom_target.boom", args: [] });
deq("a method called by path that throws is counted", __mmapi_errors().total, cc_before_path + 1);
deq("  as a call by path", __mmapi_errors().path_calls, 1);
deq("  of the call kind", __mmapi_errors().kinds[$ "call"], 2);
test_console_clear();
mmapi_console_execute("mmapi errors");
dcheck("a call by path is in the total and is not a mod", test_console_find("Errors: 3 mods, 15 errors"));
var cc_err_quiet = cc_line_index("  cc_quiet: 4");
dcheck("a mod's kinds come in the bar's order, each in the singular for one",
    cc_line_index("    hooks: 2") == cc_err_quiet + 1 && cc_line_index("    hotkey: 1") == cc_err_quiet + 2
    && cc_line_index("    call: 1") == cc_err_quiet + 3);
var cc_err_path = cc_line_index("  (path call): 1");
dcheck("the call by path has a row of its own after the mods", cc_err_path > cc_err_quiet);
deq("  the last but one line", cc_err_path, array_length(global.__bugger.cli.lines) - 2);
deq("  with its kind under it", global.__bugger.cli.lines[cc_err_path + 1], "    call: 1");

// Twenty mods at the most.
for (var cap = 1; cap <= 21; cap++) { __mmapi_failure_count("save", "cc_cap_" + string(cap)); }
test_console_clear();
mmapi_console_execute("mmapi errors");
dcheck("the heading counts every mod", test_console_find("Errors: 24 mods, 36 errors"));
dcheck("twenty are listed and a line says how many are not", test_console_find("  4 more not shown"));
dcheck("  with the call by path still after it", cc_line_index("  (path call): 1") == cc_line_index("  4 more not shown") + 1);

// With nothing counted.
var cc_tally = global.__mmapi_errors;
global.__mmapi_errors = undefined;
test_console_clear();
mmapi_console_execute("mmapi errors");
dcheck("with nothing failed the report is one line", test_console_find("Errors: none")
    && array_length(global.__bugger.cli.lines) == 1);
global.__mmapi_errors = cc_tally;

// Only a call by path counted.
global.__mmapi_errors = undefined;
__mmapi_failure_count("call", undefined);
test_console_clear();
mmapi_console_execute("mmapi errors");
dcheck("a call by path alone reads as no mod and one error", test_console_find("Errors: 0 mods, 1 error"));
dcheck("  with its row", test_console_find("  (path call): 1"));
global.__mmapi_errors = cc_tally;
