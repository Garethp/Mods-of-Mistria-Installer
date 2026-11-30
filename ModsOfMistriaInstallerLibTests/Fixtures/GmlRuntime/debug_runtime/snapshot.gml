// The agent's snapshot. The function catalog is most of it, and it reads the
// same until a function is registered. While paused the snapshot is built on
// every frame and written when something in it changed, with the cadence write
// going out regardless as the heartbeat. A forced write always goes out. A
// watch whose encoding reaches the limit is written as a word in its place,
// and so are a call's arguments, its result, and the value a breakpoint caught.

test_fs_reset();
var debug = __mmapi_debug_state();
deq("a session starts with the snapshot off", __mmapi_debug_emit_on(debug), false);
// The checks on what is written run with the switch on.
debug.emit = true;

function sn_has(needle) {
    var text = global.__fs[$ __mmapi_debug_state_path()];
    return is_string(text) && string_pos(needle, text) > 0;
}

// ── the catalog ────────────────────────────────────────────────────────────
function sn_one() { return 1; }
function sn_two() { return 2; }
mmapi_mod_declare("sn_mod", "1");
mmapi_debug_register_fn("sn_one", sn_one);
var first = __mmapi_debug_functions_json(debug);
dcheck("the catalog lists a registered function", string_pos("\"sn_one\"", first) > 0);
deq("a second read with nothing registered is the same text", __mmapi_debug_functions_json(debug), first);
mmapi_debug_register_fn("sn_two", sn_two);
dcheck("a function registered after a read is in the next read", string_pos("\"sn_two\"", __mmapi_debug_functions_json(debug)) > 0);
mmapi_debug_exclude();
dcheck("the catalog carries the functions of a mod that excluded itself", string_pos("\"sn_two\"", __mmapi_debug_functions_json(debug)) > 0);
dcheck("the kept text is not part of the agent's state", string_pos("sn_two", __mmapi_debug_safe_json(debug)) == 0);

// ── the snapshot file ──────────────────────────────────────────────────────
global.__sn = { value: 1 };
debug.watch_paths = ["global.__sn.value"];
debug.engine_frame = 100;
__mmapi_debug_emit_state(debug, false);
dcheck("a snapshot is written", sn_has("\"engine_frame\":100"));
dcheck("  with its heartbeat", sn_has("\"rev\":100"));
dcheck("  and the watch", sn_has("\"global.__sn.value\":1"));

debug.engine_frame = 101;
__mmapi_debug_emit_state(debug, false, true);
dcheck("asked for changes only, a frame where only the counter moved writes nothing", sn_has("\"engine_frame\":100"));

global.__sn.value = 2;
debug.engine_frame = 102;
__mmapi_debug_emit_state(debug, false, true);
dcheck("a changed watch is written on its own frame", sn_has("\"engine_frame\":102") && sn_has("\"global.__sn.value\":2"));

debug.engine_frame = 103;
debug.game_frame += 1;
__mmapi_debug_emit_state(debug, false, true);
dcheck("a stepped frame is written", sn_has("\"engine_frame\":103"));

debug.engine_frame = 104;
debug.paused = true;
__mmapi_debug_emit_state(debug, false, true);
dcheck("a pause is written", sn_has("\"engine_frame\":104") && sn_has("\"paused\":true"));

debug.engine_frame = 105;
__mmapi_debug_emit_state(debug, false, true);
dcheck("the next idle frame writes nothing", sn_has("\"engine_frame\":104"));

debug.engine_frame = 106;
__mmapi_debug_emit_state(debug, false, false);
dcheck("the cadence write goes out with nothing changed, as the heartbeat", sn_has("\"engine_frame\":106"));

debug.engine_frame = 107;
__mmapi_debug_emit_state(debug, true, true);
dcheck("a forced write goes out whatever changed", sn_has("\"engine_frame\":107"));

debug.emit = false;
debug.engine_frame = 108;
__mmapi_debug_emit_state(debug, false, false);
dcheck("with the snapshot switched off a cadence write is skipped", sn_has("\"engine_frame\":107"));
__mmapi_debug_emit_state(debug, true, false);
dcheck("  and a forced one still goes out", sn_has("\"engine_frame\":108"));
debug.emit = true;
debug.paused = false;

