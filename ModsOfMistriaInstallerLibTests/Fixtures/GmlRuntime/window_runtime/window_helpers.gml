// The window's logic that needs no engine node. The argument line splits and
// reads its values, a function's declared arguments pick its form, text is
// measured, cut, and wrapped on the per-character estimate, Browse finds its
// parent path, its rows in view, its starting list, and the keys its filter
// keeps, the Watches and Breaks actions edit the agent's own lists with the
// window closed, and the Stack tab reads the stack of the break the agent sits
// at and runs the game on to a hook. A list built while its tab is hidden has
// its scroll bar taken out of the drawing.

// ── the argument line ──────────────────────────────────────────────────────
var pieces = __mmapi_window_split_args("1 \"two words\" @a.b \"\"  last");
deq("a line splits on spaces", array_length(pieces), 5);
deq("  a quoted phrase stays whole", pieces[1].text, "two words");
deq("  and is marked quoted", pieces[1].quoted, true);
deq("  a bare piece is not", pieces[0].quoted, false);
deq("  empty quotes are an empty text", pieces[3].text, "");
deq("  and a run of spaces adds nothing", pieces[4].text, "last");
deq("an empty line has no pieces", array_length(__mmapi_window_split_args("")), 0);

var values = __mmapi_window_line_values("1 true \"5\" word null");
deq("every piece is a value", array_length(values), 5);
deq("  a bare number is a number", values[0], 1);
deq("  true is a boolean", values[1], true);
deq("  a quoted number stays text", values[2], "5");
deq("  a bare word is text", values[3], "word");
dcheck("  null is undefined", values[4] == undefined);
var reference = __mmapi_window_line_values("@global.x")[0];
deq("an @path is a live reference for the agent to resolve", reference[$ "$ref"], "global.x");

// ── a typed value ──────────────────────────────────────────────────────────
var typed = __mmapi_window_read_value("acorn");
dcheck("a bare word is text", is_string(typed) && typed == "acorn");
typed = __mmapi_window_read_value("\"acorn\"");
dcheck("a value in double quotes is that text without them", is_string(typed) && typed == "acorn");
typed = __mmapi_window_read_value("\"5\"");
dcheck("  which keeps a number as text", is_string(typed) && typed == "5");
typed = __mmapi_window_read_value("\"true\"");
dcheck("  and a word such as true", is_string(typed) && typed == "true");
typed = __mmapi_window_read_value("\"@global.x\"");
dcheck("  and an @path", is_string(typed) && typed == "@global.x");
typed = __mmapi_window_read_value("\"\"");
dcheck("empty quotes are an empty text", is_string(typed) && typed == "");
deq("only one pair of quotes is removed", __mmapi_window_read_value("\"\"hi\"\""), "\"hi\"");
deq("a lone quote is itself", __mmapi_window_read_value("\""), "\"");
deq("a quote at one end alone is left in place", __mmapi_window_read_value("\"abc"), "\"abc");
deq("a backslash inside quotes stays as typed", __mmapi_window_read_value("\"C:\\temp\\notes\""), "C:\\temp\\notes");
typed = __mmapi_window_read_value("5");
dcheck("an unquoted number is a number", is_real(typed) && typed == 5);

deq("a field shows text between quotes", __mmapi_window_field_form("5"), "\"5\"");
typed = __mmapi_window_read_value(__mmapi_window_field_form("5"));
dcheck("  and reads it back as the same text", is_string(typed) && typed == "5");
deq("  whatever the text holds", __mmapi_window_read_value(__mmapi_window_field_form("say \"hi\" \\n")), "say \"hi\" \\n");
typed = __mmapi_window_read_value(__mmapi_window_field_form(5));
dcheck("a field shows a number bare and reads it back as a number", is_real(typed) && typed == 5);
typed = __mmapi_window_read_value(__mmapi_window_field_form(true));
dcheck("  and the same for a boolean", typeof(typed) == "bool" && typed == true);

// ── which form a function gets ─────────────────────────────────────────────
deq("no declared arguments get the line", __mmapi_window_call_mode(0), "line");
deq("one declared argument gets fields", __mmapi_window_call_mode(1), "fields");
deq("  and so do four", __mmapi_window_call_mode(4), "fields");
deq("more than four get the line", __mmapi_window_call_mode(5), "line");
var optional = { name: "d" };
optional[$ "default"] = 0;
var declared = [{ name: "a" }, { name: "b" }, optional, { name: "e" }, optional];
deq("a line needs every argument up to the last required one", __mmapi_window_args_needed(declared), 4);
deq("  and none when every argument has a default", __mmapi_window_args_needed([optional, optional]), 0);
deq("an argument's label is its name and type", __mmapi_window_arg_text({ name: "count", type: "number" }), "count:number");

// ── what an argument's field passes ────────────────────────────────────────
// An empty field passes the declared default, and an argument marked optional
// may be left empty too. A typed value is read by the declared type, as the
// console reads it, while quotes, an @path, and null keep their meaning.
var wh_town = { name: "location", type: "string" };
wh_town[$ "default"] = "town";
var wh_count = { name: "count", type: "number" };
wh_count[$ "default"] = 3;
var wh_maybe = { name: "x", type: "number", optional: true };
var wh_flag = { name: "loud", type: "bool" };
var wh_free = { name: "anything" };
deq("an argument with a default may be left empty", __mmapi_window_arg_required(wh_town), false);
deq("  and so may one marked optional", __mmapi_window_arg_required(wh_maybe), false);
deq("  and one with neither may not", __mmapi_window_arg_required(wh_flag), true);
deq("an empty field passes the default", __mmapi_window_field_value(wh_town, ""), "town");
deq("  as the value it was declared with", __mmapi_window_field_value(wh_count, ""), 3);
dcheck("  and undefined for an optional argument with none", __mmapi_window_field_value(wh_maybe, "") == undefined);
dcheck("  or for an argument that is no descriptor", __mmapi_window_field_value("bare", "") == undefined);
var wh_typed = __mmapi_window_field_value(wh_town, "5");
dcheck("a number typed for a string argument is text", is_string(wh_typed) && wh_typed == "5");
wh_typed = __mmapi_window_field_value(wh_town, "\"5\"");
dcheck("  and the same text when it is quoted", is_string(wh_typed) && wh_typed == "5");
wh_typed = __mmapi_window_field_value(wh_town, "true");
dcheck("  and so is a word such as true", is_string(wh_typed) && wh_typed == "true");
wh_typed = __mmapi_window_field_value(wh_count, "12");
dcheck("a number typed for a number argument is a number", is_real(wh_typed) && wh_typed == 12);
deq("  and a word there stays text", __mmapi_window_field_value(wh_count, "many"), "many");
wh_typed = __mmapi_window_field_value(wh_count, "\"12\"");
dcheck("  and quotes still make it text", is_string(wh_typed) && wh_typed == "12");
deq("1 typed for a bool argument is true", __mmapi_window_field_value(wh_flag, "1"), true);
deq("  and 0 is false", __mmapi_window_field_value(wh_flag, "0"), false);
dcheck("null is undefined whatever the type", __mmapi_window_field_value(wh_town, "null") == undefined);
deq("an @path is a live reference whatever the type", __mmapi_window_field_value(wh_town, "@global.x")[$ "$ref"], "global.x");
wh_typed = __mmapi_window_field_value(wh_free, "5");
dcheck("an argument with no type is read as a literal", is_real(wh_typed) && wh_typed == 5);

deq("a field's placeholder shows the default", __mmapi_window_arg_ghost(wh_town), "default town");
deq("  a number's too", __mmapi_window_arg_ghost(wh_count), "default 3");
deq("  or says the argument is optional", __mmapi_window_arg_ghost(wh_maybe), "optional");
deq("  and is empty for a required one", __mmapi_window_arg_ghost(wh_flag), "");

// The line form, which a function that declares more than four gets.
var wh_line_args = [{ name: "a", type: "string" }, { name: "b", type: "number" }, wh_town, wh_maybe, wh_count];
deq("a line needs no value for an optional argument either", __mmapi_window_args_needed(wh_line_args), 2);
var wh_line = __mmapi_window_line_values("7 8", wh_line_args);
deq("a line passes one value for each declared argument", array_length(wh_line), 5);
dcheck("  read by the type declared at its place", is_string(wh_line[0]) && wh_line[0] == "7" && is_real(wh_line[1]) && wh_line[1] == 8);
deq("  with the default of each it did not reach", wh_line[2], "town");
dcheck("  and undefined where there is none", wh_line[3] == undefined);
deq("  to the last one", wh_line[4], 3);
wh_line = __mmapi_window_line_values("7 8 farm 1 2 extra 9", wh_line_args);
deq("values past the declared ones are passed too", array_length(wh_line), 7);
deq("  with a typed one in place of its default", wh_line[2], "farm");
deq("  and the rest read as literals, text as text", wh_line[5], "extra");
deq("  and a number as a number", wh_line[6], 9);

// ── measured text ──────────────────────────────────────────────────────────
// The engine's measure is absent here, so the per-character estimate answers.
deq("text that fits is left alone", __mmapi_window_elide_right("short", 100), "short");
deq("a long text is cut with two dots", __mmapi_window_elide_right("abcdefghijklmnopqrstuvwxyz", 60), "abcdefgh..");
deq("  and the left form keeps the end", __mmapi_window_elide_left("abcdefghijklmnopqrstuvwxyz", 60), "..stuvwxyz");

var lines = __mmapi_window_wrap("one two three four", 60, 0);
deq("a sentence wraps at its words", array_length(lines), 2);
deq("  with the rest on the next line", lines[1], "three four");
lines = __mmapi_window_wrap("count_all_item_slots", 60, 0);
deq("a long name wraps at its joints", lines[0], "count_all_");
deq("  and carries on", lines[1], "item_slots");
lines = __mmapi_window_wrap("one two three four five six", 60, 2);
deq("a line limit keeps that many lines", array_length(lines), 2);
deq("  and ends the last with two dots", string_copy(lines[1], string_length(lines[1]) - 1, 2), "..");
deq("lines join with a line break", __mmapi_window_join_lines(["a", "b"]), "a\nb");

