// These checks cover mmapi_console_register. One descriptor feeds the console
// and the agent's function catalog, dotted names become a mod head with
// subcommands, arguments are coerced by type, late and repeated registrations
// behave, the game's own commands are never replaced, and a rebuilt console
// carries every mod command again.

test_console_reset();
mmapi_debug_set_enabled(true);
var cs = __mmapi_console_state();
cs.mode = "auto";
mmapi_mod_declare("warp_kit", "0.1.0");

function wk_warp(location, speed) {
    global.__wk_last = { location: location, speed: speed };
    return "warped to " + string(location);
}
function wk_list() { return ["town", "farm"]; }
function wk_ping() { return "pong"; }

var loc = { name: "location", type: "string" };
loc[$ "default"] = "town";
var speed = { name: "speed", type: "number", optional: true };

// ── registration ───────────────────────────────────────────────────────────
deq("register returns true", mmapi_console_register("warp_kit.warp", wk_warp, { description: "Warp the player", args: [loc, speed] }), true);
dcheck("register publishes the catalog entry too", __mmapi_debug_state().fns[$ "warp_kit.warp"] != undefined);
deq("register refuses a non-string name", mmapi_console_register(5, wk_warp), false);
deq("register refuses an empty name", mmapi_console_register("", wk_warp), false);
deq("register refuses a non-function", mmapi_console_register("warp_kit.bad", "nope"), false);
dcheck("registration alone touches no console", global.__bugger.commands.get("warp_kit") == undefined);

// ── the bridge installs it ─────────────────────────────────────────────────
mmapi_console_tick();
dcheck("the bridge installs the mod head", global.__bugger.commands.get("warp_kit") != undefined);
dcheck("  with the subcommand", global.__bugger.commands.get("warp_kit").subcommands.get("warp") != undefined);
deq("  the head's author is the mod", global.__bugger.commands.get("warp_kit").author_name, "warp_kit");

test_console_clear();
mmapi_console_execute("warp_kit warp farm 2");
deq("a mod command runs with its string arg", global.__wk_last.location, "farm");
deq("  and its number arg coerced", global.__wk_last.speed, 2);
dcheck("  and echoes the result", test_console_find("Called: warp_kit.warp -> \"warped to farm\""));

mmapi_console_execute("warp_kit warp");
deq("an argument default applies when omitted", global.__wk_last.location, "town");
dcheck("  an optional argument without a default is undefined", global.__wk_last.speed == undefined);

test_console_clear();
mmapi_console_execute("warp_kit");
dcheck("the head alone lists its subcommands", test_console_find("Commands: warp"));

test_console_clear();
mmapi_console_execute("warp_kit help");
dcheck("the head's help lists its subcommands one per line", test_console_find("SUBCOMMANDS:"));
dcheck("  with the signature and description", test_console_find("  warp [LOCATION] [SPEED]  Warp the player"));
test_console_clear();
mmapi_console_execute("warp_kit warp help");
dcheck("a mod command's help starts with its signature", test_console_find("warp [LOCATION] [SPEED]"));
dcheck("  then its arguments with defaults and types", test_console_find("  location [optional, default town]  string"));
dcheck("  and an optional argument without a default", test_console_find("  speed [optional]  number"));

// ── a later registration reaches the bridged console ───────────────────────
mmapi_console_register("warp_kit.list", wk_list, { description: "Known places" });
dcheck("a later registration waits for the tick", global.__bugger.commands.get("warp_kit").subcommands.get("list") == undefined);
mmapi_console_tick();
dcheck("  and is installed on the next tick", global.__bugger.commands.get("warp_kit").subcommands.get("list") != undefined);
test_console_clear();
mmapi_console_execute("warp_kit list");
dcheck("  and runs", test_console_find("[\"town\",\"farm\"]"));

// ── a name without a dot is a top-level command ────────────────────────────
mmapi_console_register("ping", wk_ping);
mmapi_console_tick();
test_console_clear();
mmapi_console_execute("ping");
dcheck("a dotless name is a top-level command", test_console_find("Called: ping -> \"pong\""));