// ── what asks for the snapshot ─────────────────────────────────────────────
// The session's switch starts from mmapi.json, and a client asks through its
// control file for as long as that file exists. Either one is enough.
debug.emit = false;
debug.client_emit = false;
debug.engine_frame = 200;
__mmapi_debug_emit_state(debug, false, false);
dcheck("with nothing asking, a cadence write is skipped", sn_has("\"engine_frame\":200") == false);

save_json_file(mmapi_config_path("mmapi"), { debug_enabled: true, debug_emit: true });
__mmapi_debug_read_emit_key(debug);
deq("debug_emit in mmapi.json turns the switch on at the start", debug.emit, true);
save_json_file(mmapi_config_path("mmapi"), { debug_enabled: true });
__mmapi_debug_read_emit_key(debug);
deq("  and a config without the key leaves it off", debug.emit, false);

save_json_file(__mmapi_debug_control_path(), { emit: true, watch_paths: ["global.__sn.value"] });
__mmapi_debug_poll_control(debug);
deq("a control file that asks turns the snapshot on", __mmapi_debug_emit_on(debug), true);
deq("  without touching the session's switch", debug.emit, false);
debug.engine_frame = 201;
__mmapi_debug_emit_state(debug, false, false);
dcheck("  and the cadence write goes out", sn_has("\"engine_frame\":201"));

test_fs_corrupt(__mmapi_debug_control_path());
__mmapi_debug_poll_control(debug);
deq("a control file caught halfway through a write leaves the request standing", debug.client_emit, true);

save_json_file(__mmapi_debug_control_path(), { watch_paths: ["global.__sn.value"] });
__mmapi_debug_poll_control(debug);
deq("a control file that does not ask ends the request", __mmapi_debug_emit_on(debug), false);
save_json_file(__mmapi_debug_control_path(), { emit: false, watch_paths: ["global.__sn.value"] });
debug.emit = true;
__mmapi_debug_poll_control(debug);
deq("a control file cannot turn the session's switch off", __mmapi_debug_emit_on(debug), true);
debug.emit = false;

// A client may write the request and nothing else. The agent adopts a list
// only when the file carries one, so such a file leaves both lists alone.
debug.breakpoints = [{ path: "global.__sn.value", op: "==", value: 9, mode: "level", enabled: true }];
save_json_file(__mmapi_debug_control_path(), { emit: true });
__mmapi_debug_poll_control(debug);
deq("a control file that carries the request alone still asks", debug.client_emit, true);
deq("  and leaves the watch list as it was", array_length(debug.watch_paths), 1);
deq("  and the breakpoints", array_length(debug.breakpoints), 1);
save_json_file(__mmapi_debug_control_path(), { emit: true, watch_paths: [], breakpoints: [] });
__mmapi_debug_poll_control(debug);
deq("a file that carries empty lists empties both", array_length(debug.watch_paths) + array_length(debug.breakpoints), 0);
debug.watch_paths = ["global.__sn.value"];

save_json_file(__mmapi_debug_control_path(), { emit: true, watch_paths: ["global.__sn.value"] });
__mmapi_debug_poll_control(debug);
deq("the request stands while the file carries the field", debug.client_emit, true);
global.__fs[$ __mmapi_debug_control_path()] = undefined;
__mmapi_debug_poll_control(debug);
deq("  and ends when the control file is gone", __mmapi_debug_emit_on(debug), false);
debug.engine_frame = 202;
__mmapi_debug_emit_state(debug, false, false);
dcheck("  so the next cadence write is skipped", sn_has("\"engine_frame\":202") == false);
__mmapi_debug_emit_state(debug, true, false);
dcheck("  while a forced one still goes out", sn_has("\"engine_frame\":202"));
debug.emit = true;

// ── a result names the batch that asked for it ─────────────────────────────
// A batch at a revision already applied is dropped without a word, and the
// last result is left standing. The revision on a result lets a client tell
// its own answer from that earlier one.
function sn_add(a, b) { return a + b; }
function sn_boom() { throw "sn exploded"; }
// The mod declared above excluded itself, and the record of a call to an
// excluded mod's function is kept apart from the agent's state. These calls
// are about the record itself, so their functions belong to a listed mod.
mmapi_mod_declare("sn_open_mod", "1");
mmapi_debug_register_fn("sn_add", sn_add);
mmapi_debug_register_fn("sn_boom", sn_boom);
debug.applied_rev = 4;
save_json_file(__mmapi_debug_control_path(), { rev: 5, commands: [
    { op: "call", fn: "sn_add", args: [2, 3] }, { op: "keys", path: "global.__sn" }] });