// A folder path wraps after a slash alone, so each of its names stays whole.
lines = __mmapi_window_wrap_at("assets/gml/objects/", 204, 3, "/");
deq("a short folder path stays on one line", array_length(lines), 1);
lines = __mmapi_window_wrap_at("assets/gml/scripts/GameplaySystems/Camera/", 204, 3, "/");
deq("a long one wraps", array_length(lines), 2);
deq("  after a slash", lines[0], "assets/gml/scripts/");
deq("  with the rest on the next line", lines[1], "GameplaySystems/Camera/");
lines = __mmapi_window_wrap_at("assets/gml/scripts/someauthor_warp_kit/core/", 204, 3, "/");
deq("a name with underscores is not broken at them", lines[1], "someauthor_warp_kit/core/");
deq("a folder path that is empty has no line", array_length(__mmapi_window_wrap_at("", 204, 3, "/")), 0);

deq("an array is summed up by its length", __mmapi_window_summary([1, 2, 3]), "array of 3");
deq("  and a struct by its keys", __mmapi_window_summary({ a: 1, b: 2 }), "struct with 2 keys");
deq("an unresolved path says so", __mmapi_window_value_text(mmapi_debug_resolve("global.__wh_nope")), "<unresolved>");
deq("each tab has its prompt", __mmapi_window_prompt("browse"), "Select a Key");
deq("  the Stack tab too", __mmapi_window_prompt("stack"), "Select a Row");

// ── Browse ─────────────────────────────────────────────────────────────────
deq("up from a nested path is its parent", __mmapi_window_parent_path("global.__mod.list.3"), "global.__mod.list");
deq("up from a top-level entry is the globals list", __mmapi_window_parent_path("global.__mod"), "");
deq("a path with no dot has no parent", __mmapi_window_parent_path("thing"), "");

var range = __mmapi_window_view_range(0, 268, 300);
deq("at the top the run of rows in view starts at the first row", range.first, 0);
deq("  and covers the view with a margin", range.last, 20);
range = __mmapi_window_view_range(1500, 268, 300);
deq("scrolled, the run starts one row above the view", range.first, 99);
deq("  and ends past it", range.last, 119);
range = __mmapi_window_view_range(4400, 268, 300);
deq("the run stops at the last row", range.last, 299);
range = __mmapi_window_view_range(0, 268, 5);
deq("a short list ends at its own last row", range.last, 4);
range = __mmapi_window_view_range(0, 268, 0);
dcheck("an empty list has no run", range.last < range.first);

// ── the globals list ───────────────────────────────────────────────────────
function wh_at(list, value) {
    for (var i = 0; i < array_length(list); i++) {
        if (list[i] == value) { return i; }
    }
    return -1;
}
var debug = __mmapi_debug_state();
__mmapi_debug_hidden();
__mmapi_window_state();
global.__wh_zeta = { a: 1 };
global.__wh_alpha = [1, 2];
global.__wh_plain = 5;
global.__wh_empty = undefined;
var roots = __mmapi_window_browse_roots();
dcheck("the globals list holds a global struct", wh_at(roots, "global.__wh_zeta") >= 0);
dcheck("  a global array", wh_at(roots, "global.__wh_alpha") >= 0);
dcheck("  and a plain value", wh_at(roots, "global.__wh_plain") >= 0);
dcheck("  in name order", wh_at(roots, "global.__wh_alpha") < wh_at(roots, "global.__wh_plain") && wh_at(roots, "global.__wh_plain") < wh_at(roots, "global.__wh_zeta"));
dcheck("  with the game's own, which the console stand-in supplies", wh_at(roots, "global.__game_stats") >= 0);
dcheck("a global that holds undefined is left out", wh_at(roots, "global.__wh_empty") < 0);
dcheck("the agent's state is listed", wh_at(roots, "global.__mmapi_debug") >= 0);
dcheck("  and the framework's other globals are there to leave out", global[$ "__mmapi_debug_hidden"] != undefined && global[$ "__mmapi_window"] != undefined);
var framework_listed = 0;
for (var fw = 0; fw < array_length(roots); fw++) {
    if (string_copy(roots[fw], 1, 15) == "global.__mmapi_" && roots[fw] != "global.__mmapi_debug") { framework_listed += 1; }
}
deq("  and none of them is listed", framework_listed, 0);

// ── the filter ─────────────────────────────────────────────────────────────
deq("an empty filter passes every key", __mmapi_window_filter_match("__festivals", ""), true);
deq("the filter matches anywhere in a key", __mmapi_window_filter_match("__festivals", "fest"), true);
deq("  whatever the case", __mmapi_window_filter_match("__Festivals", "FEST"), true);
deq("  and passes over a key without it", __mmapi_window_filter_match("__ari", "fest"), false);
deq("an array's index is matched as text", __mmapi_window_filter_match("12", "1"), true);

// ── Watches, with the window closed ────────────────────────────────────────
debug.watch_paths = [];
deq("a watch is added to the agent's list", __mmapi_window_add_watch("global.__wh_zeta.a"), true);
deq("  once", __mmapi_window_add_watch("global.__wh_zeta.a"), false);
deq("  and the footer says why", __mmapi_window_state().last_action, "Already watching: global.__wh_zeta.a");
deq("an empty path is refused", __mmapi_window_add_watch(""), false);
deq("the list holds the one watch", array_length(debug.watch_paths), 1);
__mmapi_window_state().watch_selected = "global.__wh_zeta.a";
__mmapi_window_watch_remove_tapped();
deq("Remove takes the selected watch off the list", array_length(debug.watch_paths), 0);

deq("Set writes a typed value through the agent", __mmapi_window_apply_set("global.__wh_zeta.a", "7"), true);
deq("  as a number", global.__wh_zeta.a, 7);
deq("an @path is resolved once, when Set runs", __mmapi_window_apply_set("global.__wh_zeta.a", "@global.__wh_alpha.1"), true);
deq("  to the live value", global.__wh_zeta.a, 2);
deq("an @path that does not resolve is refused", __mmapi_window_apply_set("global.__wh_zeta.a", "@global.__wh_nope"), false);
deq("  and leaves the value alone", global.__wh_zeta.a, 2);
__mmapi_window_apply_set("global.__wh_zeta.a", "\"7\"");
dcheck("Set writes a quoted number as text", is_string(global.__wh_zeta.a) && global.__wh_zeta.a == "7");
deq("  and the footer says what the path now holds", __mmapi_window_state().last_action, "Set: global.__wh_zeta.a = \"7\"");

// The agent says whether it wrote. The footer says Set only for a write that
// was made, and names each refusal in words of its own.
deq("a path of one part is refused, since it names no container", __mmapi_window_apply_set("__wh_lone", "5"), false);
deq("  in words that say what a path needs", __mmapi_window_state().last_action, "Cannot set: path needs a parent, as in global.name");
dcheck("  and no global is made", global[$ "__wh_lone"] == undefined);
deq("the same path under the word global is written", __mmapi_window_apply_set("global.__wh_lone", "5"), true);
deq("  and the footer says so", __mmapi_window_state().last_action, "Set: global.__wh_lone = 5");
deq("a path under a parent that is not found is refused", __mmapi_window_apply_set("global.__wh_nope.a", "5"), false);
deq("  as a path that did not resolve, which names the parent", __mmapi_window_state().last_action, "Did not resolve: global.__wh_nope");
deq("an array index that is not there is refused", __mmapi_window_apply_set("global.__wh_alpha.99", "5"), false);
deq("  in words of its own", __mmapi_window_state().last_action, "Cannot set: no such index");
deq("  and the array is as long as it was", array_length(global.__wh_alpha), 2);
deq("a path that ends in a dot is refused", __mmapi_window_apply_set("global.__wh_zeta.", "5"), false);
deq("  in words of its own", __mmapi_window_state().last_action, "Cannot set: path ends without a key");
global.__wh_zeta.n = 3;
deq("a key written on a number is refused", __mmapi_window_apply_set("global.__wh_zeta.n.deep", "5"), false);
deq("  as a set that failed", string_pos("Set failed", __mmapi_window_state().last_action), 1);
deq("  and the number is as it was", global.__wh_zeta.n, 3);

deq("the window has words for a path that names an instance", __mmapi_window_set_refusal({ wrote: false, why: "instance", detail: "" }),
    "Cannot set: the path names an instance, and Set writes a variable");

// The window refuses a watch on a value too large for the agent's snapshot.
global.__wh_big = [];
for (var big = 0; big < 400; big++) { array_push(global.__wh_big, { index: big, name: "entry_" + string(big) }); }
deq("a small struct is not too large to watch", __mmapi_window_watch_too_large("global.__wh_zeta"), false);
deq("a large array is", __mmapi_window_watch_too_large("global.__wh_big"), true);
deq("  and one entry inside it is not", __mmapi_window_watch_too_large("global.__wh_big.3"), false);
deq("a path that does not resolve is left to be watched", __mmapi_window_watch_too_large("global.__wh_nope"), false);
debug.watch_paths = [];
deq("the window refuses to watch the large one", __mmapi_window_add_watch("global.__wh_big"), false);
deq("  and adds nothing", array_length(debug.watch_paths), 0);
deq("  and the footer says what to do", __mmapi_window_state().last_action, "Too large to watch, pick a value inside it: global.__wh_big");
deq("it still watches a value inside it", __mmapi_window_add_watch("global.__wh_big.3"), true);
debug.watch_paths = [];

