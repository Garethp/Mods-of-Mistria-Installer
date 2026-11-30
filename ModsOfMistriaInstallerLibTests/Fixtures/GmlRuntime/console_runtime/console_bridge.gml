// The console bridge's lifecycle, which is the gates that keep it off, the
// one-time install per console instance, and the re-bridge of a rebuilt console.

test_console_reset();
var cs = __mmapi_console_state();
cs.mode = "auto";

// A disabled agent is the first gate. The tick touches nothing. The verdict is
// set explicitly because the lazy gate reads mmapi.json, which is engine file
// IO this VM does not have.
mmapi_debug_set_enabled(false);
mmapi_console_tick();
deq("a disabled agent leaves the console with no commands", array_length(global.__bugger.commands.keys()), 0);
dcheck("  and its post is untouched", global.__bugger.cli[$ "__mmapi_post_original"] == undefined);

// The console mode is the second gate.
mmapi_debug_set_enabled(true);
cs.mode = "off";
mmapi_console_tick();
deq("mode off leaves the console with no commands", array_length(global.__bugger.commands.keys()), 0);
dcheck("  and its post is untouched", global.__bugger.cli[$ "__mmapi_post_original"] == undefined);

// Mode auto bridges a console the engine built.
cs.mode = "auto";
mmapi_console_tick();
dcheck("mode auto installs the mmapi command", global.__bugger.commands.get("mmapi") != undefined);
deq("  one instance bridged", cs.installs, 1);
deq("  the runner flag was read", cs.flag, "on");
deq("  text input was released on the fresh console", global.__bugger.cli.cli_input.releases, 1);
dcheck("  and the console's post was replaced with the wrapping one", global.__bugger.cli[$ "__mmapi_post_original"] != undefined);

// Later ticks on the same instance install nothing and release nothing.
var before = array_length(global.__bugger.commands.keys());
mmapi_console_tick();
mmapi_console_tick();
deq("a second tick installs nothing new", array_length(global.__bugger.commands.keys()), before);
deq("  and releases text input only once per instance", global.__bugger.cli.cli_input.releases, 1);
deq("  and bridges no new instance", cs.installs, 1);

// A rebuilt console is a fresh instance and is bridged again.
test_console_reset();
mmapi_console_tick();
dcheck("a fresh console instance gets the mmapi command", global.__bugger.commands.get("mmapi") != undefined);
deq("  bridged instances now 2", cs.installs, 2);
deq("  and its text input released", global.__bugger.cli.cli_input.releases, 1);
dcheck("  and its post wrapped", global.__bugger.cli[$ "__mmapi_post_original"] != undefined);

// With no console there is nothing to bridge, nothing is thrown, and the
// helpers say so.
global.__bugger = undefined;
mmapi_console_tick();
deq("no console means mmapi_console_available is false", mmapi_console_available(), false);
deq("  mmapi_console_echo returns false", mmapi_console_echo("nobody hears this"), false);
deq("  mmapi_console_execute returns false", mmapi_console_execute("mmapi"), false);

// The runner flag is read once per session, so a fresh module state re-reads it.
global.DEBUG_TOOLS = false;
global.__mmapi_console = undefined;
var cs2 = __mmapi_console_state();
cs2.mode = "auto";
mmapi_console_tick();
deq("the flag reads off when the runner says so", cs2.flag, "off");
global.DEBUG_TOOLS = true;
