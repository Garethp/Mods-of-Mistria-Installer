// A handler that throws, and a handler that returns a value that is not a
// string. Both leave the caller's name in the runtime, and both leave a line
// in the log that says what went wrong.

// The file sink fills the per-mod log buffers, so it has to be on to assert
// on log lines. It writes no file off-engine.
mmapi_log_set_sinks(false, true);

function ta_count_lines(lines, needle) {
    var found = 0;
    for (var i = 0; i < array_length(lines); i++) {
        if (string_pos(needle, lines[i]) > 0) { found += 1; }
    }
    return found;
}

function ta_throws(name, par) { throw "handler exploded"; }
function ta_number(name, par) { return 7; }

var ta_par = new PlayerAnimationRuntime();
var ta_type_line = "[WARN ] player.tool_attachment returned a value that is not a string, keeping the caller's name";

// The thrower is alone on the hook here.
mmapi_filter("player.tool_attachment", ta_throws, { mod_name: "throw_mod" });

ta_par.set_attachment("axe_copper");
deq("a handler that throws leaves the caller's name in place", ta_par.attachment, "axe_copper");
deq("  and the failure is logged against the mod that threw",
    ta_count_lines(mmapi_log_buffer_lines("throw_mod"),
        "[ERROR] mmapi hook player.tool_attachment: handler from throw_mod failed"), 1);
deq("  and no type warning is logged for it",
    ta_count_lines(mmapi_log_buffer_lines("mmapi"), ta_type_line), 0);

// The second handler runs after the thrower and hands back a number.
mmapi_filter("player.tool_attachment", ta_number, { mod_name: "number_mod" });

ta_par.set_attachment(undefined);
dcheck("a caller's value that is not a string is stored as passed, whatever a handler returns",
       ta_par.attachment == undefined);
deq("  and no type warning is logged for it",
    ta_count_lines(mmapi_log_buffer_lines("mmapi"), ta_type_line), 0);

ta_par.set_attachment("hoe_copper");
deq("a handler's value that is not a string is discarded, and the caller's name is stored",
    ta_par.attachment, "hoe_copper");
deq("  with a warning in the framework's log",
    ta_count_lines(mmapi_log_buffer_lines("mmapi"), ta_type_line), 1);