// ── the Watches list and a list a client replaced ──────────────────────────
// The rows are built again when the watch list is no longer the one they were
// built from.
var wh_lists = __mmapi_window_state();
debug.watch_paths = ["global.__wh_one", "global.__wh_two"];
__mmapi_window_rebuild_watches();
var wh_watch_sig = wh_lists.watches_sig;
dcheck("building the Watches rows keeps what they were built from", wh_watch_sig == __mmapi_window_watches_signature());
debug.watch_paths = ["global.__wh_one", "global.__wh_three"];
dcheck("a list a client replaced at the same length is another list", __mmapi_window_watches_signature() != wh_watch_sig);
__mmapi_window_watches_changed();
dcheck("  and the rows are built from it", wh_lists.watches_sig == __mmapi_window_watches_signature() && wh_lists.watches_sig != wh_watch_sig);
// A selection is let go when a client's list no longer holds its watch.
debug.watch_paths = ["global.__wh_one", "global.__wh_two"];
__mmapi_window_rebuild_watches();
wh_lists.watch_selected = "global.__wh_two";
var wh_tab_was = wh_lists.tab;
wh_lists.tab = "watches";
__mmapi_window_rest();
deq("the footer names the selected watch", wh_lists.last_action, "Selected: global.__wh_two");
debug.watch_paths = ["global.__wh_one"];
__mmapi_window_watches_changed();
deq("a selection whose watch a client took out is let go", wh_lists.watch_selected, "");
deq("  and the footer names it no longer", wh_lists.last_action, "Select a Watch");
wh_lists.tab = wh_tab_was;
wh_lists.watch_selected = "global.__wh_one";
debug.watch_paths = ["global.__wh_one", "global.__wh_three"];
__mmapi_window_watches_changed();
deq("  and one whose watch is still there is kept", wh_lists.watch_selected, "global.__wh_one");
wh_lists.watch_selected = "";
debug.watch_paths = [];

// ── the Call list and a function registered while the window is open ───────
function wh_late() { return "late"; }
__mmapi_window_rebuild_calls();
var wh_calls_built = wh_lists.calls_rev;
deq("building the Call rows keeps the registry's count", wh_calls_built, debug.fns_rev);
mmapi_debug_register_fn("wh_late", wh_late);
dcheck("a registration moves the registry's count", debug.fns_rev > wh_calls_built);
__mmapi_window_calls_changed();
deq("  and the rows are built from it", wh_lists.calls_rev, debug.fns_rev);
// A mod with no latch registers again on every frame. Nothing new to show
// leaves the record and the count, so the Call form and what is typed into it
// stay as they are.
var wh_late_record = debug.fns[$ "wh_late"];
var wh_late_rev = debug.fns_rev;
function wh_late_again() { return "late again"; }
mmapi_debug_register_fn("wh_late", wh_late_again);
deq("a function registered again with nothing new to show leaves the registry's count", debug.fns_rev, wh_late_rev);
dcheck("  and its record", debug.fns[$ "wh_late"] == wh_late_record);
deq("  which holds the new function", method_call(debug.fns[$ "wh_late"].fn, []), "late again");
mmapi_debug_register_fn("wh_late", wh_late_again, { description: "Late" });
dcheck("registered again with another description, it is a new record", debug.fns[$ "wh_late"] != wh_late_record);
deq("  and the count moves", debug.fns_rev, wh_late_rev + 1);
__mmapi_window_calls_changed();
wh_lists.call = "wh_gone";
debug.fns_rev += 1;
__mmapi_window_calls_changed();
deq("a selected function that is registered no longer is selected no more", wh_lists.call, "");

// ── Breaks, with the window closed ─────────────────────────────────────────
debug.breakpoints = [
    { path: "global.x", op: "==", value: 1, mode: "level", enabled: true },
    { path: "global.y", op: ">", value: 2, mode: "edge", enabled: true },
];
debug.active_break = { kind: "edge", path: "global.y", op: ">", value: 2 };
deq("the breakpoint the agent stopped at reads as active", __mmapi_window_break_active(1), true);
deq("  and no other does", __mmapi_window_break_active(0), false);
// A level breakpoint and an edge one on the same condition are two rows, and
// the one that fired is the one that reads active.
array_push(debug.breakpoints, { path: "global.y", op: ">", value: 2, mode: "level", enabled: true });
deq("an edge break leaves a level breakpoint on the same condition reading as it was", __mmapi_window_break_active(2), false);
debug.active_break = { kind: "level", path: "global.y", op: ">", value: 2 };
dcheck("  and a level break lights the level row alone", __mmapi_window_break_active(2) == true && __mmapi_window_break_active(1) == false);
array_delete(debug.breakpoints, 2, 1);
// The record as the agent itself makes it matches its own breakpoint.
global.__wh_fire = 9;
debug.breakpoints[0] = { path: "global.__wh_fire", op: "==", value: 9, mode: "level", enabled: true };
debug.paused = false;
debug.active_break = undefined;
debug.entry_paused = false;
__mmapi_debug_check_breakpoints(debug);
deq("a condition the agent itself fired reads as active on its row", __mmapi_window_break_active(0), true);
debug.breakpoints[0] = { path: "global.x", op: "==", value: 1, mode: "level", enabled: true };
debug.paused = false;
debug.active_break = undefined;

var wstate = __mmapi_window_state();
wstate.break_index = 0;
__mmapi_window_break_toggle_tapped();
deq("the toggle turns the loaded breakpoint off", __mmapi_window_break_enabled(0), false);
__mmapi_window_break_toggle_tapped();
deq("  and on again", __mmapi_window_break_enabled(0), true);
__mmapi_window_break_remove_tapped();
deq("Remove deletes the loaded breakpoint", array_length(debug.breakpoints), 1);
deq("  and unloads the form", wstate.break_index, -1);
deq("  leaving the other in place", debug.breakpoints[0].path, "global.y");

// The Breaks tab's hook breakpoints, which are a list of their own.
debug.hook_breakpoints = [{ hook: "game.one", enabled: true }, { hook: "game.two", enabled: false }];
deq("a hook breakpoint is found by its place in its own list", __mmapi_window_hook_break_valid(1), true);
deq("  and not past the end", __mmapi_window_hook_break_valid(2), false);
deq("one that is on reads so", __mmapi_window_hook_break_enabled(0), true);
deq("  and one that is off", __mmapi_window_hook_break_enabled(1), false);
debug.active_break = { kind: "hook", hook: "game.one" };
deq("the hook the agent stopped at reads as active", __mmapi_window_hook_break_active(0), true);
deq("  and no other does", __mmapi_window_hook_break_active(1), false);
deq("  nor a condition", __mmapi_window_break_active(0), false);
debug.active_break = { kind: "hook", hook: "game.two" };
deq("an entry that is switched off never reads as active, even on its own hook", __mmapi_window_hook_break_active(1), false);
debug.active_break = undefined;
wstate.hook_index = 1;
deq("the footer names the loaded hook by its number in the list, after the one condition", __mmapi_window_rest_text("breaks"), "Editing: break 2");
__mmapi_window_hook_toggle_tapped();
deq("the toggle turns the loaded hook on", __mmapi_window_hook_break_enabled(1), true);
deq("  and says so", wstate.last_action, "Enabled: hook game.two");
__mmapi_window_hook_remove_tapped();
deq("Remove deletes the loaded hook", array_length(debug.hook_breakpoints), 1);
deq("  and unloads the form", wstate.hook_index, -1);
deq("  and names it", wstate.last_action, "Removed: hook game.two");
__mmapi_window_hook_save("");
deq("Save with no name asks for one", wstate.last_action, "Enter a Hook");
__mmapi_window_hook_save("my_mod.thing");
deq("Save with nothing loaded adds a hook", array_length(debug.hook_breakpoints), 2);
deq("  switched on", debug.hook_breakpoints[1].enabled, true);
deq("  under any name, and says so", wstate.last_action, "Added: hook my_mod.thing");
__mmapi_window_hook_save("my_mod.thing");
deq("a hook is given one breakpoint", array_length(debug.hook_breakpoints), 2);
deq("  and the footer says it is there", wstate.last_action, "Already set: hook my_mod.thing");
wstate.hook_index = 0;
__mmapi_window_hook_save("game.renamed");
deq("Save with a hook loaded renames it", debug.hook_breakpoints[0].hook, "game.renamed");
deq("  and says so", wstate.last_action, "Saved: hook game.renamed");
deq("  and unloads the form", wstate.hook_index, -1);
deq("the conditions are untouched by all of it", array_length(debug.breakpoints), 1);

// A client's list may hold an entry that is no struct. The agent skips such an
// entry, and the window does not load it, switch it, or remove it.
var wh_kept_breaks = debug.breakpoints;
var wh_rows_before = __mmapi_window_break_count();
debug.breakpoints = [undefined, { path: "global.y", op: "==", value: 1 }, 5];
deq("an entry that is no struct is no breakpoint the window can load", __mmapi_window_break_valid(0), false);
deq("  whatever it holds", __mmapi_window_break_valid(2), false);
deq("  while the one beside it is", __mmapi_window_break_valid(1), true);
deq("  and it reads as off", __mmapi_window_break_enabled(0), false);
deq("  and never as active", __mmapi_window_break_active(0), false);
wstate.break_index = -1;
__mmapi_window_break_tapped(0);
deq("a tap on its row loads nothing", wstate.break_index, -1);
wstate.break_index = 0;
__mmapi_window_break_toggle_tapped();
dcheck("the toggle leaves it as it is", debug.breakpoints[0] == undefined);
__mmapi_window_break_remove_tapped();
deq("  and so does Remove", array_length(debug.breakpoints), 3);
deq("the list still counts a row for each entry", __mmapi_window_break_count(), wh_rows_before + 2);
wstate.break_index = -1;
debug.breakpoints = wh_kept_breaks;

