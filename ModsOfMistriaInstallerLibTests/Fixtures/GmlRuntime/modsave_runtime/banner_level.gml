// The framework's opening line and the log level. The line is written at the
// Info level whatever level the config file or a mod has set, and the level
// that was set stands after it.

test_fs_reset();
mmapi_log_set_sinks(false, true);
mmapi_config_save("mmapi", { log_level: "error" });

function bl_count(needle) {
    var lines = mmapi_log_buffer_lines("mmapi");
    var found = 0;
    for (var i = 0; i < array_length(lines); i++) {
        if (string_pos(needle, lines[i]) > 0) { found += 1; }
    }
    return found;
}

mmapi_run_installs();
deq("the opening line is written with the level set to error", bl_count("[INFO ] MMAPI starting."), 1);
deq("  as the first line", mmapi_log_buffer_lines("mmapi")[0], "[INFO ] MMAPI starting.");
deq("the level reads as configured once the first drain has run", mmapi_log_get_level(), MmapiLogLevel.Error);
mmapi_log_info("mmapi", "an info line after the first drain");
deq("  so a later info line is dropped", bl_count("an info line after the first drain"), 0);

// A mod can also set a level in code at top level, ahead of the first drain.
// The opening line is written all the same, and the level the mod set stands.
global.__mmapi_banner_logged = undefined;
global.__mmapi_io_ready = undefined;
global.__mmapi_log_level = undefined;
mmapi_log_set_level(MmapiLogLevel.Warn);
var bl_before = bl_count("MMAPI starting.");
mmapi_run_installs();
deq("the opening line is written with a level a mod set above info", bl_count("MMAPI starting."), bl_before + 1);
deq("  and that level stands after it", mmapi_log_get_level(), MmapiLogLevel.Warn);
mmapi_log_info("mmapi", "an info line under a mod's level");
deq("  so a later info line is dropped", bl_count("an info line under a mod's level"), 0);
