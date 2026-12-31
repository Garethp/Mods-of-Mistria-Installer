// This body runs after ahead_of_catalog.gml, the framework's files and the
// generated catalog file. A mod whose file runs here reads the catalog as the
// mod ahead of them did.

mmapi_log_set_sinks(false, true);

deq("after the generated file a declared hook is known", mmapi_hook_exists("rc.current_name"), true);
deq("  a name the catalog lacks is known to be absent", mmapi_hook_exists("rc.misspelled_too"), false);
deq("  and a hook's kind is known", mmapi_hook_kind("rc.filter"), "filter");

mmapi_on("rc.old_name", rc_third, { mod_name: "rc_after" });
mmapi_on("rc.misspelled_too", rc_quiet, { mod_name: "rc_after" });
mmapi_on("rc.filter", rc_quiet, { mod_name: "rc_after" });
deq("an old name warns as it is registered",
    rc_lines_with("rc_after", "rc.old_name is an old name for rc.current_name"), 1);
deq("  an unknown name warns", rc_lines_with("rc_after", "rc.misspelled_too: registered for unknown hook"), 1);
deq("  and the wrong directive warns",
    rc_lines_with("rc_after", "rc.filter is declared kind `filter` but was registered with mmapi_on"), 1);
deq("  three lines in all", array_length(mmapi_log_buffer_lines("rc_after")), 3);

mmapi_override("rc.take", rc_take, { mod_name: "rc_after" });
deq("a later mod's override on the claim-scoped hook draws the claim-scoped line",
    rc_lines_with("rc_after", "[INFO ] mmapi hook rc.take: override registered by both rc_ahead and rc_after. Claim-scoped"), 1);

global.rc_log = "";
mmapi_emit("rc.current_name", undefined);
deq("handlers registered under either name run on the current one, in the order registered", global.rc_log, "123");