__mmapi_debug_poll_control(debug);
deq("a call from a control file batch runs", debug.last_call.result, 5);
deq("  and its result carries the batch's revision", debug.last_call.rev, 5);
deq("  and so does a keys result", debug.last_keys.rev, 5);
dcheck("  and the call's record encodes with that revision", string_pos("\"rev\":5", __mmapi_debug_safe_json(debug.last_call)) > 0);

save_json_file(__mmapi_debug_control_path(), { rev: 5, commands: [{ op: "call", fn: "sn_add", args: [10, 10] }] });
__mmapi_debug_poll_control(debug);
deq("a batch at a revision already applied is dropped", debug.last_call.result, 5);
deq("  and the result left standing still names the earlier batch", debug.last_call.rev, 5);

save_json_file(__mmapi_debug_control_path(), { rev: 6, commands: [{ op: "call", fn: "sn_add", args: [10, 10] }] });
__mmapi_debug_poll_control(debug);
deq("the next batch runs", debug.last_call.result, 20);
deq("  and its result names its own revision", debug.last_call.rev, 6);

save_json_file(__mmapi_debug_control_path(), { rev: 7, commands: [{ op: "call", fn: "sn_boom", args: [] }] });
__mmapi_debug_poll_control(debug);
dcheck("a call that throws answers with the error", is_string(debug.last_call[$ "error"]));
deq("  under its batch's revision", debug.last_call.rev, 7);
save_json_file(__mmapi_debug_control_path(), { rev: 8, commands: [{ op: "call", fn: "sn_nothing", args: [] }] });
__mmapi_debug_poll_control(debug);
deq("a call to a name nothing registered answers not callable", debug.last_call[$ "error"], "not callable");
deq("  under its batch's revision", debug.last_call.rev, 8);
// A call that names nothing the agent can reach is answered as well, so a
// client that waits for its own revision is never left waiting.
save_json_file(__mmapi_debug_control_path(), { rev: 9, commands: [{ op: "call", path: "global.__sn_nowhere.method", args: [] }] });
__mmapi_debug_poll_control(debug);
dcheck("a call by path whose receiver is not found answers with an error", is_string(debug.last_call[$ "error"]));
deq("  under its batch's revision", debug.last_call.rev, 9);
save_json_file(__mmapi_debug_control_path(), { rev: 10, commands: [{ op: "call", path: "sn_alone", args: [] }] });
__mmapi_debug_poll_control(debug);
dcheck("a call by a path of one part answers with an error", is_string(debug.last_call[$ "error"]));
deq("  under its batch's revision", debug.last_call.rev, 10);
save_json_file(__mmapi_debug_control_path(), { rev: 11, commands: [{ op: "call", args: [] }] });
__mmapi_debug_poll_control(debug);
dcheck("a call with neither a function nor a path answers with an error", is_string(debug.last_call[$ "error"]));
deq("  under its batch's revision", debug.last_call.rev, 11);
dcheck("  and its record encodes with the error", string_pos("\"error\":", __mmapi_debug_safe_json(debug.last_call)) > 0);

// A file from outside can hold the wrong kind of thing in any place. Each
// such command is answered, and the rest of its batch still runs.
save_json_file(__mmapi_debug_control_path(), { rev: 26, commands: [{ op: "keys" }, { op: "call", fn: { not: "a name" } }] });
__mmapi_debug_poll_control(debug);
deq("a keys command that names no path is answered with its batch's revision", debug.last_keys.rev, 26);
deq("  as an error", debug.last_keys.error, "needs a path");
deq("a call whose fn is not a name is answered too", debug.last_call.error, "fn is not a name");
deq("  with its batch's revision", debug.last_call.rev, 26);
save_json_file(__mmapi_debug_control_path(), { rev: 27, commands: [{ op: "call", fn: { not: "a name" } }, { op: "call", fn: "sn_add", args: [4, 4] }] });
__mmapi_debug_poll_control(debug);
deq("  and does not stop the commands after it", debug.last_call.result, 8);
// A revision that is no number names no batch, so none of its commands run.
save_json_file(__mmapi_debug_control_path(), { rev: "28", commands: [{ op: "call", fn: "sn_add", args: [9, 9] }] });
__mmapi_debug_poll_control(debug);
deq("a file whose rev is a text runs none of its commands", debug.last_call.result, 8);
deq("  and leaves the applied revision as it was", debug.applied_rev, 27);