// The Kind switch picks which kind the form is for.
deq("the form starts on the condition kind", wstate.break_kind, "condition");
wstate.break_index = 0;
__mmapi_window_kind_tapped("hook");
deq("the switch changes the kind", wstate.break_kind, "hook");
deq("  which reads as selected", __mmapi_window_kind_selected("hook"), true);
deq("  and puts the other kind's selection away", wstate.break_index, -1);
deq("  and says so", wstate.last_action, "Kind: Hook");
wstate.hook_index = 0;
__mmapi_window_kind_tapped("condition");
deq("switching back puts the hook's selection away", wstate.hook_index, -1);
deq("  and says so", wstate.last_action, "Kind: Condition");
debug.hook_breakpoints = [];

// The third kind is the break on an error, which is one switch on the agent.
var wh_rows = __mmapi_window_break_count();
__mmapi_window_kind_tapped("error");
deq("the switch has a third kind", wstate.break_kind, "error");
deq("  which says so", wstate.last_action, "Kind: Error");
deq("the break on an error starts off", __mmapi_window_error_break_is(false), true);
__mmapi_window_error_break_tapped(true);
deq("On turns the agent's switch on", debug.break_on_error, true);
deq("  which reads as on", __mmapi_window_error_break_is(true), true);
deq("  and says so", wstate.last_action, "Break on error: On");
deq("  and is one more row in the list", __mmapi_window_break_count(), wh_rows + 1);
deq("it is not active while the agent runs", __mmapi_window_error_break_active(), false);
debug.active_break = { kind: "error", error_kind: "hook", mod_name: "warp_kit", hook: "items.use_guard", message: "no such item", game_frame: 9 };
deq("  and is while the agent is paused at an error", __mmapi_window_error_break_active(), true);
deq("such a break reads as the mod and the hook", __mmapi_window_break_text(debug.active_break), "error in warp_kit on items.use_guard");
deq("  on one line of the Stack tab's form when it fits", array_length(__mmapi_window_stack_break_lines({ kind: "error", error_kind: "hook", mod_name: "kit", hook: "game.one" })), 1);
var wh_long = __mmapi_window_stack_break_lines({ kind: "error", error_kind: "hook", mod_name: "arena_mod_with_a_long_name", hook: "arena_mod.wave_finished" });
deq("  and on two when it does not", array_length(wh_long), 2);
dcheck("  each within the form", __mmapi_window_text_w(wh_long[0]) <= 204 && __mmapi_window_text_w(wh_long[1]) <= 204);
deq("  with nothing cut", wh_long[0] + wh_long[1], "error in arena_mod_with_a_long_name on arena_mod.wave_finished");
deq("no break reads as none there", __mmapi_window_stack_break_lines(undefined)[0], "none");
deq("  and gives the Stack tab its message", __mmapi_window_stack_message(debug.active_break)[0], "no such item");
deq("  where no other kind of break has one", array_length(__mmapi_window_stack_message({ kind: "hook", hook: "game.one" })), 0);
debug.active_break.message = "";
deq("an error with no text still has a line there", __mmapi_window_stack_message(debug.active_break)[0], "(no message)");
debug.active_break = undefined;
wstate.break_kind = "condition";
__mmapi_window_error_row_tapped();
deq("a tap on its row shows the switch", wstate.break_kind, "error");
deq("  and the footer names the row by its number, the last in the list", __mmapi_window_rest_text("breaks"), "Editing: break " + string(wh_rows));
__mmapi_window_error_break_tapped(false);
deq("Off turns it off", debug.break_on_error, false);
deq("  and says so", wstate.last_action, "Break on error: Off");
deq("  and takes its row away", __mmapi_window_break_count(), wh_rows);
__mmapi_window_kind_tapped("condition");

// ── Stack, with the window closed ────────────────────────────────────────────
// The rows are the stack of the break the agent sits at. With none, the list
// says so in two rows, each short enough for a row of the list.
deq("with no break there are no rows", __mmapi_window_stack_rows(), undefined);
var wh_note = __mmapi_window_stack_note();
deq("an empty list says so in two rows", array_length(wh_note), 2);
deq("  the first", wh_note[0], "No call stack.");
deq("  and the second, which says what has none", wh_note[1], "A condition breakpoint and a manual pause produce none.");
dcheck("  each within a row of the list", __mmapi_window_text_w(wh_note[0]) <= 340 && __mmapi_window_text_w(wh_note[1]) <= 340);
var wh_hidden = __mmapi_debug_hidden();
wh_hidden.stack_off = true;
deq("in a session that captures no stack the second row says why", __mmapi_window_stack_note()[1], "An excluded mod's folder could not be read this session.");
dcheck("  within a row of the list too", __mmapi_window_text_w(__mmapi_window_stack_note()[1]) <= 340);
wh_hidden.stack_off = false;
debug.active_break = { kind: "hook", hook: "game.one", game_frame: 9, stack: [] };
deq("a break that should carry a stack and has no rows says it could not be read", __mmapi_window_stack_note()[1], "This break's call stack could not be read.");
dcheck("  within a row of the list too", __mmapi_window_text_w(__mmapi_window_stack_note()[1]) <= 340);

debug.active_break = { kind: "edge", path: "global.x", op: "==", value: 1, game_frame: 9 };
deq("a break on a condition has no rows either", __mmapi_window_stack_rows(), undefined);
deq("  and shows the note for a break that has none", __mmapi_window_stack_note()[1], "A condition breakpoint and a manual pause produce none.");
deq("  and reads as its condition", __mmapi_window_break_text(debug.active_break), "global.x == 1");
deq("a break made from mod code reads as its label", __mmapi_window_break_text({ kind: "mmapi_debug_break", label: "level_start" }), "level_start");
deq("no break reads as nothing", __mmapi_window_break_text(undefined), "");

var wh_stack = [
    { path: "assets/gml/scripts/UI/Anchor/Anchor.gml", line: 150, owner: "game" },
    { hidden: true },
    { path: "assets/gml/scripts/mmapi/mmapi_window.gml", line: 2480, owner: "mmapi" },
    { path: "assets/gml/scripts/someauthor_warp_kit/core/Warp.gml", line: 212, owner: "warp_kit" },
    { path: "assets/gml/objects/Game.gml", line: 571, owner: "game" },
];
debug.active_break = { kind: "hook", hook: "ui.menu_opened", game_frame: 4877, stack: wh_stack };
deq("a break on a hook gives the rows of its stack", array_length(__mmapi_window_stack_rows()), 5);
deq("  and reads as the hook", __mmapi_window_break_text(debug.active_break), "hook ui.menu_opened");
deq("a row is found by its place", __mmapi_window_stack_row(0).line, 150);
dcheck("  a hidden row is not", __mmapi_window_stack_row(1) == undefined);
dcheck("  nor one past the end", __mmapi_window_stack_row(5) == undefined);
deq("a path's file is what follows its last slash", __mmapi_stack_file_name("assets/gml/objects/Game.gml"), "Game.gml");
deq("  and a path with no slash is the file", __mmapi_stack_file_name("Game.gml"), "Game.gml");

var wh_pal = __mmapi_window_pal();
deq("the framework's name sits on cyan", __mmapi_window_owner_color("mmapi"), wh_pal.badge_cyan);
deq("a mod's sits on green", __mmapi_window_owner_color("warp_kit"), wh_pal.badge_green);
dcheck("the game's is plain", __mmapi_window_owner_color("game") == undefined);
dcheck("  and so is an owner that could not be told", __mmapi_window_owner_color("unknown") == undefined);

// A tap writes the footer for the tab shown, which is the Stack tab here.
wstate.tab = "stack";
deq("with no row selected Stack rests on its prompt", __mmapi_window_rest_text("stack"), "Select a Row");
__mmapi_window_stack_tapped(1);
deq("a tap on a hidden row selects nothing", wstate.stack_index, -1);
__mmapi_window_stack_tapped(3);
deq("a tap selects the row", wstate.stack_index, 3);
deq("  which reads as selected", __mmapi_window_stack_selected(3), true);
deq("  and the footer names its file and line in full", wstate.last_action, "Selected: assets/gml/scripts/someauthor_warp_kit/core/Warp.gml:212");

// What tells one break's stack from the next, so the list is built again only
// when it has to be.
var wh_sig = __mmapi_window_stack_signature();
debug.active_break = { kind: "hook", hook: "ui.menu_opened", game_frame: 4877, stack: wh_stack };
deq("the same break recorded again reads as the same stack", __mmapi_window_stack_signature(), wh_sig);
debug.active_break.game_frame = 4878;
dcheck("the same break on a later frame does not", __mmapi_window_stack_signature() != wh_sig);
debug.active_break.game_frame = 4877;
debug.active_break.hook = "ui.menu_closed";
dcheck("nor does a break on another hook", __mmapi_window_stack_signature() != wh_sig);
debug.active_break.hook = "ui.menu_opened";

// Run to hook adds a hook breakpoint that fires once, and asks the agent to
// resume, which its next pass does. The window's buttons ask the agent's pass,
// so with the agent off they say so and ask for nothing.
debug.paused = true;
deq("Run to hook with the agent off does not start", __mmapi_window_run_to_hook("game.one"), false);
deq("  and says the agent is off", wstate.last_action, "The agent is off");
deq("  and adds no breakpoint", array_length(debug.hook_breakpoints), 0);
__mmapi_window_pause_tapped();
deq("the Pause button with the agent off asks for nothing", debug.resume_request, false);
debug.paused = false;
__mmapi_window_step_tapped();
dcheck("  nor does Step", debug.paused == false && debug.step_request == false);
mmapi_debug_set_enabled(true);
deq("Run to hook with no name does not start", __mmapi_window_run_to_hook(""), false);
deq("  and asks for one", wstate.last_action, "Enter a Hook");
debug.paused = true;
debug.hook_breakpoints = [{ hook: "game.one", enabled: false }];
deq("Run to hook with a name starts", __mmapi_window_run_to_hook("game.one"), true);
deq("  adding a breakpoint beside the one that is off", array_length(debug.hook_breakpoints), 2);
deq("  that fires once", debug.hook_breakpoints[1].once, true);
deq("  and asking the agent to resume", debug.resume_request, true);
deq("  which leaves it paused until its next pass", debug.paused, true);
__mmapi_debug_take_resume_request(debug);
deq("  and that pass resumes the game", debug.paused, false);
deq("  and the footer says where it runs to", wstate.last_action, "Running to: hook game.one");
__mmapi_window_run_to_hook("game.one");
deq("a hook with a breakpoint switched on is given no second one", array_length(debug.hook_breakpoints), 2);

