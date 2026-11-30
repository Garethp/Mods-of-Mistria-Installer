// In host mode, with the console key set to host and the launch flag off, the
// bridge builds the game's console itself from the first world frame, ticks
// it, leaves the save's menu counter as it found it, and builds again when the
// game rebuilt its UI. With the flag on it bridges the game's console as auto
// does, and a build that throws turns host mode off for the session.

global.DEBUG_TOOLS = false;
global.__bugger = undefined;
global.__mmapi_console = undefined;
mmapi_debug_set_enabled(true);
var cs = __mmapi_console_state();
cs.mode = "host";
global.__game_stats.menu_opens.bugger = 4;

// ── nothing is built outside a world room ──────────────────────────────────
global.__test_world_up = false;
mmapi_console_tick();
dcheck("no player, no console", global.__bugger == undefined);
deq("  and nothing built", cs.hosts, 0);
global.__test_world_up = true;
global.__test_room = "menu";
mmapi_console_tick();
dcheck("a menu room builds nothing either", global.__bugger == undefined);
global.__test_room = "world";

// ── the first world frame builds the console ───────────────────────────────
mmapi_console_tick();
dcheck("the first world frame builds the console", global.__bugger != undefined);
deq("  hosted", cs.hosted, true);
deq("  one console built", cs.hosts, 1);
deq("  the flag read off", cs.flag, "off");
dcheck("  the game's own commands are in it", global.__bugger.commands.get("npc") != undefined);
dcheck("  and the mmapi command", global.__bugger.commands.get("mmapi") != undefined);
deq("  bridged as instance 1", cs.installs, 1);
deq("  the save's menu counter is as it was", global.__game_stats.menu_opens.bugger, 4);
deq("  text input released", global.__bugger.cli.cli_input.releases, 1);
deq("  the host ticked the console", global.__bugger.updates, 1);

// ── later frames tick it and build nothing ─────────────────────────────────
mmapi_console_tick();
mmapi_console_tick();
deq("later frames tick the console", global.__bugger.updates, 3);
deq("  and build nothing", cs.hosts, 1);
deq("  and bridge nothing", cs.installs, 1);

test_console_clear();
mmapi_console_execute("mmapi status console");
dcheck("status console reports the host", test_console_find("Console: hosted by mmapi, mode host, launch flag off"));
deq("mmapi_console_available sees the hosted console", mmapi_console_available(), true);

// ── a scene with no player ─────────────────────────────────────────────────
// The build waits for the player. A console that is built is ticked on, so its
// keys work in a scene that has no player.
global.__test_world_up = false;
mmapi_console_tick();
deq("a built console is ticked in a scene with no player", global.__bugger.updates, 4);
deq("  and nothing is built again", cs.hosts, 1);
global.__test_world_up = true;

// ── the agent switched off ─────────────────────────────────────────────────
// The console was built here, so nothing else ticks it. It is ticked on with
// the agent off, and nothing else of the bridge runs.
mmapi_debug_set_enabled(false);
mmapi_console_tick();
mmapi_console_tick();
deq("a built console is ticked with the agent off", global.__bugger.updates, 6);
deq("  and nothing is built or bridged for it", cs.hosts + cs.installs, 2);
mmapi_debug_set_enabled(true);
mmapi_console_tick();
deq("  and it is ticked as before with the agent on again", global.__bugger.updates, 7);

// A console whose UI the game rebuilt is not ticked with the agent off.
mmapi_debug_set_enabled(false);
var ch_marked = global.__anchor[$ "__mmapi_console_host"];
global.__anchor[$ "__mmapi_console_host"] = undefined;
mmapi_console_tick();
deq("a console whose UI was rebuilt is not ticked with the agent off", global.__bugger.updates, 7);
global.__anchor[$ "__mmapi_console_host"] = ch_marked;
mmapi_debug_set_enabled(true);

// ── a mod command reaches the hosted console ───────────────────────────────
function hk_ping() { return "pong"; }
mmapi_console_register("host_kit.ping", hk_ping);
mmapi_console_tick();
test_console_clear();
mmapi_console_execute("host_kit ping");
dcheck("a mod command runs on the hosted console", test_console_find("Called: host_kit.ping -> \"pong\""));