__mmapi_debug_apply_call({ fn: "sn_add", args: [1, 1] });
deq("a call made in the game runs", debug.last_call.result, 2);
dcheck("  and carries no revision", debug.last_call.rev == undefined);
dcheck("  which its record encodes as null", string_pos("\"rev\":null", __mmapi_debug_safe_json(debug.last_call)) > 0);
global.__fs[$ __mmapi_debug_control_path()] = undefined;
__mmapi_debug_poll_control(debug);
debug.force_emit = false;

// ── which frames ask for changes only ──────────────────────────────────────
deq("running, the cadence write always goes out", __mmapi_debug_emit_only_changes(false, true), false);
deq("paused, the cadence write goes out too", __mmapi_debug_emit_only_changes(true, true), false);
deq("paused, a frame off the cadence writes only a change", __mmapi_debug_emit_only_changes(true, false), true);

// ── the error counts are a path a client can watch ─────────────────────────
// sn_boom threw above when it was called through the agent, so at least one
// failure of the call kind is counted. A watch reads the counts like any other
// path, and they reach the snapshot.
var sn_errors = __mmapi_errors();
dcheck("a failure is counted by the time the watch is set", sn_errors.total >= 1 && sn_errors.kinds[$ "call"] >= 1);
debug.watch_paths = ["global.__mmapi_errors.total", "global.__mmapi_errors.kinds.call", "global.__mmapi_errors.path_calls"];
debug.engine_frame += 1;
__mmapi_debug_emit_state(debug, true);
dcheck("a watch on the error total reads the count", sn_has("\"global.__mmapi_errors.total\":" + string(sn_errors.total)));
dcheck("  one on a kind reads that kind", sn_has("\"global.__mmapi_errors.kinds.call\":" + string(sn_errors.kinds[$ "call"])));
dcheck("  and one on the calls by path reads zero", sn_has("\"global.__mmapi_errors.path_calls\":0"));

// ── a watch too large for the snapshot ─────────────────────────────────────
// Every watch is encoded for each snapshot, so one whose encoding reaches the
// limit is written as a word in its place, whoever put it in the list.
function sn_text(length) {
    var text = "";
    for (var i = 0; i < length; i++) { text += "a"; }
    return text;
}
deq("a small value is encoded as the full encoder writes it", __mmapi_debug_watch_json(global.__sn), __mmapi_debug_safe_json(global.__sn));
deq("a text one character short of the limit is encoded", string_length(__mmapi_debug_watch_json(sn_text(MMAPI_DEBUG_WATCH_MAX - 3))), MMAPI_DEBUG_WATCH_MAX - 1);
dcheck("  and one that reaches the limit is not", __mmapi_debug_watch_json(sn_text(MMAPI_DEBUG_WATCH_MAX - 2)) == undefined);
dcheck("  and neither is one far past it", __mmapi_debug_watch_json(sn_text(MMAPI_DEBUG_WATCH_MAX * 3)) == undefined);

global.__sn_big = [];
for (var big = 0; big < 400; big++) { array_push(global.__sn_big, { index: big, name: "entry_" + string(big) }); }
global.__sn.value = 2;
debug.watch_paths = ["global.__sn_big", "global.__sn_big.3", "global.__sn.value", "global.__sn_nope"];
debug.engine_frame += 1;
__mmapi_debug_emit_state(debug, true);
dcheck("a watch that reaches the limit is written as a word", sn_has("\"global.__sn_big\":\"<too-large>\""));
dcheck("  and none of its value is written", sn_has("entry_399") == false);
dcheck("  while a value inside it is written in full", sn_has("\"global.__sn_big.3\":{") && sn_has("entry_3"));
dcheck("  and so is every other watch", sn_has("\"global.__sn.value\":2"));
dcheck("  and one that does not resolve keeps its own word", sn_has("\"global.__sn_nope\":\"<unresolved>\""));
debug.watch_paths = [];

