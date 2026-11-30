// A mod that excludes itself from the debugger's in-game listings. Its
// functions leave the agent's registry, which is what the window lists,
// whether they were registered before the call or after. They stay
// callable by name through the file protocol and stay in the catalog it
// publishes. The globals that carry its name are kept out of a listing.
// Another mod is untouched. The call is accepted during top-level boot alone.

test_fs_reset();
var debug = __mmapi_debug_state();

function ex_seen(a) { return "seen " + string(a); }
function ex_open(a) { return "open " + string(a); }

mmapi_mod_declare("ex_open_mod", "1");
mmapi_debug_register_fn("ex_open.fn", ex_open);

mmapi_mod_declare("ex_hidden_mod", "1");
mmapi_debug_register_fn("ex_hidden.before", ex_seen);
deq("a registered function is listed", struct_exists(debug.fns, "ex_hidden.before"), true);
deq("the call excludes the calling mod", mmapi_debug_exclude(), true);
deq("  and a second call answers the same", mmapi_debug_exclude(), true);
mmapi_debug_register_fn("ex_hidden.after", ex_seen, { description: "registered after the call" });

deq("a function registered before the call leaves the list", struct_exists(debug.fns, "ex_hidden.before"), false);
deq("  and one registered after never joins it", struct_exists(debug.fns, "ex_hidden.after"), false);
deq("another mod's function stays listed", struct_exists(debug.fns, "ex_open.fn"), true);
deq("the mod reads as excluded", __mmapi_debug_mod_excluded("ex_hidden_mod"), true);
deq("  and the other does not", __mmapi_debug_mod_excluded("ex_open_mod"), false);
dcheck("nothing in the agent's state names the excluded mod", string_pos("ex_hidden", __mmapi_debug_safe_json(debug)) == 0);

// ── still reachable by name ────────────────────────────────────────────────
__mmapi_debug_apply_call({ fn: "ex_hidden.after", args: [7] });
deq("an excluded function is still called by name", __mmapi_debug_last_call(debug).result, "seen 7");
dcheck("  and the record of the call is kept out of the agent's state", debug.last_call == undefined);
var catalog = __mmapi_debug_functions_json(debug);
dcheck("the published catalog still carries it", string_pos("ex_hidden.after", catalog) > 0);
dcheck("  with its description", string_pos("registered after the call", catalog) > 0);
dcheck("  beside the listed ones", string_pos("ex_open.fn", catalog) > 0);
__mmapi_debug_apply_call({ fn: "ex_open.fn", args: [3] });
deq("a listed function's call is recorded in the agent's state", debug.last_call.result, "open 3");
dcheck("  and takes the place of the excluded one", __mmapi_debug_answers().last_call == undefined);
debug.last_call = undefined;

// ── its globals ────────────────────────────────────────────────────────────
deq("the excluded mod's own global is kept out of a listing", __mmapi_debug_global_hidden("__ex_hidden_mod"), true);
deq("  with every global named under it", __mmapi_debug_global_hidden("__ex_hidden_mod_state"), true);
deq("  and a name that carries the mod's name behind other words", __mmapi_debug_global_hidden("__author_ex_hidden_mod_a1b2c"), true);
deq("  or ends with it", __mmapi_debug_global_hidden("__author_ex_hidden_mod"), true);
deq("a name that only starts the same way is listed", __mmapi_debug_global_hidden("__ex_hidden_model"), false);
deq("  wherever in the name it sits", __mmapi_debug_global_hidden("__author_ex_hidden_model_a1b2c"), false);
deq("another mod's global is listed", __mmapi_debug_global_hidden("__ex_open_mod"), false);
deq("  and so is one named under it", __mmapi_debug_global_hidden("__ex_open_mod_state"), false);
deq("the agent's state is listed", __mmapi_debug_global_hidden("__mmapi_debug"), false);
deq("  and the registry of excluded functions is not", __mmapi_debug_global_hidden("__mmapi_debug_hidden"), true);
deq("  nor any other global of the framework", __mmapi_debug_global_hidden("__mmapi_log_buffers"), true);
mmapi_mod_declare("ex_hidden_mod_state", "1");
deq("a mod named for an excluded mod's global does not bring it back", __mmapi_debug_global_hidden("__ex_hidden_mod_state"), true);

// A listing leaves out more than an excluded mod's globals. These are the
// names that belong to an excluded mod, and after them the framework's own.
deq("the excluded mod's own global belongs to it", __mmapi_debug_global_excluded("__ex_hidden_mod"), true);
deq("  and so does one named under it", __mmapi_debug_global_excluded("__ex_hidden_mod_cache"), true);
deq("another mod's global does not", __mmapi_debug_global_excluded("__ex_open_mod"), false);
deq("  nor does a global of the framework, which a listing leaves out for its own reason", __mmapi_debug_global_excluded("__mmapi_log_buffers"), false);
deq("a global of the framework is told by its name", __mmapi_debug_global_own("__mmapi_log_buffers"), true);
deq("  the agent's state among them", __mmapi_debug_global_own("__mmapi_debug"), true);
deq("  and a mod's global is not one", __mmapi_debug_global_own("__ex_open_mod"), false);
deq("  nor a name that only starts the same way", __mmapi_debug_global_own("__mmapiary"), false);

// One name is one function, whichever mod registered it last.
mmapi_mod_declare("ex_open_mod", "1");
mmapi_debug_register_fn("ex_hidden.before", ex_open);
deq("a listed mod that registers an excluded name takes it", struct_exists(debug.fns, "ex_hidden.before"), true);
dcheck("  out of the other registry", __mmapi_debug_hidden().fns[$ "ex_hidden.before"] == undefined);
// The other way round, the excluded mod takes the name back out of the list.
var ex_back_rev = debug.fns_rev;
mmapi_debug_register_fn("ex_hidden.before", ex_seen, { mod_name: "ex_hidden_mod" });
deq("an excluded mod that registers a listed name takes it out of the list", struct_exists(debug.fns, "ex_hidden.before"), false);
dcheck("  which moves the count, since the list lost a row", debug.fns_rev > ex_back_rev);
mmapi_debug_register_fn("ex_hidden.before", ex_open);

// ── only at boot ───────────────────────────────────────────────────────────
// The first drain ends top-level boot. From then on the call is refused, from
// an installer and from anywhere else, since the last declare no longer says
// who is calling.
mmapi_mod_declare("ex_installer_mod", "1");
global.__ex_result = undefined;
mmapi_register(function() { global.__ex_result = mmapi_debug_exclude(); });
mmapi_run_installs();
deq("a call from an installer is refused", global.__ex_result, false);
deq("  and excludes nothing", __mmapi_debug_mod_excluded("ex_installer_mod"), false);

mmapi_mod_declare("ex_late_mod", "1");
deq("after boot the call is refused wherever it is made", mmapi_debug_exclude(), false);
deq("  and excludes nothing", __mmapi_debug_mod_excluded("ex_late_mod"), false);
