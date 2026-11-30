// Paths that start at a live instance of a game object. An object is found by
// its name and read through its instance, a number picks an instance by
// position, a path through a parent reads the instances of the objects under
// it, and a pinned path names one instance by its id for as long as it lives.

var debug = __mmapi_debug_state();
global.__test_instances = [];
var game = test_instance("Game", "", 6, 1, { last_serde_path: "save.sav" });
var ari = test_instance("obj_ari", "", 7, 1, { x: 100, y: 50 });
var sap = test_instance("obj_monster_sap", "par_monster", 1679, 5, { hit_points: 36 });
var mite = test_instance("obj_monster_mite", "par_monster", 1694, 5, { hit_points: 24 });
var juniper = test_instance("obj_juniper", "par_NPC", 40, 2, { x: 3 });

function in_unresolved(path) {
    return mmapi_debug_is_unresolved(mmapi_debug_resolve(path));
}

// ── by name and by position ────────────────────────────────────────────────
deq("an object is read through its one instance", mmapi_debug_resolve("Game.last_serde_path"), "save.sav");
deq("  and so is the player", mmapi_debug_resolve("obj_ari.x"), 100);
deq("a number after the name picks an instance by position", mmapi_debug_resolve("par_monster.1.hit_points"), 24);
deq("  and with no number the first is used", mmapi_debug_resolve("par_monster.hit_points"), 36);
dcheck("a position past the last instance is unresolved", in_unresolved("par_monster.2.hit_points"));
deq("an object under a parent is found by its own name", mmapi_debug_resolve("obj_juniper.x"), 3);
deq("  and takes a position too", mmapi_debug_resolve("obj_monster_mite.0.hit_points"), 24);
test_object("obj_pet");
deq("an object with no instance is still found by its name", __mmapi_debug_object("obj_pet"), "obj_pet");
dcheck("  and a path through it is unresolved", in_unresolved("obj_pet.x"));
dcheck("a name no object has finds none", __mmapi_debug_object("obj_nothing") == undefined);
dcheck("  and a path through it is unresolved", in_unresolved("obj_nothing.x"));
// An object's name and a position name an instance and no variable, so Set
// refuses the path and writes nothing.
var in_first = mmapi_debug_resolve("par_monster");
deq("Set at an object's name and a position is refused", __mmapi_debug_apply_set("par_monster.1", 5).why, "instance");
dcheck("  and writes no variable onto the first instance", in_first[$ "1"] == undefined);

global.obj_shadow = { x: 9 };
test_instance("obj_shadow", "", 90, 1, { x: 1 });
deq("a global of that name is read before the object is looked for", mmapi_debug_resolve("obj_shadow.x"), 9);
deq("the global prefix still reads a global", mmapi_debug_resolve("global.obj_shadow.x"), 9);
global.par_monster = { hit_points: 77 };
deq("  and a global is read first under a parent's name too", mmapi_debug_resolve("par_monster.hit_points"), 77);
deq("  where Set at that name and a number writes a key of the global, since the name is no object's there", __mmapi_debug_apply_set("par_monster.1", 5).why, "");
deq("    which holds the value", global.par_monster[$ "1"], 5);
dcheck("    and no instance does", sap[$ "1"] == undefined);
global.par_monster = undefined;
deq("  and the parent again once the global is gone", mmapi_debug_resolve("par_monster.hit_points"), 36);

__mmapi_debug_apply_set("par_monster.1.hit_points", 5);
deq("a value is set through an instance path", mite.hit_points, 5);

// ── labels ─────────────────────────────────────────────────────────────────
deq("the numbers of a text are read in order", __mmapi_debug_id_numbers("Id { index: 7, generation: 12 }"), "7-12");
deq("  a text that ends on a number included", __mmapi_debug_id_numbers("slot 3 of 40"), "3-40");
deq("  and a text with none gives nothing", __mmapi_debug_id_numbers("no numbers"), "");
deq("an instance's label is the numbers of its id", __mmapi_debug_instance_label(sap), "1679-5");

// ── pinned ─────────────────────────────────────────────────────────────────
deq("a pinned path reads the one instance", mmapi_debug_resolve("par_monster#1679-5.hit_points"), 36);
// A pinned path names its instance whole, so a number after it is a variable
// of that instance, and Set takes it.
deq("Set at a pinned instance and a number is taken as a variable of that instance", __mmapi_debug_apply_set("par_monster#1679-5.1", 5).why, "");
deq("  and written there", sap[$ "1"], 5);
struct_remove(sap, "1");
deq("a pinned path reads its instance whatever name leads it", mmapi_debug_resolve("anything#1694-5.hit_points"), 5);
__mmapi_debug_apply_set("par_monster#1679-5.hit_points", 30);
deq("  and a value is set through it", sap.hit_points, 30);
test_instance_destroy(sap);
deq("with the first instance gone, its position reads the next one", mmapi_debug_resolve("par_monster.0.hit_points"), 5);
dcheck("  and its pinned path is unresolved", in_unresolved("par_monster#1679-5.hit_points"));
var reused = test_instance("obj_monster_bat", "par_monster", 1679, 6, { hit_points: 9 });
dcheck("  and stays so when the slot is used again", in_unresolved("par_monster#1679-5.hit_points"));
deq("the instance now in the slot has a label of its own", mmapi_debug_resolve("par_monster#1679-6.hit_points"), 9);
dcheck("a head with no label after the hash is unresolved", in_unresolved("par_monster#.hit_points"));

// A label that names no live instance is looked for again only after a wait.
debug.engine_frame = 1000;
dcheck("a label with no live instance is unresolved", in_unresolved("par_monster#2000-1.hit_points"));
var late = test_instance("obj_monster_bat", "par_monster", 2000, 1, { hit_points: 4 });
dcheck("  and is not looked for again at once", in_unresolved("par_monster#2000-1.hit_points"));
debug.engine_frame = 1000 + MMAPI_DEBUG_PIN_RETRY;
deq("  but is after the wait", mmapi_debug_resolve("par_monster#2000-1.hit_points"), 4);

