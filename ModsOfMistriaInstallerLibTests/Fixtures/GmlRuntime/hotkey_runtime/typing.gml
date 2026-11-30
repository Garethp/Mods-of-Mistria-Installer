// A hotkey and a text field. While a text field has the keyboard, a key that
// can type is text and not a hotkey. A hotkey on a letter or a digit, alone or
// as a chord's trigger, stays quiet until the field lets go, and so does one
// on a key the vocabulary does not name. The keys the vocabulary names that
// type nothing go on working, which are the function keys, the navigation
// keys, SHIFT, and CONTROL.

function ty_letter() { array_push(global.__test_fired, "letter"); }
function ty_digit() { array_push(global.__test_fired, "digit"); }
function ty_function_key() { array_push(global.__test_fired, "function key"); }
function ty_letter_binding() { array_push(global.__test_fired, "letter binding"); }
function ty_letter_chord() { array_push(global.__test_fired, "letter chord"); }
function ty_function_chord() { array_push(global.__test_fired, "function chord"); }

mmapi_hotkey_register(mmapi_hotkey_vk_from_name("G"), ty_letter, { mod_name: "ty_mod" });
mmapi_hotkey_register(mmapi_hotkey_vk_from_name("5"), ty_digit, { mod_name: "ty_mod" });
mmapi_hotkey_register(mmapi_hotkey_vk_from_name("F5"), ty_function_key, { mod_name: "ty_mod" });
mmapi_hotkey_register_binding(mmapi_hotkey_binding_from_name("D"), ty_letter_binding, { mod_name: "ty_mod" });
mmapi_hotkey_register_binding(mmapi_hotkey_binding_from_name("SHIFT+K"), ty_letter_chord, { mod_name: "ty_mod" });
mmapi_hotkey_register_binding(mmapi_hotkey_binding_from_name("SHIFT+F7"), ty_function_chord, { mod_name: "ty_mod" });

// One frame for each key, so each callback's firing is read on its own.
function ty_press_each() {
    var out = "";
    var presses = [[[], ["G"]], [[], ["5"]], [[], ["F5"]], [[], ["D"]], [["SHIFT"], ["K"]], [["SHIFT"], ["F7"]]];
    for (var i = 0; i < array_length(presses); i++) {
        test_keys(presses[i][0], presses[i][1]);
        mmapi_hotkeys_poll();
        var fired = test_fired_text();
        if (fired != "") {
            if (out != "") { out += ","; }
            out += fired;
        }
    }
    test_keys([], []);
    return out;
}

// -- no field has the keyboard -------------------------------------------------
global.__anchor = { text_input_node: undefined };
deq("with no text field every hotkey fires on its key", ty_press_each(),
    "letter,digit,function key,letter binding,letter chord,function chord");

// -- a field has the keyboard --------------------------------------------------
global.__anchor.text_input_node = { takes_input: true };
deq("while a text field has the keyboard only the keys that type nothing fire", ty_press_each(),
    "function key,function chord");

// -- the field lets go -----------------------------------------------------------
global.__anchor.text_input_node = undefined;
deq("once the field lets go every hotkey fires again", ty_press_each(),
    "letter,digit,function key,letter binding,letter chord,function chord");

// -- a chord and a bare key on one letter ---------------------------------------
// The chord is quiet while the field types, and so is the bare binding on the
// same letter, since the letter is text.
function ty_bare_k() { array_push(global.__test_fired, "bare k"); }
mmapi_hotkey_register(mmapi_hotkey_vk_from_name("K"), ty_bare_k, { mod_name: "ty_mod" });
global.__anchor.text_input_node = { takes_input: true };
test_keys(["SHIFT"], ["K"]);
mmapi_hotkeys_poll();
deq("a capital typed into a field fires neither the chord nor the bare key", test_fired_text(), "");
global.__anchor.text_input_node = undefined;
mmapi_hotkeys_poll();
deq("  and with no field the chord fires alone", test_fired_text(), "letter chord");
test_keys([], []);