// The entry that fires once stays listed while the game sits at its break. Its
// row reads active, and the row that is switched off does not.
__mmapi_debug_hook_hit(debug, "game.one");
deq("the entry that fired once stays listed at its break", array_length(debug.hook_breakpoints), 2);
deq("  and its row reads active", __mmapi_window_hook_break_active(1), true);
deq("  while the row that is switched off does not", __mmapi_window_hook_break_active(0), false);
deq("Run to hook again from that break starts", __mmapi_window_run_to_hook("game.one"), true);
deq("  with a fresh entry in place of the spent one", array_length(debug.hook_breakpoints), 2);
dcheck("  which is armed to fire once", debug.hook_breakpoints[1].once == true && debug.hook_breakpoints[1][$ "enabled"] != false);
deq("  and a resume asked for", debug.resume_request, true);
var wh_stood = debug.active_break;
__mmapi_debug_hook_hit(debug, "game.one");
dcheck("  a dispatch in the frame of the click fires nothing, since the game still sits at its break", debug.active_break == wh_stood);
__mmapi_debug_take_resume_request(debug);
deq("  the pass resumes the game", debug.paused, false);
__mmapi_debug_hook_hit(debug, "game.one");
deq("  and the next dispatch stops it again", debug.paused, true);
deq("  at the fresh entry, whose row reads active", __mmapi_window_hook_break_active(1), true);
__mmapi_debug_resume(debug);
deq("a plain resume removes the entry that fired", array_length(debug.hook_breakpoints), 1);
deq("  and leaves the one that is switched off", debug.hook_breakpoints[0][$ "enabled"], false);
debug.hook_breakpoints = [];
debug.active_break = undefined;
debug.paused = false;

// ── the Breaks list when the lists change under the window ───────────────
// The list is built again when its rows would show something else. A run to
// one hook and then to another puts the second hook's entry where the first
// one's was. The conditions the bodies above left are put back at the end.
var wh_kept_conditions = debug.breakpoints;
debug.breakpoints = [];
debug.paused = true;
__mmapi_window_run_to_hook("game.one");
__mmapi_debug_take_resume_request(debug);
var wh_rows = __mmapi_window_break_count();
var wh_built = __mmapi_window_breaks_signature();
__mmapi_debug_hook_hit(debug, "game.one");
__mmapi_window_run_to_hook("game.two");
deq("a run to another hook puts its entry where the spent one was", __mmapi_window_break_count(), wh_rows);
dcheck("  and the rows would show something else", __mmapi_window_breaks_signature() != wh_built);
__mmapi_debug_take_resume_request(debug);
debug.hook_breakpoints = [{ hook: "game.b", enabled: true }];
debug.breakpoints = [{ path: "global.__wh_sig", op: "==", value: 1, mode: "edge" }];
wh_built = __mmapi_window_breaks_signature();
debug.hook_breakpoints[0].enabled = false;
debug.breakpoints[0].enabled = false;
dcheck("an entry switched off shows the same row, since a row reads its state live", __mmapi_window_breaks_signature() == wh_built);
debug.breakpoints[0].value = 2;
dcheck("a condition's new value shows another row", __mmapi_window_breaks_signature() != wh_built);
wh_built = __mmapi_window_breaks_signature();
debug.break_on_error = true;
dcheck("  and so does the break on an error switched on", __mmapi_window_breaks_signature() != wh_built);
debug.break_on_error = false;
debug.breakpoints = [];

// A loaded entry is kept by itself and not by its place. When the entry that
// fired once ahead of it is removed, it is found at its new place, so the
// buttons act on the entry the form shows.
debug.paused = false;
debug.active_break = undefined;
debug.hook_breakpoints = [{ hook: "game.a", enabled: true, once: true }, { hook: "game.b", enabled: true }, { hook: "game.c", enabled: true }];
wstate.breaks_sig = __mmapi_window_breaks_signature();
__mmapi_debug_hook_hit(debug, "game.a");
__mmapi_window_hook_break_tapped(1);
deq("the second hook is loaded", debug.hook_breakpoints[wstate.hook_index].hook, "game.b");
__mmapi_window_breaks_changed();
deq("a list that shows what it showed moves nothing", wstate.hook_index, 1);

// A client's poll hands over fresh copies of the same entries. The rows read
// the same, so the loaded place is kept, and the copy at that place becomes
// the loaded entry.
var wh_copies = [{ hook: "game.a", enabled: true, once: true }, { hook: "game.b", enabled: true }, { hook: "game.c", enabled: true }];
debug.hook_breakpoints = wh_copies;
__mmapi_window_breaks_changed();
deq("fresh copies of the same entries leave the loaded place where it is", wstate.hook_index, 1);
dcheck("  and the copy at that place is the loaded entry now", wstate.hook_entry == wh_copies[1]);
deq("  so Off acts on the copy the agent holds", __mmapi_window_hook_break_enabled(1), true);
__mmapi_window_hook_toggle_tapped();
deq("    which it switches off", wh_copies[1].enabled, false);
__mmapi_window_hook_toggle_tapped();
__mmapi_debug_request_resume(debug);
__mmapi_debug_take_resume_request(debug);
deq("the resume removes the entry that fired once", array_length(debug.hook_breakpoints), 2);
__mmapi_window_breaks_changed();
deq("the loaded hook is found at its new place", wstate.hook_index, 0);
deq("  which holds the hook the form shows", debug.hook_breakpoints[wstate.hook_index].hook, "game.b");
__mmapi_window_hook_remove_tapped();
deq("Remove takes out the loaded hook", array_length(debug.hook_breakpoints), 1);
deq("  and leaves the one after it", debug.hook_breakpoints[0].hook, "game.c");

// A button pressed in the frame the list changed acts on the entry the form
// shows.
debug.hook_breakpoints = [{ hook: "game.a", enabled: true, once: true }, { hook: "game.b", enabled: true }, { hook: "game.c", enabled: true }];
wstate.breaks_sig = __mmapi_window_breaks_signature();
debug.paused = false;
debug.active_break = undefined;
__mmapi_debug_hook_hit(debug, "game.a");
__mmapi_window_hook_break_tapped(1);
__mmapi_debug_request_resume(debug);
__mmapi_debug_take_resume_request(debug);
__mmapi_window_hook_remove_tapped();
deq("Remove pressed right after the resume takes out the hook the form shows", array_length(debug.hook_breakpoints), 1);
deq("  and leaves the one after it", debug.hook_breakpoints[0].hook, "game.c");

// Off does the same.
debug.hook_breakpoints = [{ hook: "game.a", enabled: true, once: true }, { hook: "game.b", enabled: true }, { hook: "game.c", enabled: true }];
wstate.breaks_sig = __mmapi_window_breaks_signature();
debug.paused = false;
debug.active_break = undefined;
__mmapi_debug_hook_hit(debug, "game.a");
__mmapi_window_hook_break_tapped(1);
__mmapi_debug_request_resume(debug);
__mmapi_debug_take_resume_request(debug);
__mmapi_window_hook_toggle_tapped();
deq("Off pressed right after the resume switches off the hook the form shows", debug.hook_breakpoints[0].enabled, false);
deq("  and leaves the one after it on", debug.hook_breakpoints[1].enabled, true);
debug.hook_breakpoints = [];
debug.breakpoints = [];

// A tap on a row that the lists moved under is let go, since the row showed
// another entry than its place now holds.
debug.hook_breakpoints = [{ hook: "game.a", enabled: true }, { hook: "game.b", enabled: true }, { hook: "game.c", enabled: true }];
wstate.breaks_sig = __mmapi_window_breaks_signature();
__mmapi_window_break_reset_form();
array_delete(debug.hook_breakpoints, 0, 1);
__mmapi_window_hook_break_tapped(1);
deq("a tap on a row whose list moved loads nothing", wstate.hook_index, -1);
__mmapi_window_hook_break_tapped(1);
deq("  and the next tap, on the rows built again, loads the entry at that place", debug.hook_breakpoints[wstate.hook_index].hook, "game.c");
__mmapi_window_break_reset_form();
debug.hook_breakpoints = [];

// Two entries that read the same are told apart, since an entry is found by
// itself and not by what it holds.
var wh_twin_a = { hook: "game.twin", enabled: true };
var wh_twin_b = { hook: "game.twin", enabled: true };
deq("an entry is found by itself among others that read the same", __mmapi_window_place_of([wh_twin_a, wh_twin_b], wh_twin_b), 1);
deq("  and a copy of it is not found", __mmapi_window_place_of([wh_twin_a], { hook: "game.twin", enabled: true }), -1);