// ── a call's record and a break's, held to the same limit ──────────────────
// Both records are written to every snapshot for as long as they stand. The
// game keeps the value, and the snapshot writes a word for it.
function sn_big() { return global.__sn_big; }
function sn_count(list) { return array_length(list); }
mmapi_debug_register_fn("sn_big", sn_big);
mmapi_debug_register_fn("sn_count", sn_count);
__mmapi_debug_apply_call({ fn: "sn_add", args: [1, 2] });
deq("a small call's record is written as the full encoder writes it", __mmapi_debug_record_json(debug.last_call, ["args", "result"]), __mmapi_debug_safe_json(debug.last_call));
deq("a record that is not there is written as null", __mmapi_debug_record_json(undefined, ["got"]), "null");

__mmapi_debug_apply_call({ fn: "sn_big", args: [] });
deq("a call that answers with a large value keeps it in the game", array_length(debug.last_call.result), 400);
debug.engine_frame += 1;
__mmapi_debug_emit_state(debug, true);
dcheck("  and the snapshot writes a word in its place", sn_has("\"result\":\"<too-large>\""));
dcheck("  with the rest of the record", sn_has("\"target\":\"fn:sn_big\""));
dcheck("  and none of the value", sn_has("entry_399") == false);

__mmapi_debug_apply_call({ fn: "sn_count", args: [global.__sn_big] });
deq("a call handed a large argument runs", debug.last_call.result, 400);
debug.engine_frame += 1;
__mmapi_debug_emit_state(debug, true);
dcheck("  and the snapshot writes a word for its arguments", sn_has("\"args\":\"<too-large>\""));
dcheck("  beside its result", sn_has("\"result\":400"));
dcheck("  and none of them", sn_has("entry_399") == false);

debug.paused = false;
debug.step_request = false;
debug.entry_paused = false;
debug.breakpoints = [{ path: "global.__sn_big", op: "!=", value: "<unresolved>" }];
__mmapi_debug_check_breakpoints(debug);
deq("a breakpoint on a large value pauses", debug.paused, true);
deq("  and keeps what it caught in the game", array_length(debug.last_break.got), 400);
debug.engine_frame += 1;
__mmapi_debug_emit_state(debug, true);
dcheck("  and the snapshot writes a word in its place", sn_has("\"got\":\"<too-large>\""));
dcheck("  with the rest of the break", sn_has("\"kind\":\"level\"") && sn_has("\"path\":\"global.__sn_big\""));
dcheck("  and none of the value, in either copy of the break", sn_has("entry_399") == false);
debug.breakpoints = [];
debug.paused = false;
debug.last_break = undefined;
debug.active_break = undefined;

// -- what the agent read from an excluded mod ---------------------------------
// The agent keeps its answers to a client in its state, which the window may
// browse. An answer that carries what an excluded mod owns is kept apart from
// it. The snapshot is written from both places, so the file carries every
// answer whole. The mod declared at the top excluded itself, and owns the
// first of these two globals by its name.
global.__sn_mod = { hp: 31337, tag: "kept" };
global.__sn_open = { hp: 31337 };
var answers = __mmapi_debug_answers();

// A condition breakpoint, on another global first.
debug.paused = false;
debug.step_request = false;
debug.entry_paused = false;
debug.breakpoints = [{ path: "global.__sn_open.hp", op: ">", value: 5 }];
__mmapi_debug_check_breakpoints(debug);
deq("a breakpoint on a global keeps what it read in its record", debug.last_break.got, 31337);

debug.paused = false;
debug.active_break = undefined;
debug.entry_paused = false;
debug.breakpoints = [{ path: "global.__sn_mod.hp", op: ">", value: 5 }];
__mmapi_debug_check_breakpoints(debug);
deq("a breakpoint on an excluded mod's global still pauses", debug.paused, true);
deq("  and its record names the condition", debug.last_break.path, "global.__sn_mod.hp");
dcheck("  without what it read", struct_exists(debug.last_break, "got") == false);
dcheck("  which is nowhere in the agent's state", string_pos("31337", __mmapi_debug_safe_json(debug)) == 0);
deq("the snapshot writes the record as any other condition's is",
    __mmapi_debug_break_json(debug.last_break),
    __mmapi_debug_record_json({ kind: "level", path: "global.__sn_mod.hp", op: ">", value: 5, got: 31337, game_frame: debug.game_frame }, ["got"]));
deq("  and the copy the agent is paused at alike", __mmapi_debug_break_json(debug.active_break), __mmapi_debug_break_json(debug.last_break));
debug.engine_frame += 1;
__mmapi_debug_emit_state(debug, true);
dcheck("the snapshot file carries what the breakpoint read", sn_has("\"got\":31337"));
dcheck("  under the path it was read from", sn_has("\"path\":\"global.__sn_mod.hp\""));

