// The bar's install. Nothing happens while the agent is off. Then the toggle
// and the draw handler are registered once, the bar starts shown, the
// configured key resolves with a fallback, and the console's `mmapi bar`
// subcommand drives the same toggle.

mmapi_debug_set_enabled(false);
mmapi_bar_tick();
dcheck("a disabled agent installs no draw handler", mmapi_hook_stats().hooks[$ "ui.draw_gui"] == undefined);
deq("  and no toggle", test_binding_count("mmapi", 118), 0);

mmapi_debug_set_enabled(true);
var bs = __mmapi_bar_state();
bs.key_name = "F7";   // the config read is engine file IO, so the verdict is preset
mmapi_bar_tick();
deq("an enabled agent installs one draw handler", mmapi_hook_stats().hooks[$ "ui.draw_gui"], 1);
deq("  the toggle on F7 under mmapi", test_binding_count("mmapi", 118), 1);
deq("  and the bar starts shown", bs.visible, true);

mmapi_bar_tick();
mmapi_bar_tick();
deq("later ticks register nothing more", mmapi_hook_stats().hooks[$ "ui.draw_gui"], 1);
deq("  and no second toggle", test_binding_count("mmapi", 118), 1);

// ── the configured key ─────────────────────────────────────────────────────
var probe = { key_text: "?" };
var binding = __mmapi_bar_binding(probe, "PAGE_UP");
deq("a known name resolves to its key", binding.parts[0].code, 33);
deq("  and is the name kept", probe.key_text, "PAGE_UP");
binding = __mmapi_bar_binding(probe, "NOT_A_KEY");
deq("an unknown name falls back to F7", binding.parts[0].code, 118);
deq("  and F7 is the name kept", probe.key_text, "F7");

// ── the toggle ─────────────────────────────────────────────────────────────
__mmapi_bar_hotkey_toggle();
deq("the hotkey hides the bar", bs.visible, false);
__mmapi_bar_hotkey_toggle();
deq("  and shows it again", bs.visible, true);
deq("mmapi_debug_bar_set_visible returns the new state", mmapi_debug_bar_set_visible(false), false);
deq("  which mmapi_debug_bar_visible reads", mmapi_debug_bar_visible(), false);

// ── the console subcommand ─────────────────────────────────────────────────
test_console_reset();
var cs = __mmapi_console_state();
cs.mode = "auto";
mmapi_console_tick();
test_console_clear();
mmapi_console_execute("mmapi bar");
dcheck("mmapi bar alone reports the state", test_console_find("Bar: hidden, toggle with F7"));
mmapi_console_execute("mmapi bar on");
deq("mmapi bar on shows it", bs.visible, true);
dcheck("  and says so", test_console_find("Bar: shown"));
mmapi_console_execute("mmapi bar off");
deq("mmapi bar off hides it", bs.visible, false);
dcheck("  and says so", test_console_find("Bar: hidden"));
test_console_clear();
mmapi_console_execute("mmapi bar sideways");
dcheck("an unknown state prints the usage", test_console_find("Usage: mmapi bar [on|off]"));
deq("  and changes nothing", bs.visible, false);
test_console_clear();
mmapi_console_execute("mmapi help");
dcheck("mmapi help lists the bar subcommand with its key", test_console_find("  bar [on|off]: The debug bar (F7)"));