// ── re-registration replaces the function ──────────────────────────────────
function wk_warp2(location, speed) {
    global.__wk_last = { location: "v2:" + string(location), speed: speed };
    return "v2";
}
mmapi_console_register("warp_kit.warp", wk_warp2, { description: "Warp v2", args: [loc] });
mmapi_console_tick();
mmapi_console_execute("warp_kit warp beach");
deq("re-registration replaces the function the console runs", global.__wk_last.location, "v2:beach");
deq("  and the catalog entry follows", __mmapi_debug_state().fns[$ "warp_kit.warp"].description, "Warp v2");
var wk_again = global.__bugger.commands.get("warp_kit").subcommands.get("warp");
deq("  and the console's command carries the new description", wk_again.help_text, "Warp v2");
deq("  and the new arguments", wk_again.args.count(), 1);

// A second registration under other argument names builds the console's
// command again, the once.
function wk_warp3(place) {
    global.__wk_last = { location: "v3:" + string(place) };
    return "v3";
}
mmapi_console_register("warp_kit.warp", wk_warp3, { description: "Warp v3", args: [{ name: "place", type: "string" }] });
mmapi_console_tick();
var wk_installed = cs.installs;
var wk_built = global.__bugger.commands.get("warp_kit").subcommands.get("warp");
dcheck("a registration under other argument names builds the console's command again", wk_built != wk_again);
mmapi_console_tick();
mmapi_console_register("warp_kit.elsewhere", wk_ping);
mmapi_console_tick();
dcheck("  which is built the once, and not again when another command is registered", global.__bugger.commands.get("warp_kit").subcommands.get("warp") == wk_built);
deq("  with no console bridged again for it", cs.installs, wk_installed);

// A registration made again with nothing new for a console to show builds
// nothing again, as a mod with no latch does on every frame.
var wk_same = global.__bugger.commands.get("warp_kit").subcommands.get("warp");
mmapi_console_register("warp_kit.warp", wk_warp3, { description: "Warp v3", args: [{ name: "place", type: "string" }] });
mmapi_console_tick();
dcheck("the same registration made again builds no new command", global.__bugger.commands.get("warp_kit").subcommands.get("warp") == wk_same);
// A new function with nothing else new runs at once, with no tick between.
function wk_warp3b(place) {
    global.__wk_last = { location: "v3b:" + string(place) };
    return "v3b";
}
mmapi_console_register("warp_kit.warp", wk_warp3b, { description: "Warp v3", args: [{ name: "place", type: "string" }] });
mmapi_console_execute("warp_kit warp cove");
deq("a new function registered with nothing else new runs at once", global.__wk_last.location, "v3b:cove");
// A registration that declares other arguments is built on the next tick.
// Until then the console's command runs as it was built, the function it had
// with the arguments its values were parsed for.
function wk_warp4(region, place) {
    global.__wk_last = { location: "v4:" + string(region) + "/" + string(place) };
    return "v4";
}
mmapi_console_register("warp_kit.warp", wk_warp4, { description: "Warp v3", args: [{ name: "region", type: "string" }, { name: "place", type: "string" }] });
mmapi_console_execute("warp_kit warp cove");
deq("a command run before the tick that builds it again runs as it was built", global.__wk_last.location, "v3b:cove");
mmapi_console_tick();
dcheck("other arguments under the same description build the command again", global.__bugger.commands.get("warp_kit").subcommands.get("warp") != wk_same);
mmapi_console_execute("warp_kit warp north cove");
deq("  and it then runs the new function with the new arguments", global.__wk_last.location, "v4:north/cove");
// What moves a registration on is who registered it, its description, and
// anything a descriptor holds, since the catalog publishes a descriptor whole.
var wk_five = { name: "n", type: "number" };
wk_five[$ "default"] = 5;
var wk_five_text = { name: "n", type: "number" };
wk_five_text[$ "default"] = "5";
dcheck("a default of a number and one of its text are two registrations", __mmapi_debug_fn_sign("m", "d", [wk_five]) != __mmapi_debug_fn_sign("m", "d", [wk_five_text]));
dcheck("  and the same registration by another mod", __mmapi_debug_fn_sign("one", "d", []) != __mmapi_debug_fn_sign("two", "d", []));
dcheck("  and a key of a descriptor that only the catalog carries", __mmapi_debug_fn_sign("m", "d", [{ name: "n", low: 0 }]) != __mmapi_debug_fn_sign("m", "d", [{ name: "n", low: 5 }]));
dcheck("  and an argument's help", __mmapi_debug_fn_sign("m", "d", [{ name: "n", help: "one" }]) != __mmapi_debug_fn_sign("m", "d", [{ name: "n", help: "two" }]));
// A function prints as its address. One made anew for each registration is
// the same registration all the same.
var wk_made_one = { name: "n" };
wk_made_one[$ "default"] = function() { return 1; };
var wk_made_two = { name: "n" };
wk_made_two[$ "default"] = function() { return 1; };
deq("a descriptor that holds a function made anew is one registration", __mmapi_debug_fn_sign("m", "d", [wk_made_one]), __mmapi_debug_fn_sign("m", "d", [wk_made_two]));
var wk_keys_one = { name: "n", type: "number", help: "h", low: 0, high: 9, step: 1, a: 1, b: 2, c: 3, d: 4, e: 5, f: 6 };
var wk_keys_two = { f: 6, e: 5, d: 4, c: 3, b: 2, a: 1, step: 1, high: 9, low: 0, help: "h", type: "number", name: "n" };
deq("a descriptor whose keys were set in another order is the same registration", __mmapi_debug_fn_sign("m", "d", [wk_keys_one]), __mmapi_debug_fn_sign("m", "d", [wk_keys_two]));
dcheck("  and a value under another key is another one", __mmapi_debug_fn_sign("m", "d", [{ name: "n", low: 0 }]) != __mmapi_debug_fn_sign("m", "d", [{ name: "n", high: 0 }]));
deq("two descriptors made apart that declare the same are one registration",
    __mmapi_debug_fn_sign("m", "d", [{ name: "n", type: "number", values: [1, 2] }]), __mmapi_debug_fn_sign("m", "d", [{ name: "n", type: "number", values: [1, 2] }]));