// An id whose text holds no number gets a count in its place.
var plain = test_instance("obj_odd", "", 0, 0, { x: 2 });
plain.id = "a handle";
deq("an id with no number in it is labeled by a count", __mmapi_debug_instance_label(plain), "p1");
deq("  the same one each time", __mmapi_debug_instance_label(plain), "p1");
deq("  and the count finds the instance", mmapi_debug_resolve("obj_odd#p1.x"), 2);

// ── an instance's variables ────────────────────────────────────────────────
// The engine cannot list them, so the names the installer left are tried on the
// instance. The stand-in's instances are structs, which the agent lists as
// structs, so the trying is called here by itself.
deq("with no list installed there are no names to try", array_length(__mmapi_debug_instance_names()), 0);
__mmapi_debug_instance_cache().names = undefined;
global.__mmapi_instance_names = ["absent_name,hit_points,hop", "zap", ""];
var known = __mmapi_debug_instance_names();
deq("the names are split from their joined strings", array_length(known), 4);
deq("  in the order they were written", known[1], "hit_points");
deq("  a string that holds one name included", known[3], "zap");
mite.zap = 7;
mite.hop = function() { return 1; };
var held = __mmapi_debug_instance_keys(mite);
deq("the names an instance holds a value under are its variables", array_length(held), 3);
deq("  the variables first, in name order", held[0], "hit_points");
deq("  then the next", held[1], "zap");
deq("  and the methods after them", held[2], "hop");
deq("an instance that is gone has none", array_length(__mmapi_debug_instance_keys(sap)), 0);
deq("a struct is not taken for an instance", __mmapi_debug_is_instance(mite), false);
deq("  nor a number", __mmapi_debug_is_instance(5), false);

// ── what the window lists ──────────────────────────────────────────────────
function in_group(groups, name) {
    for (var i = 0; i < array_length(groups); i++) {
        if (groups[i].name == name) { return groups[i]; }
    }
    return undefined;
}
// A parent has no instance of its own, so the walk over the live instances
// never names it. It is listed because the list the installer left names it.
deq("with no list of parents installed there are none to name", array_length(__mmapi_debug_parent_names()), 0);
dcheck("  and no parent is listed", in_group(__mmapi_debug_live_objects(), "par_monster") == undefined);
deq("  while a path through one still reads", mmapi_debug_resolve("par_monster.hit_points"), 5);
global.__mmapi_object_parents = ["par_NPC", "par_animal", "par_crafting_table", "par_light", "par_monster"];
var groups = __mmapi_debug_live_objects();
dcheck("the live objects are in name order", groups[0].name == "Game" && groups[1].name == "obj_ari");
deq("an object is listed with its count", in_group(groups, "obj_monster_bat").count, 2);
deq("a parent in the list is listed with the instances of the objects under it", in_group(groups, "par_monster").count, 3);
deq("  and so is the other", in_group(groups, "par_NPC").count, 1);
test_instance_destroy(juniper);
dcheck("a parent with no instance is left out", in_group(__mmapi_debug_live_objects(), "par_NPC") == undefined);
deq("an object's instances come in the order positions count them", array_length(__mmapi_debug_instances_of("par_monster")), 3);
dcheck("  the first of them first", __mmapi_debug_instances_of("par_monster")[0] == mite);
deq("the count of all live instances", __mmapi_debug_live_count(), array_length(global.__test_instances));
deq("an instance's object is named", __mmapi_debug_instance_name(mite), "obj_monster_mite");
deq("a live instance reads as alive", __mmapi_debug_instance_alive(mite), true);
deq("  and a destroyed one does not", __mmapi_debug_instance_alive(sap), false);
dcheck("the agent's state holds none of this", string_pos("1694", __mmapi_debug_safe_json(debug)) == 0);

// ── parents ────────────────────────────────────────────────────────────────
test_object("par_animal");
test_object("par_crafting_table");
test_object("par_light");
deq("the parents are the ones the installer left", array_length(__mmapi_debug_parent_names()), 5);
dcheck("a parent with no instance is unresolved", in_unresolved("par_animal.x"));
dcheck("  and is not listed", in_group(__mmapi_debug_live_objects(), "par_animal") == undefined);
var hen = test_instance("obj_player_animal", "par_animal", 2100, 1, { x: 12 });
var forge = test_instance("obj_forge_menu", "par_crafting_table", 2101, 1, { x: 40 });
deq("a path through a parent reads an instance of an object under it", mmapi_debug_resolve("par_animal.x"), 12);
deq("  by position too", mmapi_debug_resolve("par_crafting_table.0.x"), 40);
deq("  and pinned", mmapi_debug_resolve("par_animal#2100-1.x"), 12);
deq("  while the object's own name still reads it", mmapi_debug_resolve("obj_player_animal.x"), 12);
groups = __mmapi_debug_live_objects();
deq("a parent that gained an instance is listed with its count", in_group(groups, "par_animal").count, 1);
deq("  beside the object itself", in_group(groups, "obj_player_animal").count, 1);
dcheck("  and a parent that still has none is not", in_group(groups, "par_light") == undefined);

// A parent the list lacks is still an object a path can name.
var guest = test_instance("obj_cameo_guest", "obj_cameo", 2102, 1, { x: 7 });
deq("a parent the list lacks is read by a path all the same", mmapi_debug_resolve("obj_cameo.x"), 7);
dcheck("  and is not listed", in_group(__mmapi_debug_live_objects(), "obj_cameo") == undefined);