// What the signature goes by.
debug.hook_breakpoints = [];
debug.breakpoints = [{ path: "global.__wh_sig", op: "==", value: 1, mode: "level" }];
var wh_sig_level = __mmapi_window_breaks_signature();
debug.breakpoints[0].mode = "edge";
dcheck("a condition's mode is in the signature", __mmapi_window_breaks_signature() != wh_sig_level);
// A value that is live data stands still in it, or the list would be built
// again on every frame the data moved.
var wh_live = { ticks: 0 };
debug.breakpoints = [{ path: "global.__wh_sig", op: "==", value: wh_live, mode: "level" }];
var wh_sig_live = __mmapi_window_breaks_signature();
wh_live.ticks = 999;
dcheck("a value that is a struct stands still in the signature while its contents move", __mmapi_window_breaks_signature() == wh_sig_live);
var wh_list = [1, 2, 3];
debug.breakpoints = [{ path: "global.__wh_sig", op: "==", value: wh_list, mode: "level" }];
wh_sig_live = __mmapi_window_breaks_signature();
array_push(wh_list, 4);
dcheck("  and so does one that is an array", __mmapi_window_breaks_signature() == wh_sig_live);
// A value that is live data shows as its kind on its row, which stays true.
deq("a condition on a struct shows the kind and not what it held", __mmapi_window_break_words({ path: "global.x", op: "==", value: { n: 1 } }).cond, "global.x == <struct>");
deq("  and one on an array the same way", __mmapi_window_break_words({ path: "global.x", op: "==", value: [1, 2] }).cond, "global.x == <array>");
deq("  where a plain value shows as itself", __mmapi_window_break_words({ path: "global.x", op: "==", value: 5 }).cond, "global.x == 5");

// Loading a condition puts a loaded hook away, entry and all, and resting the
// form lets a loaded condition go.
debug.hook_breakpoints = [{ hook: "game.c", enabled: true }];
debug.breakpoints = [{ path: "global.__wh_a", op: "==", value: 1 }];
__mmapi_window_hook_break_tapped(0);
__mmapi_window_break_tapped(0);
dcheck("loading a condition puts the loaded hook away", wstate.hook_index == -1 && wstate.hook_entry == undefined);
__mmapi_window_break_reset_form();
dcheck("resting the form lets the loaded condition go", wstate.break_index == -1 && wstate.break_entry == undefined);
// With nothing loaded, a changed list rests nothing, so what is being typed
// into the form stays.
wstate.break_op = ">=";
wstate.breaks_sig = __mmapi_window_breaks_signature();
array_push(debug.hook_breakpoints, { hook: "game.e", enabled: true });
__mmapi_window_breaks_changed();
deq("with nothing loaded a changed list leaves the form as it is being filled in", wstate.break_op, ">=");
wstate.break_op = "==";
debug.breakpoints = [];

// A loaded entry that is gone from the list is loaded no more.
wstate.breaks_sig = __mmapi_window_breaks_signature();
__mmapi_window_hook_break_tapped(0);
debug.hook_breakpoints = [{ hook: "game.d", enabled: true }];
__mmapi_window_breaks_changed();
deq("a loaded hook that a new list does not hold is loaded no more", wstate.hook_index, -1);
dcheck("  and its entry is let go", wstate.hook_entry == undefined);

// A condition is kept the same way.
debug.hook_breakpoints = [];
debug.breakpoints = [{ path: "global.__wh_a", op: "==", value: 1 }, { path: "global.__wh_b", op: "==", value: 2 }];
wstate.breaks_sig = __mmapi_window_breaks_signature();
__mmapi_window_break_tapped(1);
array_delete(debug.breakpoints, 0, 1);
__mmapi_window_breaks_changed();
deq("a loaded condition is found at its new place", wstate.break_index, 0);
deq("  which holds the condition the form shows", debug.breakpoints[wstate.break_index].path, "global.__wh_b");
debug.breakpoints = [5];
__mmapi_window_breaks_changed();
deq("  and is loaded no more when the list holds it no longer", wstate.break_index, -1);
debug.breakpoints = wh_kept_conditions;
__mmapi_window_break_reset_form();
wstate.stack_index = -1;
wstate.stack_selected = "";
wstate.tab = "watches";

// ── the Call button, with the window closed ────────────────────────────────
// A function that declares no arguments is called with an empty line. The call
// is made by hand, so its log line does not wait for the batch.
function wh_ping() { return "pong"; }
mmapi_debug_register_fn("wh_ping", wh_ping);
mmapi_log_set_sinks(false, true);
__mmapi_window_state().call = "wh_ping";
__mmapi_window_call_tapped();
deq("the Call button runs the selected function", debug.last_call.result, "pong");
deq("  and tells the footer", __mmapi_window_state().last_action, "Called: wh_ping -> \"pong\"");
deq("  and leaves no log line waiting", __mmapi_log_buffer("mmapi").pending, 0);

// Every field is empty with the window closed. A function whose arguments may
// all be left empty is called with their defaults, which is what the console
// passes for an argument that is left out.
function wh_where(location, x, count) { return [location, x, count]; }
mmapi_debug_register_fn("wh_where", wh_where, { args: [wh_town, wh_maybe, wh_count] });
__mmapi_window_state().call = "wh_where";
__mmapi_window_call_tapped();
var wh_got = debug.last_call.result;
deq("empty fields pass their defaults to the function", wh_got[0], "town");
dcheck("  and undefined for an optional argument with none", wh_got[1] == undefined);
deq("  each in its place", wh_got[2], 3);
function wh_needs(item, count) { return [item, count]; }
mmapi_debug_register_fn("wh_needs", wh_needs, { args: [{ name: "item", type: "string" }, wh_count] });
__mmapi_window_state().call = "wh_needs";
__mmapi_window_call_tapped();
deq("a function with a required argument left empty is not called", __mmapi_window_state().last_action, "Enter the Required Arguments");
deq("  and the last call stands", debug.last_call.target, "fn:wh_where");

// A function that throws tells the footer what it threw. The engine's text for
// the error is quoted, wraps the thrown text, and carries a VM backtrace, and
// the footer shows none of that. The agent's record and the log keep the whole
// text.
function wh_throws() { throw "wh: no such item"; }
mmapi_debug_register_fn("wh_throws", wh_throws);
__mmapi_window_state().call = "wh_throws";
__mmapi_window_call_tapped();
var wh_footer = __mmapi_window_state().last_action;
deq("a function that throws is named in the footer", string_pos("Call error: wh_throws: ", wh_footer), 1);
dcheck("  with the error's message", string_pos("wh: no such item", wh_footer) > 0);
dcheck("  which holds no backtrace", string_pos("VM backtrace", wh_footer) == 0);
dcheck("  and none of the quoting the engine's text has", string_pos("\\\"", wh_footer) == 0 && string_pos(": \"", wh_footer) == 0);
deq("  so the footer reads as the mod threw it", wh_footer, "Call error: wh_throws: wh: no such item");
dcheck("the agent's record keeps the backtrace", string_pos("VM backtrace", debug.last_call.error) > 0);
var wh_threw_logged = false;
var wh_log_lines = mmapi_log_buffer_lines("mmapi");
for (var wt = 0; wt < array_length(wh_log_lines); wt++) {
    if (string_pos("[call] fn:wh_throws THREW: ", wh_log_lines[wt]) > 0 && string_pos("VM backtrace", wh_log_lines[wt]) > 0) { wh_threw_logged = true; }
}
dcheck("  and so does the log", wh_threw_logged);

// ── the title band's buttons tell the footer ─────────────────────────────
var wh_agent = __mmapi_debug_state();
wh_agent.paused = false;
wh_agent.game_frame = 70;
__mmapi_window_pause_tapped();
deq("Pause tells the footer the frame it stopped on", __mmapi_window_state().last_action, "Paused: game_frame 70");
__mmapi_window_step_tapped();
deq("Step names the frame it leaves and the one it reaches", __mmapi_window_state().last_action, "Stepped: game_frame 70 -> 71");
deq("  and asks for one frame", wh_agent.step_request, true);
wh_agent.step_request = false;
__mmapi_window_pause_tapped();
deq("The same button on a paused game tells the footer it resumed", __mmapi_window_state().last_action, "Resumed");
deq("  and asks the agent for the resume", wh_agent.resume_request, true);
deq("  which leaves it paused until its next pass", wh_agent.paused, true);
deq("  while a display shows the resume as made", __mmapi_debug_sits_paused(wh_agent), false);
// The button reads Pause by then, so a second press is a pause, and the
// resume that was asked for is dropped.
__mmapi_window_pause_tapped();
deq("a second press before the pass is a pause", __mmapi_window_state().last_action, "Paused: game_frame 70");
deq("  which drops the resume that was asked for", wh_agent.resume_request, false);
deq("  and leaves the agent paused", wh_agent.paused, true);
__mmapi_window_pause_tapped();
// A Step pressed after a resume was asked for is the newer wish.
__mmapi_window_step_tapped();
deq("a Step pressed after a resume was asked for asks for the step", wh_agent.step_request, true);
deq("  and drops the resume", wh_agent.resume_request, false);
wh_agent.step_request = false;
__mmapi_window_pause_tapped();
__mmapi_debug_take_resume_request(wh_agent);
deq("  and that pass resumes the game", wh_agent.paused, false);
__mmapi_window_state().call = "";
mmapi_log_set_sinks(false, false);

// ── the footer's resting text ──────────────────────────────────────────────
// What the footer shows for a tab's selection, on a row's tap, a tab switch,
// and the open.
var rest = __mmapi_window_state();
rest.watch_selected = "";
rest.browse_selected = "";
rest.break_index = -1;
rest.call = "";
deq("with no watch selected Watches rests on its prompt", __mmapi_window_rest_text("watches"), "Select a Watch");
rest.watch_selected = "global.__wh_zeta.a";
deq("  and with one selected, on its whole path", __mmapi_window_rest_text("watches"), "Selected: global.__wh_zeta.a");
deq("with no key selected Browse rests on its prompt", __mmapi_window_rest_text("browse"), "Select a Key");
rest.browse_selected = "global.__wh_zeta";
deq("  and with one selected, on its whole path", __mmapi_window_rest_text("browse"), "Selected: global.__wh_zeta");
deq("with no breakpoint loaded Breaks rests on its prompt", __mmapi_window_rest_text("breaks"), "Select a Breakpoint");
rest.break_index = 0;
deq("  and with one loaded, on the breakpoint being edited", __mmapi_window_rest_text("breaks"), "Editing: break 0");
deq("with no function selected Call rests on its prompt", __mmapi_window_rest_text("call"), "Select a Function");
rest.call = "wh_ping";
deq("  and with one selected, on its name", __mmapi_window_rest_text("call"), "Selected: wh_ping");
rest.watch_selected = "";
rest.browse_selected = "";
rest.break_index = -1;
rest.call = "";

