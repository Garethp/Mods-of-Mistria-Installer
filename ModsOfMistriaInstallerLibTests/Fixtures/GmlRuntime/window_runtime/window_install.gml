// The window's install and its gates. Nothing registers while the agent is
// off. Then the toggle is registered once under mmapi, the configured key
// resolves with a fallback, the window refuses to open while the agent is off
// or no world room is up, a build the engine refuses is reported and leaves no
// window behind, a window whose anchor was rebuilt is forgotten, and the
// console's `mmapi window` subcommand drives the same open and close.

mmapi_debug_set_enabled(false);
mmapi_window_tick();
dcheck("a disabled agent installs no window", global[$ "__mmapi_window"] == undefined);
deq("  and no toggle", test_binding_count("mmapi", 119), 0);
deq("  and the window refuses to open", mmapi_debug_window_open(), "disabled");

mmapi_debug_set_enabled(true);
var ws = __mmapi_window_state();
ws.key_name = "F8";   // the config read is engine file IO, so the verdict is preset
mmapi_window_tick();
deq("an enabled agent registers the toggle on F8 under mmapi", test_binding_count("mmapi", 119), 1);
var toggle = global.__mmapi_binding_hotkeys[array_length(global.__mmapi_binding_hotkeys) - 1];
deq("  as a single key", array_length(toggle.binding.parts), 1);
deq("  which is F8", toggle.binding.parts[0].code, 119);

mmapi_window_tick();
mmapi_window_tick();
deq("later ticks register no second toggle", test_binding_count("mmapi", 119), 1);

// ── the configured key ─────────────────────────────────────────────────────
var probe = { key_text: "?" };
var binding = __mmapi_window_binding(probe, "F7");
deq("a known name resolves to its key", binding.parts[0].code, 118);
deq("  and is the name kept", probe.key_text, "F7");
binding = __mmapi_window_binding(probe, "SHIFT+F7");
deq("a chord is taken as written", array_length(binding.parts), 2);
deq("  held with SHIFT", binding.parts[0].code, 16);
deq("  and is the name kept", probe.key_text, "SHIFT+F7");
binding = __mmapi_window_binding(probe, "NOT_A_KEY");
deq("an unknown name falls back to the default", binding.parts[0].code, 119);
deq("  which is a single key", array_length(binding.parts), 1);
deq("  and the default's name is kept", probe.key_text, "F8");

// ── the gates on opening ───────────────────────────────────────────────────
global.__test_world_up = false;
deq("no world room refuses the open", mmapi_debug_window_open(), "no_world");
deq("  and leaves the window closed", mmapi_debug_window_is_open(), false);
deq("closing a closed window says so", mmapi_debug_window_close(), "not_open");
__mmapi_window_hotkey_toggle();
deq("the hotkey opens nothing without a world room", mmapi_debug_window_is_open(), false);

// The popup is engine-only, so the build throws here, which is the guarded
// path a refused build takes in the game.
global.__test_world_up = true;
deq("a build the engine refuses is reported", mmapi_debug_window_open(), "build_failed");
deq("  and leaves no window behind", mmapi_debug_window_is_open(), false);

// The game counts every menu it spawns in a stat that is saved with the game,
// and the window's popup is one. The count is put back after the build,
// whether the build finished or threw, so the window leaves the save alone.
// The popup here counts its spawn as the game's does, and then the build
// fails for want of the engine.
global.Menu = { Popup: 7 };
function menu_to_string(id) { return "popup"; }
function popup_creator(title) {
    global.__game_stats.menu_opens.popup += 1;
    throw "wi: no popup off the engine";
}
global.__game_stats.menu_opens.popup = 3;
deq("a build that counts its popup and then throws is reported", mmapi_debug_window_open(), "build_failed");
deq("  and the game's count of popup opens is as it was", global.__game_stats.menu_opens.popup, 3);
var wi_opens = __mmapi_window_opens_before();
global.__game_stats.menu_opens.popup += 1;
__mmapi_window_opens_restore(wi_opens);
deq("a build that finished puts the count back the same way", global.__game_stats.menu_opens.popup, 3);
global.__game_stats.menu_opens.popup = undefined;
dcheck("with no count to keep, nothing is kept", __mmapi_window_opens_before() == undefined);
__mmapi_window_opens_restore(undefined);
dcheck("  and nothing is written", global.__game_stats.menu_opens.popup == undefined);