mmapi_console_register("warp_kit.warp", wk_warp3, { description: "Warp v3", args: [{ name: "place", type: "string" }] });
mmapi_console_tick();

// A name without a dot can be a command and the head of others. Registered
// again, the command is built again and keeps the subcommands under it.
function wk_solo() { return "solo"; }
function wk_solo_sub() { return "solo sub"; }
mmapi_console_register("solo", wk_solo, { description: "Solo v1" });
mmapi_console_register("solo.sub", wk_solo_sub);
mmapi_console_tick();
dcheck("a name without a dot carries a subcommand registered under it", global.__bugger.commands.get("solo").subcommands.get("sub") != undefined);
mmapi_console_register("solo", wk_solo, { description: "Solo v2" });
mmapi_console_tick();
deq("registered again, the command has the new description", global.__bugger.commands.get("solo").help_text, "Solo v2");
dcheck("  and carries its subcommand", global.__bugger.commands.get("solo").subcommands.get("sub") != undefined);
test_console_clear();
mmapi_console_execute("solo sub");
dcheck("  which runs", test_console_find("Called: solo.sub -> \"solo sub\""));
// The other order, a subcommand first and the bare name after it.
function wk_late_head() { return "head"; }
mmapi_console_register("duo.sub", wk_solo_sub);
mmapi_console_tick();
mmapi_console_register("duo", wk_late_head);
mmapi_console_tick();
dcheck("a bare name registered after its subcommand keeps that subcommand", global.__bugger.commands.get("duo").subcommands.get("sub") != undefined);
test_console_clear();
mmapi_console_execute("duo");
dcheck("  and runs as a command of its own", test_console_find("Called: duo -> \"head\""));

// A value a mod lists for an argument reaches the console as text, whatever
// the mod wrote, since the console completes a value by working on its text.
mmapi_console_register("warp_kit.speed", wk_ping, { args: [{ name: "gear", type: "number", values: [1, 2, "three"] }] });
mmapi_console_tick();
var wk_gear = global.__bugger.commands.get("warp_kit").subcommands.get("speed").args.get(0);
dcheck("the values a mod lists reach the console as texts", is_string(wk_gear.values[0]) && is_string(wk_gear.values[1]) && wk_gear.values[2] == "three");
deq("  with a number as its text", wk_gear.values[0], "1");

