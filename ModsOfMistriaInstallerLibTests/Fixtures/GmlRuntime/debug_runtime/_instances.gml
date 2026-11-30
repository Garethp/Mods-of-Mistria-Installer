// A stand-in for the engine's objects and live instances, so the agent's
// instance paths can be tested off-engine. An object is its own name here,
// which is what the stand-ins for object and object_get_name give back. A name
// is an object once test_object declares it, or once an instance is made of it
// or under it. An instance is a struct that carries its object, its parent, and
// an id whose text is shaped like the engine's. In the game an instance is a
// handle and its id is that same handle. The agent reads the id's text the
// same way here. What it reads of an instance's variables is another matter.
// A struct says which fields it has, and an instance does not, so a variable
// an instance lacks reads as undefined in the game and as not found here. The
// bodies pin nothing about a variable that is missing. This chunk goes ahead of the prelude and
// after the console stand-in. In the game an object's name is a macro and no
// global carries it, so the global the console stand-in keeps for obj_ari is
// emptied here.

global.obj_ari = undefined;
global.__test_objects = {};
global.__test_instances = [];

function test_object(name) {
    global.__test_objects[$ name] = true;
    return name;
}

function object(name) {
    if (global.__test_objects[$ name] == true) { return name; }
    return undefined;
}

function test_instance(obj, parent, slot, generation, fields) {
    test_object(obj);
    if (parent != "") { test_object(parent); }
    fields.object_index = obj;
    fields.__test_parent = parent;
    fields.__test_alive = true;
    fields.id = "instance InstanceId(Id { index: " + string(slot) + ", generation: " + string(generation) + " })";
    array_push(global.__test_instances, fields);
    return fields;
}

function test_instance_destroy(inst) {
    inst.__test_alive = false;
    var kept = [];
    for (var i = 0; i < array_length(global.__test_instances); i++) {
        if (global.__test_instances[i] != inst) { array_push(kept, global.__test_instances[i]); }
    }
    global.__test_instances = kept;
}

function test_instance_matches(inst, obj) {
    return inst.object_index == obj || inst.__test_parent == obj;
}

function instance_get_all() {
    var out = [];
    for (var i = 0; i < array_length(global.__test_instances); i++) { array_push(out, global.__test_instances[i]); }
    return out;
}

function instance_number(obj) {
    var count = 0;
    for (var i = 0; i < array_length(global.__test_instances); i++) {
        if (test_instance_matches(global.__test_instances[i], obj)) { count += 1; }
    }
    return count;
}

function instance_find(obj, position) {
    var seen = 0;
    for (var i = 0; i < array_length(global.__test_instances); i++) {
        if (test_instance_matches(global.__test_instances[i], obj)) {
            if (seen == position) { return global.__test_instances[i]; }
            seen += 1;
        }
    }
    return undefined;
}

function object_get_name(obj) { return obj; }
function instance_is_alive(inst) { return inst.__test_alive == true; }