// ── a rebuilt anchor seen in a scene with no player ────────────────────────
// The new console is built once the player is there. Until then the old one
// is kept as the hosted one, so that frame is come back to.
var ch_old = global.__bugger;
var ch_old_updates = ch_old.updates;
var ch_hosts = cs.hosts;
var ch_anchor = global.__anchor;
global.__anchor = {};
global.__test_world_up = false;
mmapi_console_tick();
mmapi_console_tick();
deq("a rebuilt UI seen with no player builds nothing yet", cs.hosts, ch_hosts);
deq("  and the console stays the hosted one", cs.hosted, true);
deq("  and the stale one is not ticked", ch_old.updates, ch_old_updates);
global.__test_world_up = true;
mmapi_console_tick();
deq("the first frame with the player builds the new console", cs.hosts, ch_hosts + 1);
dcheck("  which is another one", global.__bugger != ch_old);
deq("  and is ticked", global.__bugger.updates, 1);
global.__anchor = ch_anchor;
global.__anchor[$ "__mmapi_console_host"] = true;

// ── a rebuilt anchor means the game went through the title ─────────────────
var old_console = global.__bugger;
global.__anchor = {};
mmapi_console_tick();
dcheck("a rebuilt anchor gets a new console", global.__bugger != old_console);
deq("  three consoles built by now", cs.hosts, 3);
deq("  bridged as instance 3", cs.installs, 3);
dcheck("  with the mod command again", global.__bugger.commands.get("host_kit") != undefined);
deq("  the menu counter still as it was", global.__game_stats.menu_opens.bugger, 4);
deq("  and the new console ticked", global.__bugger.updates, 1);
deq("  the stale one is not", old_console.updates, 1);

// ── with the flag on, host mode bridges the game's console ─────────────────
global.DEBUG_TOOLS = true;
global.__mmapi_console = undefined;
cs = __mmapi_console_state();
cs.mode = "host";
test_console_reset();
mmapi_console_tick();
deq("flag on: the game's console is bridged", cs.installs, 1);
deq("  not hosted", cs.hosted, false);
deq("  nothing built", cs.hosts, 0);
deq("  and the bridge does not tick it", global.__bugger.updates, 0);
test_console_clear();
mmapi_console_execute("mmapi status console");
dcheck("  status console says the game built it", test_console_find("Console: built by the game, mode host"));

// ── mode auto never builds ─────────────────────────────────────────────────
global.DEBUG_TOOLS = false;
global.__bugger = undefined;
global.__mmapi_console = undefined;
cs = __mmapi_console_state();
cs.mode = "auto";
mmapi_console_tick();
dcheck("mode auto with the flag off builds nothing", global.__bugger == undefined);
deq("  and nothing is hosted", cs.hosted, false);

// ── a disabled agent builds nothing ────────────────────────────────────────
mmapi_debug_set_enabled(false);
global.__mmapi_console = undefined;
cs = __mmapi_console_state();
cs.mode = "host";
mmapi_console_tick();
dcheck("a disabled agent builds nothing", global.__bugger == undefined);
mmapi_debug_set_enabled(true);

// ── a build that throws turns host mode off for the session ────────────────
global.__test_bugger_init_throws = true;
global.__mmapi_console = undefined;
cs = __mmapi_console_state();
cs.mode = "host";
global.__game_stats.menu_opens.bugger = 9;
mmapi_log_set_sinks(false, true);
mmapi_console_tick();
dcheck("a failed build leaves no console", global.__bugger == undefined);
deq("  host mode is off for the session", cs.host_failed, true);
deq("  nothing counts as built", cs.hosts, 0);
deq("  the menu counter is as it was", global.__game_stats.menu_opens.bugger, 9);
mmapi_console_tick();
var ch_lines = mmapi_log_buffer_lines("mmapi");
var ch_failed = 0;
for (var ch = 0; ch < array_length(ch_lines); ch++) {
    if (string_pos("nothing to bridge (the host build failed", ch_lines[ch]) > 0) { ch_failed += 1; }
}
deq("  and the log gives the failed build as the reason nothing is bridged", ch_failed, 1);
mmapi_log_set_sinks(false, false);
global.__test_bugger_init_throws = false;

// ── an update that throws is not raised ────────────────────────────────────
global.__mmapi_console = undefined;
cs = __mmapi_console_state();
cs.mode = "host";
mmapi_console_tick();
deq("a fresh session builds again", cs.hosts, 1);
global.__test_bugger_update_throws = true;
mmapi_console_tick();
mmapi_console_tick();
deq("an update that throws leaves the console hosted", cs.hosted, true);
global.__test_bugger_update_throws = false;

global.DEBUG_TOOLS = true;
