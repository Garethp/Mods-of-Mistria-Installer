// Stand-ins for the keyboard the hotkey poll reads. Keys are held or pressed by
// hotkey name through test_keys, the two engine reads consult those lists, no
// gamepad is ever connected, and the key codes the names resolve to are
// globals, since a bare name the probe VM cannot resolve throws. The fired list
// records which callback ran, in order. This chunk goes ahead of the prelude.

global.__test_keys = { down: [], pressed: [] };
global.__test_fired = [];

global.vk_shift = 16;
global.vk_control = 17;
global.vk_f5 = 116;
global.vk_f7 = 118;

function test_key_listed(list, code) {
    for (var i = 0; i < array_length(list); i++) {
        if (list[i] == code) { return true; }
    }
    return false;
}

function keyboard_check(code) { return test_key_listed(global.__test_keys.down, code); }
function keyboard_check_pressed(code) { return test_key_listed(global.__test_keys.pressed, code); }
function gamepad_is_connected(device) { return false; }

// The keys held and the keys on their press edge this frame, by hotkey name. A
// pressed key is also held.
function test_keys(held_names, pressed_names) {
    global.__test_keys.down = [];
    global.__test_keys.pressed = [];
    for (var i = 0; i < array_length(held_names); i++) {
        array_push(global.__test_keys.down, mmapi_hotkey_vk_from_name(held_names[i]));
    }
    for (var j = 0; j < array_length(pressed_names); j++) {
        var code = mmapi_hotkey_vk_from_name(pressed_names[j]);
        array_push(global.__test_keys.down, code);
        array_push(global.__test_keys.pressed, code);
    }
}

// The callbacks that fired since the last call, joined with commas, then cleared.
function test_fired_text() {
    var out = "";
    for (var i = 0; i < array_length(global.__test_fired); i++) {
        if (i > 0) { out += ","; }
        out += global.__test_fired[i];
    }
    global.__test_fired = [];
    return out;
}

function test_fire_bare() { array_push(global.__test_fired, "bare"); }
function test_fire_chord() { array_push(global.__test_fired, "chord"); }
function test_fire_other() { array_push(global.__test_fired, "other"); }
