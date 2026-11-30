// Browse's list of live instances, with the window closed. The globals list is
// led by a row for them, that row opens a list of the objects that have one,
// and an object's row opens a list of its instances. An instance opens the
// list of its variables. Watch and Set are refused for an object, an instance,
// and a variable that holds an instance.

global.__test_instances = [];
global.__mmapi_object_parents = ["par_NPC", "par_monster"];
test_object("par_NPC");
test_object("obj_pet");
test_instance("Game", "", 6, 1, {});
test_instance("obj_ari", "", 7, 1, { x: 1 });
var sap = test_instance("obj_monster_sap", "par_monster", 1679, 5, { hit_points: 36 });
test_instance("obj_monster_mite", "par_monster", 1694, 5, { hit_points: 24 });
var state = __mmapi_window_state();

function wi_find(entries, key) {
    for (var i = 0; i < array_length(entries); i++) {
        if (entries[i].key == key) { return entries[i]; }
    }
    return undefined;
}

deq("one instance reads in the singular", __mmapi_window_count_text(1), "1 instance");
deq("  and any other count in the plural", __mmapi_window_count_text(2), "2 instances");
deq("the objects list is in the list of live instances", __mmapi_window_live_level("instances"), true);
deq("  and so is one object's list", __mmapi_window_live_level("instances.par_monster"), true);
deq("  and a path into the game's data is not", __mmapi_window_live_level("global.instances"), false);
deq("  nor the globals list", __mmapi_window_live_level(""), false);

// ── the three levels ───────────────────────────────────────────────────────
state.browse = "";
var top = __mmapi_window_browse_entries();
deq("the globals list is led by the row for the live instances", top[0].key, "instances");
deq("  which opens the objects list", top[0].open, "instances");
deq("  and reads as a count of them all", top[0].kind, "live");
dcheck("  with the globals after it", array_length(top) > 1 && top[1].kind == "");
deq("  each selected and opened by its path", top[1].open, top[1].path);

state.browse = "instances";
var groups = __mmapi_window_browse_entries();
var group = wi_find(groups, "par_monster");
dcheck("the objects list holds a parent that has instances", group != undefined);
deq("  selected by its name, which is the head of a typed path", group.path, "par_monster");
deq("  and opening its own list", group.open, "instances.par_monster");
deq("  as a key that opens", group.deep, true);
dcheck("  beside each object with a live instance", wi_find(groups, "obj_monster_sap") != undefined && wi_find(groups, "Game") != undefined);
dcheck("  and without a parent that has none", wi_find(groups, "par_NPC") == undefined);

state.browse = "instances.par_monster";
var rows = __mmapi_window_browse_entries();
deq("an object's list has one row for each instance", array_length(rows), 2);
deq("  keyed by its position", rows[1].key, "1");
deq("  selected by its pinned path", rows[0].path, "par_monster#1679-5");
deq("  shown by its object and label", rows[0].text, "obj_monster_sap #1679-5");
deq("  and opening the list of its variables", rows[0].open, "par_monster#1679-5");
deq("  as a key that opens", rows[0].deep, true);
dcheck("  with the instance kept for the live read", rows[0].ref == sap);
state.browse = "instances.obj_monster_mite";
deq("an object under a parent lists its own instances too", array_length(__mmapi_window_browse_entries()), 1);
state.browse = "instances.obj_pet";
deq("an object with no instance has an empty list", array_length(__mmapi_window_browse_entries()), 0);
state.browse = "instances.obj_nothing";
deq("  and so has a name no object has", array_length(__mmapi_window_browse_entries()), 0);

global.__wi_data = { a: 1, b: { c: 2 } };
state.browse = "global.__wi_data";
var data = __mmapi_window_browse_entries();
deq("a path into the game's data lists its keys", array_length(data), 2);
deq("  each selected and opened by its own path", data[0].open, data[0].path);
deq("  and read through the agent", data[0].kind, "");
state.browse = "";

deq("the instances list is one level under the globals list", __mmapi_window_parent_path("instances"), "");
deq("  and an object's list is one level under that", __mmapi_window_parent_path("instances.par_monster"), "instances");
deq("  and an instance is one level under its object's list", __mmapi_window_parent_path("par_monster#1679-5"), "instances.par_monster");
deq("  and a variable is one level under its instance", __mmapi_window_parent_path("par_monster#1679-5.hit_points"), "par_monster#1679-5");

// An opened instance lists its variables through the agent, like any path.
state.browse = "par_monster#1679-5";
var fields = __mmapi_window_browse_entries();
dcheck("an opened instance lists its variables", wi_find(fields, "hit_points") != undefined);
deq("  each selected by a path through the instance", wi_find(fields, "hit_points").path, "par_monster#1679-5.hit_points");
deq("  and read through the agent", wi_find(fields, "hit_points").kind, "");
deq("  which resolves it", mmapi_debug_resolve("par_monster#1679-5.hit_points"), 36);
deq("an opened instance is not a level of the instances list", __mmapi_window_live_level("par_monster#1679-5"), false);
state.browse = "";

sap.leap = function() { return 1; };
deq("a method reads as a word in a value column", __mmapi_window_value_text(sap.leap), "<method>");
deq("  and a plain value as itself", __mmapi_window_value_text(36), "36");

// ── the buttons ────────────────────────────────────────────────────────────
state.browse_selected = "par_monster#1679-5";
state.browse_live = "instance";
state.browse_deep = false;
__mmapi_window_browse_set_tapped();
deq("Set on an instance is refused", state.last_action, "Cannot set: instance");
__mmapi_window_browse_watch_tapped();
deq("Watch on an instance is refused", state.last_action, "Cannot watch: instance");
deq("  and adds no watch", array_length(__mmapi_debug_state().watch_paths), 2);
state.browse_selected = "par_monster";
state.browse_live = "group";
__mmapi_window_browse_watch_tapped();
deq("  and so is Watch on an object's row", state.last_action, "Cannot watch: instance");
state.browse_selected = "obj_ari#7-1.target";
state.browse_live = "ref";
__mmapi_window_browse_watch_tapped();
deq("  and on a variable that holds an instance", state.last_action, "Cannot watch: instance");
__mmapi_window_browse_set_tapped();
deq("  which Set refuses too", state.last_action, "Cannot set: instance");
state.browse_selected = "obj_ari#7-1.x";
state.browse_live = "";
__mmapi_window_browse_watch_tapped();
deq("Watch on a variable inside an instance adds it", state.last_action, "Watching: obj_ari#7-1.x");
__mmapi_debug_state().watch_paths = ["global.__mmapi_debug.game_frame", "global.__mmapi_debug.paused"];
deq("an instance is opened by its pinned path under its own object's name", __mmapi_window_instance_path(sap), "obj_monster_sap#1679-5");
state.browse_selected = "par_monster#1679-5";
state.browse_live = "instance";
deq("the footer rests on a selected instance's pinned path", __mmapi_window_rest_text("browse"), "Selected: par_monster#1679-5");
state.browse_selected = "";
state.browse_live = "";