// ── a mod excluded from the debugger ───────────────────────────────────────
// These lines come after every body that registers a function, since the
// declare changes which mod is current.
function wh_has(list, value) {
    for (var i = 0; i < array_length(list); i++) {
        if (list[i] == value) { return true; }
    }
    return false;
}
mmapi_mod_declare("wh_hidden", "1");
global.__wh_hidden = { a: 1 };
global.__wh_hidden_extra = 3;
global.__wh_hiddenish = 4;
global.__author_wh_hidden_a1b2c = 5;
dcheck("a declared mod's global struct is in the globals list", wh_has(__mmapi_window_browse_roots(), "global.__wh_hidden"));
dcheck("  with a global named under it", wh_has(__mmapi_window_browse_roots(), "global.__wh_hidden_extra"));
mmapi_debug_exclude();
dcheck("  until the mod excludes itself", wh_has(__mmapi_window_browse_roots(), "global.__wh_hidden") == false);
dcheck("  which takes the global named under it too", wh_has(__mmapi_window_browse_roots(), "global.__wh_hidden_extra") == false);
dcheck("  and one that carries its name behind other words", wh_has(__mmapi_window_browse_roots(), "global.__author_wh_hidden_a1b2c") == false);
dcheck("  and leaves a name that only starts the same way", wh_has(__mmapi_window_browse_roots(), "global.__wh_hiddenish"));
mmapi_mod_declare("wh_hidden_extra", "1");
dcheck("a second mod named for that global does not bring it back", wh_has(__mmapi_window_browse_roots(), "global.__wh_hidden_extra") == false);

// A path typed in the window is held to the same rule. One that starts at an
// excluded mod's global, or at one of MMAPI's own globals other than the three
// a path may read, reads as a path that is not found. The agent's own reader
// is not held to it, and neither is the file protocol.
global.__wh_open = { a: 7 };
deq("a typed path into an excluded mod's global is hidden", __mmapi_debug_path_hidden("global.__wh_hidden.a"), true);
deq("  and so is the global itself", __mmapi_debug_path_hidden("global.__wh_hidden"), true);
deq("  and the same path without the word global", __mmapi_debug_path_hidden("__wh_hidden.a"), true);
deq("  and a global named under the mod's", __mmapi_debug_path_hidden("global.__wh_hidden_extra"), true);
deq("  and one that carries its name behind other words", __mmapi_debug_path_hidden("global.__author_wh_hidden_a1b2c"), true);
deq("a name that only starts the same way is not", __mmapi_debug_path_hidden("global.__wh_hiddenish"), false);
deq("another global is not", __mmapi_debug_path_hidden("global.__wh_open.a"), false);
deq("the registry of excluded functions is hidden from a typed path", __mmapi_debug_path_hidden("global.__mmapi_debug_hidden.fns"), true);
deq("  and so is one of MMAPI's own named without the word global", __mmapi_debug_path_hidden("__mmapi_window.browse"), true);
deq("  and a name of MMAPI's that no global has yet", __mmapi_debug_path_hidden("global.__mmapi_wh_later"), true);
deq("the agent's state is not", __mmapi_debug_path_hidden("global.__mmapi_debug.paused"), false);
deq("  nor the error counts", __mmapi_debug_path_hidden("global.__mmapi_errors.total"), false);
deq("  nor the hook statistics", __mmapi_debug_path_hidden("global.__mmapi_debug_stats"), false);
deq("  and those three are all of MMAPI's that a path reads", __mmapi_debug_path_hidden("global.__mmapi_errors_extra"), true);
deq("a path that starts at an object is not", __mmapi_debug_path_hidden("obj_ari.x"), false);
deq("  nor at an object whose name carries the mod's name, which is no global", __mmapi_debug_path_hidden("obj_wh_hidden.x"), false);
deq("  nor one pinned to an instance", __mmapi_debug_path_hidden("par_monster#1-1.hit_points"), false);
deq("  nor a path to nothing", __mmapi_debug_path_hidden("__wh_nowhere.a"), false);

dcheck("the window reads an excluded mod's global as not found", mmapi_debug_is_unresolved(__mmapi_window_resolve("global.__wh_hidden.a")));
deq("  while the agent's own reader still reads it", mmapi_debug_resolve("global.__wh_hidden.a"), 1);
// A global whose name has a dot in it is read through the global scope. A
// name that carries an excluded mod's name as a word, with a dot where an
// underscore would be, reads as not found there as well.
global[$ "__wh_hidden.cache"] = 12;
global[$ "wh_hidden.data"] = 13;
global[$ "__wh_open.cache"] = 14;
dcheck("the window reads a dotted global named for an excluded mod as not found", mmapi_debug_is_unresolved(__mmapi_window_keyed_value("", "__wh_hidden.cache")));
dcheck("  with or without the underscores before the mod's name", mmapi_debug_is_unresolved(__mmapi_window_keyed_value("", "wh_hidden.data")));
deq("  and reads another mod's dotted global", __mmapi_window_keyed_value("", "__wh_open.cache"), 14);
dcheck("  and reads a plain global of the excluded mod as not found as well", mmapi_debug_is_unresolved(__mmapi_window_keyed_value("", "__wh_hidden")));
dcheck("the globals list leaves out a dotted global named for an excluded mod",
    wh_has(__mmapi_window_browse_roots(), "global.__wh_hidden.cache") == false && wh_has(__mmapi_window_browse_roots(), "global.wh_hidden.data") == false);
dcheck("  and lists another mod's", wh_has(__mmapi_window_browse_roots(), "global.__wh_open.cache"));
global[$ "__wh_hidden.cache"] = undefined;
global[$ "wh_hidden.data"] = undefined;
global[$ "__wh_open.cache"] = undefined;
deq("the window reads another global", __mmapi_window_resolve("global.__wh_open.a"), 7);
deq("the window reads the agent's state", __mmapi_window_resolve("global.__mmapi_debug.paused"), debug.paused);

var wh_watching = array_length(debug.watch_paths);
deq("a watch on an excluded mod's global is refused", __mmapi_window_add_watch("global.__wh_hidden.a"), false);
deq("  as a path that is not found", __mmapi_window_state().last_action, "Did not resolve: global.__wh_hidden.a");
deq("  and nothing joins the list", array_length(debug.watch_paths), wh_watching);
deq("a watch on another global is taken", __mmapi_window_add_watch("global.__wh_open.a"), true);

// The watch list is shared with the file protocol, so a client may hold a
// watch the window does not show.
array_push(debug.watch_paths, "global.__wh_hidden.a");
var wh_rows = __mmapi_window_watch_rows();
dcheck("a watch a client set on an excluded mod's global has no row", wh_has(wh_rows, "global.__wh_hidden.a") == false);
dcheck("  and the other watches keep theirs", wh_has(wh_rows, "global.__wh_open.a"));
deq("  one row short of the agent's list", array_length(wh_rows), array_length(debug.watch_paths) - 1);
dcheck("  which still holds the client's watch", wh_has(debug.watch_paths, "global.__wh_hidden.a"));
array_pop(debug.watch_paths);

deq("a Set on an excluded mod's global is refused", __mmapi_window_apply_set("global.__wh_hidden.a", "9"), false);
deq("  and the value is as it was", global.__wh_hidden.a, 1);
deq("a Set that would replace the global itself is refused", __mmapi_window_apply_set("global.__wh_hidden", "9"), false);
dcheck("  and the global is as it was", is_struct(global.__wh_hidden));
deq("a value copied from an excluded mod's global does not resolve", __mmapi_window_apply_set("global.__wh_open.a", "@global.__wh_hidden.a"), false);
deq("  and the target keeps its value", global.__wh_open.a, 7);
deq("a Set on another global still writes", __mmapi_window_apply_set("global.__wh_open.a", "8"), true);
deq("  the typed value", global.__wh_open.a, 8);

// The window writes to none of MMAPI's own globals, the three a path may read
// among them. The agent's own writer is not held to it, and neither is the
// file protocol.
var wh_emit_every = debug.emit_every;
deq("a Set on the agent's state is refused", __mmapi_window_apply_set("global.__mmapi_debug.emit_every", "1"), false);
deq("  in words of its own", __mmapi_window_state().last_action, "Cannot set: MMAPI global");
deq("  and the value is as it was", debug.emit_every, wh_emit_every);
deq("  and so is one without the word global", __mmapi_window_apply_set("__mmapi_debug.emit_every", "1"), false);
deq("  which leaves the value too", debug.emit_every, wh_emit_every);
deq("a Set on the error counts is refused", __mmapi_window_apply_set("global.__mmapi_errors.total", "5"), false);
deq("  in the same words", __mmapi_window_state().last_action, "Cannot set: MMAPI global");
deq("a Set that would make a global under MMAPI's name is refused", __mmapi_window_apply_set("global.__mmapi_wh_made", "1"), false);
dcheck("  and none is made", global[$ "__mmapi_wh_made"] == undefined);
deq("a Set on the window's own state is refused", __mmapi_window_apply_set("global.__mmapi_window.browse", "\"global.__wh_hidden\""), false);
deq("  as a path that is not found", __mmapi_window_state().last_action, "Did not resolve: global.__mmapi_window.browse");
deq("  and the state is as it was", __mmapi_window_state().browse, "");
__mmapi_debug_apply_set("global.__mmapi_debug.emit_every", wh_emit_every + 1);
deq("the agent's own writer still writes there", debug.emit_every, wh_emit_every + 1);
debug.emit_every = wh_emit_every;
deq("a watch on the agent's state is still taken", __mmapi_window_path_open("global.__mmapi_debug.game_frame"), true);