// A build puts its popup on screen before it fills its lists. One that throws
// after that closes the popup, so a failed build leaves nothing up. The window
// reads as closed before the popup is closed.
global.__wi_closed = 0;
global.__wi_open_at_close = undefined;
ws.menu = { popup: { close: function() { global.__wi_closed += 1; global.__wi_open_at_close = mmapi_debug_window_is_open(); } } };
__mmapi_window_abandon_build(ws);
deq("a build that failed with its popup up closes that popup", global.__wi_closed, 1);
deq("  with the window already reading as closed", global.__wi_open_at_close, false);
deq("  and leaves no window behind", mmapi_debug_window_is_open(), false);
ws.menu = { popup: { close: function() { throw "close boom"; } } };
__mmapi_window_abandon_build(ws);
deq("a close that throws is contained", mmapi_debug_window_is_open(), false);

// ── a throw in the frame's update ──────────────────────────────────────────
// The game's UI calls the popup's think once a frame. A stand-in menu with
// none of the window's nodes makes it throw, and the throw stays inside.
mmapi_log_set_sinks(false, true);
ws.menu = { popup: undefined };
__mmapi_window_think();
__mmapi_window_think();
var wi_lines = mmapi_log_buffer_lines("mmapi");
var wi_think = 0;
for (var wi = 0; wi < array_length(wi_lines); wi++) {
    if (string_pos("window: the frame's update failed", wi_lines[wi]) > 0) { wi_think += 1; }
}
dcheck("a throw in the window's frame update is logged and not raised", wi_think >= 1);
deq("  and the window is left as it was", mmapi_debug_window_is_open(), true);
ws.menu = undefined;
mmapi_log_set_sinks(false, false);

// ── the agent switched off with the window open ───────────────────────────
// The window is the agent's own surface, and it closes with the agent.
global.__wi_closed = 0;
ws.menu = { popup: { close: function() { global.__wi_closed += 1; __mmapi_window_closed(); } }, controls: {} };
mmapi_debug_set_enabled(false);
mmapi_window_tick();
deq("a window that is open when the agent is switched off is closed", global.__wi_closed, 1);
deq("  and reads as closed", mmapi_debug_window_is_open(), false);
mmapi_window_tick();
deq("  and is closed the once", global.__wi_closed, 1);
mmapi_debug_set_enabled(true);

// ── a return to the title ──────────────────────────────────────────────────
ws.menu = { popup: undefined };
global.__anchor[$ "__mmapi_window"] = true;
mmapi_window_tick();
deq("a window on the live anchor is kept", mmapi_debug_window_is_open(), true);
global.__anchor[$ "__mmapi_window"] = undefined;
mmapi_window_tick();
deq("a window whose anchor was rebuilt is forgotten", mmapi_debug_window_is_open(), false);

// ── the console subcommand ─────────────────────────────────────────────────
test_console_reset();
var cs = __mmapi_console_state();
cs.mode = "auto";
mmapi_console_tick();
test_console_clear();
mmapi_console_execute("mmapi window");
dcheck("mmapi window alone reports the state", test_console_find("Window: closed, toggle with F8"));
global.__test_world_up = false;
test_console_clear();
mmapi_console_execute("mmapi window on");
dcheck("mmapi window on says why the window stayed closed", test_console_find("Cannot open: no world room is loaded"));
test_console_clear();
mmapi_console_execute("mmapi window off");
dcheck("mmapi window off on a closed window says so", test_console_find("Window: already closed"));
test_console_clear();
mmapi_console_execute("mmapi window sideways");
dcheck("an unknown state prints the usage", test_console_find("Usage: mmapi window [on|off]"));
test_console_clear();
mmapi_console_execute("mmapi help");
dcheck("mmapi help lists the window subcommand with its key", test_console_find("  window [on|off]: The debug window (F8)"));
global.__test_world_up = true;
