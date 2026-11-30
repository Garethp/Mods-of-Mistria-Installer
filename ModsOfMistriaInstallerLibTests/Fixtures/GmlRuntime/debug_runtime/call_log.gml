// A call's log line. A successful call logs at Info, which waits for the batch
// to fill. A call that arrives through the file protocol is left to the batch.
// A call made by hand is followed by the flush the in-game surfaces make, which
// writes the file at once, and which writes nothing with the file sink off or
// with no line waiting.

test_fs_reset();
var log_path = mmapi_mod_data_dir("mmapi") + "/logs/mmapi.log";

function cl_add(x, y) { return x + y; }
mmapi_debug_register_fn("cl_add", cl_add);

__mmapi_debug_apply_call({ fn: "cl_add", args: [2, 3] });
__mmapi_debug_flush_call_log();
deq("with the file sink off a call still runs", __mmapi_debug_state().last_call.result, 5);
dcheck("  and the flush writes no log file", global.__fs[$ log_path] == undefined);

mmapi_log_set_sinks(false, true);
__mmapi_debug_apply_call({ fn: "cl_add", args: [4, 5] });
dcheck("a call alone, as the file protocol makes it, writes no file", global.__fs[$ log_path] == undefined);

__mmapi_debug_flush_call_log();
var written = global.__fs[$ log_path];
dcheck("the flush after a call made by hand writes the log file at once", is_string(written) && string_pos("[call] fn:cl_add -> 9", written) > 0);

test_fs_reset();
__mmapi_debug_flush_call_log();
dcheck("with no line waiting the flush writes nothing", global.__fs[$ log_path] == undefined);

// A function that throws when it is run through the agent is a failure of the
// call kind, and its line is an error.
function cl_boom() { throw "cl exploded"; }
mmapi_debug_register_fn("cl_boom", cl_boom);
__mmapi_debug_apply_call({ fn: "cl_boom", args: [] });
var cl_kinds = __mmapi_failure_counts();
deq("a function that throws through the agent is counted as a call failure", cl_kinds[$ "call"], 1);
var cl_lines = mmapi_log_buffer_lines("mmapi");
var cl_errors = 0;
for (var cl = 0; cl < array_length(cl_lines); cl++) {
    if (string_pos("[ERROR] [call] fn:cl_boom THREW", cl_lines[cl]) > 0) { cl_errors += 1; }
}
deq("  and logged as an error", cl_errors, 1);
__mmapi_debug_apply_call({ fn: "cl_add", args: [1, 1] });
deq("a call that returns is not counted", cl_kinds[$ "call"], 1);
var cl_tally = __mmapi_errors();
var cl_owner = __mmapi_debug_fn_record("cl_boom").mod_name;
deq("the failure is counted against the mod that registered the function", cl_tally.mods[$ cl_owner][$ "call"], 1);
deq("  and not as a call by path", cl_tally.path_calls, 0);
deq("  with the total moved by one", cl_tally.total, 1);
mmapi_log_set_sinks(false, false);

// With the agent's break on an error on, a function that throws when the agent
// runs it pauses the game, as an error of the call kind.
mmapi_debug_set_enabled(true);
var cl_agent = __mmapi_debug_state();
cl_agent.break_on_error = true;
__mmapi_debug_apply_call({ fn: "cl_boom", args: [] });
deq("with the break on an error on, a throwing call pauses the agent", cl_agent.paused, true);
deq("  as an error of the call kind", cl_agent.active_break.error_kind, "call");
deq("  from the mod that registered the function", cl_agent.active_break.mod_name, cl_owner);
dcheck("  with the message", string_pos("cl exploded", cl_agent.active_break.message) > 0);
dcheck("  and the stack of the throw", is_array(cl_agent.active_break.stack) && array_length(cl_agent.active_break.stack) > 0);
cl_agent.break_on_error = false;
cl_agent.paused = false;
cl_agent.active_break = undefined;
mmapi_debug_set_enabled(false);
