// The installed catalog reads the same on either side of the generated file.
// This body is a mod whose file runs ahead of the framework's files and of the
// generated file. The test runs those next, and then after_catalog.gml.

mmapi_log_set_sinks(false, true);

// This counts the lines of a mod's log that hold the text.
function rc_lines_with(mod_name, needle) {
    var lines = mmapi_log_buffer_lines(mod_name);
    var found = 0;
    for (var i = 0; i < array_length(lines); i++) {
        if (string_pos(needle, lines[i]) > 0) { found += 1; }
    }
    return found;
}

function rc_first(ctx)  { global.rc_log += "1"; }
function rc_second(ctx) { global.rc_log += "2"; }
function rc_third(ctx)  { global.rc_log += "3"; }
function rc_quiet(ctx)  { }
function rc_take(ctx)   { return undefined; }

mmapi_on("rc.old_name", rc_first, { mod_name: "rc_ahead" });
mmapi_on("rc.current_name", rc_second, { mod_name: "rc_ahead" });
mmapi_on("rc.misspelled", rc_quiet, { mod_name: "rc_ahead" });
mmapi_on("rc.filter", rc_quiet, { mod_name: "rc_ahead" });
deq("ahead of the generated file an old name warns as it is registered",
    rc_lines_with("rc_ahead", "rc.old_name is an old name for rc.current_name"), 1);
deq("  an unknown name warns", rc_lines_with("rc_ahead", "rc.misspelled: registered for unknown hook"), 1);
deq("  and the wrong directive warns",
    rc_lines_with("rc_ahead", "rc.filter is declared kind `filter` but was registered with mmapi_on"), 1);
deq("  three lines in all", array_length(mmapi_log_buffer_lines("rc_ahead")), 3);
deq("the handler registered under the old name is held under the current one",
    array_length(mmapi_hook_info("rc.current_name").handlers), 2);
deq("  and none is held under the old name", array_length(mmapi_hook_info("rc.old_name").handlers), 0);

mmapi_override("rc.take", rc_take, { mod_name: "rc_ahead" });
mmapi_override("rc.take", rc_take, { mod_name: "rc_ahead_too" });
deq("a second mod's override on a claim-scoped hook draws the claim-scoped line",
    rc_lines_with("rc_ahead_too", "[INFO ] mmapi hook rc.take: override registered by both rc_ahead and rc_ahead_too. Claim-scoped"), 1);
deq("  and no other line", array_length(mmapi_log_buffer_lines("rc_ahead_too")), 1);

deq("a declared hook is known", mmapi_hook_exists("rc.current_name"), true);
deq("  a name the catalog lacks is known to be absent", mmapi_hook_exists("rc.misspelled"), false);
deq("  and a hook's kind is known", mmapi_hook_kind("rc.filter"), "filter");