// ── the game's own commands are never replaced ─────────────────────────────
global.__wk_vanilla_ran = false;
global.__bugger.add_command(BuggerCommand("npc").help("the game's own").process(function(args) { global.__wk_vanilla_ran = true; }));
mmapi_console_register("npc.spawn", wk_ping);
mmapi_console_tick();
test_console_clear();
mmapi_console_execute("npc");
deq("a registration under a game command's name leaves that command in place", global.__wk_vanilla_ran, true);
mmapi_console_register("npc", wk_ping);
mmapi_console_tick();
global.__wk_vanilla_ran = false;
mmapi_console_execute("npc");
deq("a dotless registration over a game command is refused too", global.__wk_vanilla_ran, true);
mmapi_console_register("mmapi.evil", wk_ping);
mmapi_console_tick();
dcheck("the mmapi head is reserved", global.__bugger.commands.get("mmapi").subcommands.get("evil") == undefined);
test_console_clear();
mmapi_console_execute("mmapi status console");
dcheck("the status line counts the mod commands a console carries", test_console_find("Bridged: 1 instance, 9 mod commands"));

// A default that is a function shows the same whichever function it is.
// Registered again as another function with nothing else new, it is the one a
// command passes from then on.
function wk_cb_first() { return "first"; }
function wk_cb_second() { return "second"; }
function wk_cb_third() { return "third"; }
function wk_said(value) {
    if (typeof(value) == "method") { return value(); }
    return "typed " + string(value);
}
function wk_run(cb, also) { return wk_said(cb) + " and " + wk_said(also); }
function wk_cb_arg(name, fn) {
    var d = { name: name };
    d[$ "default"] = fn;
    return d;
}
mmapi_console_register("warp_kit.run", wk_run, { args: [wk_cb_arg("cb", wk_cb_first), wk_cb_arg("also", wk_cb_third)] });
mmapi_console_tick();
test_console_clear();
mmapi_console_execute("warp_kit run");
dcheck("a command passes each default that is a function", test_console_find("Called: warp_kit.run -> \"first and third\""));
mmapi_console_register("warp_kit.run", wk_run, { args: [wk_cb_arg("cb", wk_cb_second), wk_cb_arg("also", wk_cb_first)] });
mmapi_console_tick();
test_console_clear();
mmapi_console_execute("warp_kit run");
dcheck("registered again with other functions as those defaults, the command passes the new function for each", test_console_find("Called: warp_kit.run -> \"second and first\""));
deq("  which the agent's record holds as well", method_call(__mmapi_debug_state().fns[$ "warp_kit.run"].args[0][$ "default"], []), "second");

// ── a throwing mod command is reported, not raised ─────────────────────────
function wk_throws() { throw "kaboom"; }
mmapi_console_register("warp_kit.boom", wk_throws);
mmapi_console_tick();
test_console_clear();
// The file sink is on for this one command, so its log line can be read back.
mmapi_log_set_sinks(false, true);
mmapi_console_execute("warp_kit boom");
mmapi_log_set_sinks(false, false);
dcheck("a throwing mod command is reported on the console", test_console_find("Call error: warp_kit.boom: "));
dcheck("  with its message", test_console_find("kaboom"));
dcheck("  and none of the quoting the engine's text has", test_console_find("Call error: warp_kit.boom: \"") == false && test_console_find("\\\"") == false);
dcheck("  so the line reads as the mod threw it", test_console_find("Call error: warp_kit.boom: kaboom") && test_console_find("script error") == false);
var wk_log = mmapi_log_buffer_lines("warp_kit");
var wk_errors = 0;
for (var wl = 0; wl < array_length(wk_log); wl++) {
    if (string_pos("[ERROR] console command warp_kit.boom failed", wk_log[wl]) > 0) { wk_errors += 1; }
}
deq("  and logged for its mod as an error", wk_errors, 1);
var wk_kinds = __mmapi_failure_counts();
deq("  and counted as a command failure", wk_kinds[$ "command"], 1);

// The engine appends a VM backtrace to every script error. The console line
// keeps the message and drops the trace, whichever newline form it carries.
function wk_throws_trace() { throw "deep failure\nVM backtrace:\n   0: somewhere.gml:12"; }
mmapi_console_register("warp_kit.trace", wk_throws_trace);
mmapi_console_tick();
test_console_clear();
mmapi_console_execute("warp_kit trace");
dcheck("an error line keeps the message", test_console_find("Call error: warp_kit.trace: ") && test_console_find("deep failure"));
dcheck("  and drops the VM backtrace", test_console_find("VM backtrace") == false);
deq("error text trims an escaped newline before the trace",
    __mmapi_console_error_text("script error: \"boom\"\\nVM backtrace:\\n 0: x"), "script error: \"boom\"");