// Whether each condition held on the last frame is the agent's own bookkeeping.
dcheck("the breakpoints' bookkeeping is not in the agent's state", debug[$ "bp_state"] == undefined);
debug.breakpoints = [];
debug.paused = false;
debug.active_break = undefined;

// Whether each break made from mod code last held is the agent's own
// bookkeeping too. A label shows when its break fires, and the list of labels
// waiting to fire shows nowhere.
var sn_enabled = debug.enabled;
var sn_checked = debug.enabled_checked;
debug.enabled_checked = true;
debug.enabled = true;
mmapi_debug_break("sn_label", false);
dcheck("a break's label is not kept in the agent's state", debug[$ "label_state"] == undefined);
mmapi_debug_break("sn_label", true);
deq("the break fires on its edge", debug.active_break.label, "sn_label");
deq("  and its record is in the agent's state, where the window shows it", debug.last_break.kind, "mmapi_debug_break");
debug.paused = false;
debug.active_break = undefined;
mmapi_debug_break("sn_label", true);
dcheck("  and does not fire again while its condition holds", debug.paused == false);
debug.engine_frame += 1;
__mmapi_debug_emit_state(debug, true);
dcheck("the snapshot file names the label in the break it made", sn_has("\"label\":\"sn_label\""));
debug.enabled = sn_enabled;
debug.enabled_checked = sn_checked;

// A list of keys.
__mmapi_debug_apply_keys({ path: "global.__sn_mod" }, 40);
dcheck("a list of an excluded mod's keys is not in the agent's state", debug.last_keys == undefined);
deq("  and is kept with the agent's answers", __mmapi_debug_last_keys(debug).rev, 40);
deq("  with the keys", array_length(__mmapi_debug_last_keys(debug).keys), 2);
debug.engine_frame += 1;
__mmapi_debug_emit_state(debug, true);
dcheck("the snapshot file carries the list", sn_has("\"last_keys\":{") && sn_has("\"rev\":40"));
__mmapi_debug_apply_keys({ path: "global.__mmapi_debug_stats" }, 140);
deq("a list of the hook statistics' keys is in the agent's state, since a path reads them", debug.last_keys.rev, 140);
__mmapi_debug_apply_keys({ path: "global.__mmapi_hooks" }, 141);
dcheck("a list of the keys of MMAPI's other globals is not", debug.last_keys == undefined);
deq("  and is kept with the agent's answers", __mmapi_debug_last_keys(debug).rev, 141);
__mmapi_debug_apply_keys({ path: "global.__sn_open" }, 41);
deq("a list of another global's keys is in the agent's state", debug.last_keys.rev, 41);
dcheck("  and takes the place of the other", answers.last_keys == undefined);

// A call. The functions registered at the top belong to the excluded mod.
__mmapi_debug_apply_call({ fn: "sn_two", args: [] }, 42);
dcheck("a call to an excluded mod's function leaves no record in the agent's state", debug.last_call == undefined);
deq("  and its record is kept with the agent's answers", __mmapi_debug_last_call(debug).result, 2);
deq("  under its batch's revision", __mmapi_debug_last_call(debug).rev, 42);
debug.engine_frame += 1;
__mmapi_debug_emit_state(debug, true);
dcheck("the snapshot file carries the call", sn_has("\"target\":\"fn:sn_two\"") && sn_has("\"rev\":42"));

global.__sn_mod.answer = function() { return 9; };
__mmapi_debug_apply_call({ path: "global.__sn_mod.answer", args: [] }, 43);
dcheck("a call by path into the mod's global is kept the same way", debug.last_call == undefined);
deq("  with its result", __mmapi_debug_last_call(debug).result, 9);

var sn_ref = {};
sn_ref[$ "$ref"] = "global.__sn_mod.hp";
__mmapi_debug_apply_call({ fn: "sn_add", args: [sn_ref, 1] }, 44);
dcheck("and so is a call handed a value read from there", debug.last_call == undefined);
deq("  which ran with the value", __mmapi_debug_last_call(debug).result, 31338);
dcheck("  and none of it is in the agent's state", string_pos("3133", __mmapi_debug_safe_json(debug)) == 0);