// An @path hands a struct or an array over as itself, so Set takes only a
// plain value from one of MMAPI's globals. A second name for one of them would
// be written through like any other global.
deq("a Set that would hand over the agent's state is refused", __mmapi_window_apply_set("global.__wh_alias", "@global.__mmapi_debug"), false);
deq("  in words of its own", __mmapi_window_state().last_action, "Cannot copy: MMAPI struct or array");
dcheck("  and no second name is made", global[$ "__wh_alias"] == undefined);
deq("  and so is one for a list inside it", __mmapi_window_apply_set("global.__wh_alias", "@global.__mmapi_debug.breakpoints"), false);
deq("  and one without the word global", __mmapi_window_apply_set("global.__wh_alias", "@__mmapi_debug.watch_paths"), false);
__mmapi_errors();
__mmapi_window_say("");
deq("  and one for the error counts", __mmapi_window_apply_set("global.__wh_alias", "@global.__mmapi_errors"), false);
deq("  in the same words", __mmapi_window_state().last_action, "Cannot copy: MMAPI struct or array");
dcheck("  which make none either", global[$ "__wh_alias"] == undefined);
deq("a plain value there is still copied", __mmapi_window_apply_set("global.__wh_open.a", "@global.__mmapi_debug.emit_every"), true);
deq("  as the value it is", global.__wh_open.a, debug.emit_every);
global.__wh_struct = { inner: { b: 2 } };
deq("a struct from another global is still handed over", __mmapi_window_apply_set("global.__wh_open.a", "@global.__wh_struct.inner"), true);
dcheck("  as itself", global.__wh_open.a == global.__wh_struct.inner);
global.__wh_open.a = 8;

// Browse lists keys through the agent, which reads every path. A path the
// window does not read lists nothing.
var wh_window = __mmapi_window_state();
wh_window.browse = "global.__wh_hidden";
deq("Browse lists no key under an excluded mod's global", array_length(__mmapi_window_browse_entries()), 0);
deq("  where the agent lists one", array_length(__mmapi_debug_keys_raw("global.__wh_hidden")), 1);
wh_window.browse = "global.__mmapi_log_buffers";
deq("  nor under one of MMAPI's globals a path does not read", array_length(__mmapi_window_browse_entries()), 0);
wh_window.browse = "global.__wh_open";
deq("  and lists the keys of another global", array_length(__mmapi_window_browse_entries()), 1);
wh_window.browse = "global.__mmapi_debug";
dcheck("  and of the agent's state", array_length(__mmapi_window_browse_entries()) > 0);
wh_window.browse = "";

// A key with a dot in it. A path is split at its dots, so no path reaches the
// key. Its row reads the value through the container and the key, and takes no
// watch and no Set.
global.__wh_keys = { plain: 3 };
global.__wh_keys[$ "game.clock_tick"] = 41;
global.__wh_keys[$ "kit.fn"] = { inside: 1 };
wh_window.browse = "global.__wh_keys";
var wh_rows = __mmapi_window_browse_entries();
var wh_plain = undefined;
var wh_dotted = undefined;
var wh_dotted_struct = undefined;
for (var wr = 0; wr < array_length(wh_rows); wr++) {
    if (wh_rows[wr].key == "plain") { wh_plain = wh_rows[wr]; }
    if (wh_rows[wr].key == "game.clock_tick") { wh_dotted = wh_rows[wr]; }
    if (wh_rows[wr].key == "kit.fn") { wh_dotted_struct = wh_rows[wr]; }
}
deq("Browse lists a key with a dot in it beside the plain ones", array_length(wh_rows), 3);
deq("  the plain key as a path the agent reads", wh_plain.kind, "");
deq("  and the dotted one as its own kind, with the key kept", wh_dotted.kind + ":" + wh_dotted.ref, "dotted:game.clock_tick");
dcheck("the path such a row would have reads as not found", mmapi_debug_is_unresolved(mmapi_debug_resolve(wh_dotted.path)));
deq("  and the row reads the value through the container and the key", __mmapi_window_keyed_value("global.__wh_keys", wh_dotted.ref), 41);
deq("a dotted key that holds a struct does not open", wh_dotted_struct.deep, false);
dcheck("a key the container does not hold reads as not found", mmapi_debug_is_unresolved(__mmapi_window_keyed_value("global.__wh_keys", "no.such")));
dcheck("  and so does any key of a container that is not there", mmapi_debug_is_unresolved(__mmapi_window_keyed_value("global.__wh_nowhere", "a.b")));
var wh_watched = array_length(debug.watch_paths);
__mmapi_window_browse_tapped(wh_dotted.path, wh_dotted.deep, wh_dotted.open, wh_dotted.kind);
__mmapi_window_browse_watch_tapped();
deq("Watch on such a row says why it cannot", wh_window.last_action, "Cannot watch: no path reaches this key");
deq("  and adds no watch", array_length(debug.watch_paths), wh_watched);
__mmapi_window_browse_set_tapped();
deq("Set says the same", wh_window.last_action, "Cannot set: no path reaches this key");
deq("  and writes nothing", global.__wh_keys[$ "game.clock_tick"], 41);
// A key that is empty is out of a path's reach as well, and so is a global
// whose own name has a dot in it.
global.__wh_keys[$ ""] = 8;
var wh_empty = undefined;
wh_rows = __mmapi_window_browse_entries();
for (var we = 0; we < array_length(wh_rows); we++) {
    if (wh_rows[we].key == "") { wh_empty = wh_rows[we]; }
}
deq("a key that is empty is listed as its own kind too", wh_empty.kind, "dotted");
deq("  and reads through the container", __mmapi_window_keyed_value("global.__wh_keys", ""), 8);
global[$ "__wh.dotted_global"] = 6;
wh_window.browse = "";
var wh_root = undefined;
wh_rows = __mmapi_window_browse_entries();
for (var wg = 0; wg < array_length(wh_rows); wg++) {
    if (wh_rows[wg].key == "__wh.dotted_global") { wh_root = wh_rows[wg]; }
}
dcheck("a global whose name has a dot in it is listed as its own kind", wh_root != undefined && wh_root.kind == "dotted");
deq("  and reads from the global scope itself", __mmapi_window_keyed_value("", "__wh.dotted_global"), 6);
dcheck("  where a name no global has reads as not found", mmapi_debug_is_unresolved(__mmapi_window_keyed_value("", "__wh.no_such")));
global[$ "__wh.dotted_global"] = undefined;
wh_window.browse = "";
wh_window.browse_selected = "";
wh_window.browse_live = "";

deq("a break on an excluded mod's global is not taken", __mmapi_window_path_open("global.__wh_hidden.a"), false);
deq("  and one on another global is", __mmapi_window_path_open("global.__wh_open.a"), true);

var wh_sealed = __mmapi_window_seal_refs([mmapi_console_parse_value("@global.__wh_hidden.a"), mmapi_console_parse_value("@global.__wh_open.a"), 5]);
dcheck("an @path into an excluded mod's global is passed to a call as undefined", wh_sealed[0] == undefined);
dcheck("  another @path is left for the agent to read", is_struct(wh_sealed[1]));
deq("  and a plain value is untouched", wh_sealed[2], 5);

// ── a list built while its tab is hidden ─────────────────────────────────
// The game's scroller switches its scroll bar on when its rows overflow, and
// a node that is switched on is drawn whatever tab it sits in. The bar of a
// list that is built for a tab that is not shown is taken out of the drawing
// again, without its own switch being touched, so that showing the tab brings
// it back. The bar of the shown tab's list is left alone.
global.__wh_bars_out = [];
global.ANCHOR = {
    disable_node: function(node, personal) { array_push(global.__wh_bars_out, [node, personal, global.__wh_bar_added()]); },
};
function wh_bar_scroller(name) {
    return { scroll_bar_root: { name: name }, added: 0, add_vertical_space: function(height) { self.added += height; } };
}
var wh_bar_shown = wh_bar_scroller("shown");
var wh_bar_hidden = wh_bar_scroller("hidden");
global.__wh_bar_list = wh_bar_hidden;
global.__wh_bar_added = function() { return global.__wh_bar_list.added; };
wstate.menu = { scrollers: { browse: wh_bar_shown, watches: wh_bar_hidden } };
var wh_bar_tab_was = wstate.tab;
wstate.tab = "browse";
__mmapi_window_finish_list(wh_bar_shown);
deq("a list ended for the tab that is shown leaves its scroll bar as the scroller set it", array_length(global.__wh_bars_out), 0);
deq("  and gets its closing space", wh_bar_shown.added, 12);
__mmapi_window_finish_list(wh_bar_hidden);
deq("a list ended for a tab that is not shown has its scroll bar taken out of the drawing", array_length(global.__wh_bars_out), 1);
dcheck("  which is that list's own bar", global.__wh_bars_out[0][0] == wh_bar_hidden.scroll_bar_root);
deq("  and its own switch is not touched, so showing the tab brings it back", global.__wh_bars_out[0][1], false);
deq("  and it gets its closing space as well", wh_bar_hidden.added, 12);
// The closing space can be what tips a list over, so the bar is taken out
// after it is added.
deq("  ahead of the bar being taken out", global.__wh_bars_out[0][2], 12);
wstate.tab = wh_bar_tab_was;
global.ANCHOR = undefined;
wstate.menu = undefined;