// With the agent's break on an error on, a command that throws pauses the
// game, as an error of the command kind.
var wk_agent = __mmapi_debug_state();
wk_agent.break_on_error = true;
mmapi_console_execute("warp_kit boom");
deq("with the break on an error on, a throwing command pauses the agent", wk_agent.paused, true);
deq("  as an error of the command kind", wk_agent.active_break.error_kind, "command");
deq("  from the mod that registered it", wk_agent.active_break.mod_name, "warp_kit");
dcheck("  with the message", string_pos("kaboom", wk_agent.active_break.message) > 0);
dcheck("  and the stack of the throw", is_array(wk_agent.active_break.stack) && array_length(wk_agent.active_break.stack) > 0);
wk_agent.break_on_error = false;
wk_agent.paused = false;
wk_agent.active_break = undefined;

// ── a rebuilt console carries every mod command again ──────────────────────
test_console_reset();
mmapi_console_tick();
dcheck("a fresh console carries the mod head again", global.__bugger.commands.get("warp_kit") != undefined);
dcheck("  including the late subcommand", global.__bugger.commands.get("warp_kit").subcommands.get("list") != undefined);
dcheck("  and the dotless command", global.__bugger.commands.get("ping") != undefined);
dcheck("  with the mmapi tree", global.__bugger.commands.get("mmapi") != undefined);

// ── the helpers ────────────────────────────────────────────────────────────
deq("mmapi_console_echo posts when a console exists", mmapi_console_echo("hello there"), true);
dcheck("  and the line is on the console", test_console_find("hello there"));
deq("mmapi_console_available is true", mmapi_console_available(), true);
deq("mmapi_console_execute returns true", mmapi_console_execute("ping"), true);

// ── the literal parser ─────────────────────────────────────────────────────
deq("parse_value: a number", mmapi_console_parse_value("3.5"), 3.5);
deq("parse_value: a negative number", mmapi_console_parse_value("-2"), -2);
deq("parse_value: true", mmapi_console_parse_value("true"), true);
deq("parse_value: false", mmapi_console_parse_value("false"), false);
dcheck("parse_value: null", mmapi_console_parse_value("null") == undefined);
deq("parse_value: text", mmapi_console_parse_value("1.2.3"), "1.2.3");
deq("parse_value: text with a sign alone", mmapi_console_parse_value("-"), "-");
var ref = mmapi_console_parse_value("@a.b");
deq("parse_value: an @path is a $ref", ref[$ "$ref"], "a.b");
deq("parse_value: a lone @ is text", mmapi_console_parse_value("@"), "@");
deq("parse_value: a non-string passes through", mmapi_console_parse_value(7), 7);

// ── a value on a console line ──────────────────────────────────────────────
// A line shows one line's worth of a value. A large value is encoded only that
// far, so a command that answers with one costs the line and not the value.
function wk_text(length) {
    var text = "";
    for (var i = 0; i < length; i++) { text += "a"; }
    return text;
}
var wk_big = [];
for (var b = 0; b < 2000; b++) { array_push(wk_big, { index: b, name: "entry_" + string(b) }); }
var wk_shown = __mmapi_console_show(wk_big);
deq("a large value is clipped to one line's worth", string_length(wk_shown), MMAPI_CONSOLE_SHOW_MAX + 3);
deq("  which is the start of its encoding", string_copy(wk_shown, 1, MMAPI_CONSOLE_SHOW_MAX), string_copy(__mmapi_debug_safe_json(wk_big), 1, MMAPI_CONSOLE_SHOW_MAX));
deq("  and three dots", string_copy(wk_shown, MMAPI_CONSOLE_SHOW_MAX + 1, 3), "...");
deq("a value of exactly one line's worth is shown whole", string_length(__mmapi_console_show(wk_text(MMAPI_CONSOLE_SHOW_MAX - 2))), MMAPI_CONSOLE_SHOW_MAX);
deq("  and one character more is clipped", string_length(__mmapi_console_show(wk_text(MMAPI_CONSOLE_SHOW_MAX - 1))), MMAPI_CONSOLE_SHOW_MAX + 3);
deq("a value that fits is shown whole", __mmapi_console_show(["town", "farm"]), "[\"town\",\"farm\"]");
deq("  and a word of the encoder's is shown bare", __mmapi_console_show(infinity), "Infinity");
