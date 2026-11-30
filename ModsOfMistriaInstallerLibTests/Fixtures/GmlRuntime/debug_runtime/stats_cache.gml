// The agent publishes the hook statistics under a watchable global. Building
// them walks every handler of every hook, so the agent builds them again only
// when a registration or a handler failure has changed them. A marker written
// onto the published copy shows whether a publish kept that copy or built a
// new one.

var debug = __mmapi_debug_state();

function sc_quiet(ctx)  { global.sc_runs += 1; }
function sc_second(ctx) { global.sc_runs += 1; }
function sc_throws(ctx) { throw "handler exploded"; }

global.sc_runs = 0;

function sc_kept() {
    return global.__mmapi_debug_stats[$ "marker"] == 7;
}

deq("nothing is published before the first publish", global[$ "__mmapi_debug_stats"], undefined);
deq("  and no error counts exist yet", global[$ "__mmapi_errors"], undefined);
var start = __mmapi_hook_stats_revision();

__mmapi_debug_publish_stats(debug);
dcheck("the first publish builds the statistics", is_struct(global[$ "__mmapi_debug_stats"]));
dcheck("  and the error counts, which read zero", is_struct(global[$ "__mmapi_errors"])
    && global.__mmapi_errors.total == 0 && global.__mmapi_errors.path_calls == 0);

global.__mmapi_debug_stats.marker = 7;
for (var i = 0; i < 20; i++) { __mmapi_debug_publish_stats(debug); }
dcheck("twenty more publishes with nothing changed keep the same copy", sc_kept());

mmapi_on("sc.hook", sc_quiet, { mod_name: "sc_mod" });
deq("a registration counts as one change", __mmapi_hook_stats_revision(), start + 1);
dcheck("  and the published copy is the old one until the next publish", sc_kept());
__mmapi_debug_publish_stats(debug);
dcheck("the next publish builds a new copy", sc_kept() == false);
deq("  which carries the new handler", global.__mmapi_debug_stats.hooks[$ "sc.hook"], 1);
deq("  and its wiring", array_length(global.__mmapi_debug_stats.wiring[$ "sc_hook"]), 1);

global.__mmapi_debug_stats.marker = 7;
mmapi_on("sc.hook", sc_quiet, { mod_name: "sc_mod" });
deq("a duplicate registration is skipped and counts as no change", __mmapi_hook_stats_revision(), start + 1);
__mmapi_debug_publish_stats(debug);
dcheck("  so the copy is kept", sc_kept());

mmapi_emit("sc.hook", undefined);
deq("a dispatch runs the handler", global.sc_runs, 1);
deq("  and counts as no change", __mmapi_hook_stats_revision(), start + 1);
__mmapi_debug_publish_stats(debug);
dcheck("  so the copy is kept", sc_kept());

mmapi_on("sc.hook", sc_throws, { mod_name: "sc_bad" });
__mmapi_debug_publish_stats(debug);
deq("a second handler is published", global.__mmapi_debug_stats.hooks[$ "sc.hook"], 2);
deq("  with no failure against its mod yet", global.__mmapi_debug_stats.errors[$ "sc_bad"], undefined);

global.__mmapi_debug_stats.marker = 7;
var before = __mmapi_hook_stats_revision();
mmapi_emit("sc.hook", undefined);
deq("a handler failure counts as one change", __mmapi_hook_stats_revision(), before + 1);
__mmapi_debug_publish_stats(debug);
dcheck("the next publish builds a new copy", sc_kept() == false);
deq("  which carries the failure", global.__mmapi_debug_stats.errors[$ "sc_bad"], 1);

mmapi_emit("sc.hook", undefined);
mmapi_emit("sc.hook", undefined);
__mmapi_debug_publish_stats(debug);
deq("every failure is counted, the ones whose warning is held back too", global.__mmapi_debug_stats.errors[$ "sc_bad"], 3);

global.__mmapi_debug_stats = undefined;
__mmapi_debug_publish_stats(debug);
dcheck("a cleared global is built again with nothing changed", is_struct(global[$ "__mmapi_debug_stats"]));

// The public function is not the cached copy. It builds a new struct on every
// call, so a caller may keep or change what it was given.
var first = mmapi_hook_stats();
first.marker = 7;
var second = mmapi_hook_stats();
deq("mmapi_hook_stats() returns a new struct on every call", second[$ "marker"], undefined);
deq("  with the same contents", second.errors[$ "sc_bad"], 3);