// -- which keys are held ------------------------------------------------------------
// A key is held unless the vocabulary names it as one that types nothing.
dcheck("the first and the last digit are held", __mmapi_hotkey_types_text(ord("0")) && __mmapi_hotkey_types_text(ord("9")));
dcheck("  and the first and the last letter", __mmapi_hotkey_types_text(ord("A")) && __mmapi_hotkey_types_text(ord("Z")));
deq("a function key is not", __mmapi_hotkey_types_text(mmapi_hotkey_vk_from_name("F5")), false);
deq("  nor SHIFT", __mmapi_hotkey_types_text(mmapi_hotkey_vk_from_name("SHIFT")), false);
deq("  nor CONTROL", __mmapi_hotkey_types_text(mmapi_hotkey_vk_from_name("CONTROL")), false);
deq("a key the vocabulary does not name is held, since it may type", __mmapi_hotkey_types_text(32), true);

function ty_space() { array_push(global.__test_fired, "space"); }
function ty_shift() { array_push(global.__test_fired, "shift"); }
function ty_held_letter() { array_push(global.__test_fired, "held letter chord"); }
function ty_digit_chord() { array_push(global.__test_fired, "digit chord"); }
mmapi_hotkey_register(32, ty_space, { mod_name: "ty_mod" });
mmapi_hotkey_register(mmapi_hotkey_vk_from_name("SHIFT"), ty_shift, { mod_name: "ty_mod" });
mmapi_hotkey_register_binding(mmapi_hotkey_binding_from_name("Q+F5"), ty_held_letter, { mod_name: "ty_mod" });
mmapi_hotkey_register_binding(mmapi_hotkey_binding_from_name("CONTROL+7"), ty_digit_chord, { mod_name: "ty_mod" });
global.__anchor = { text_input_node: { takes_input: true } };
global.__test_keys.down = [32];
global.__test_keys.pressed = [32];
mmapi_hotkeys_poll();
deq("a hotkey on the space bar, registered by its code, is quiet while a field has the keyboard", test_fired_text(), "");
test_keys([], ["SHIFT"]);
mmapi_hotkeys_poll();
deq("a hotkey on SHIFT alone still fires", test_fired_text(), "shift");
test_keys(["Q"], ["F5"]);
mmapi_hotkeys_poll();
deq("a chord whose held part is a letter and whose trigger is a function key still fires", test_fired_text(), "held letter chord");
test_keys(["CONTROL"], ["7"]);
mmapi_hotkeys_poll();
deq("a chord whose trigger is a digit is quiet", test_fired_text(), "");
global.__anchor.text_input_node = undefined;
global.__test_keys.down = [32];
global.__test_keys.pressed = [32];
mmapi_hotkeys_poll();
deq("with no field the space bar's hotkey fires", test_fired_text(), "space");
test_keys(["CONTROL"], ["7"]);
mmapi_hotkeys_poll();
deq("  and so does the chord on a digit", test_fired_text(), "digit chord");
test_keys([], []);

// -- the frame between two text fields ---------------------------------------------
// A field that lets go for another one to take the keyboard on the next frame
// leaves one poll with no field. That poll holds the same keys.
global.__anchor = { text_input_node: undefined };
__mmapi_hotkey_typing_carry();
test_keys([], ["G"]);
mmapi_hotkeys_poll();
deq("a letter pressed in the frame between two fields is still text", test_fired_text(), "");
mmapi_hotkeys_poll();
deq("  and the poll after that one is a plain one", test_fired_text(), "letter");
__mmapi_hotkey_typing_carry();
test_keys([], ["F5"]);
mmapi_hotkeys_poll();
deq("a key that types nothing fires in the frame between them", test_fired_text(), "function key");
test_keys([], []);

// -- no anchor at all --------------------------------------------------------------
global.__anchor = undefined;
test_keys([], ["G"]);
mmapi_hotkeys_poll();
deq("with no UI to ask, a hotkey fires", test_fired_text(), "letter");
test_keys([], []);
global.__anchor = {};
