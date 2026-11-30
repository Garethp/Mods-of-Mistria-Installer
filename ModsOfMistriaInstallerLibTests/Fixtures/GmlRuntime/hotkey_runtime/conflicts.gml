// One key can be registered by its code, or as a binding of one part. The two
// are kept in separate lists and both fire on the press, so the second of them
// is warned the way a second registration in one list is. A chord on the key
// is another matter, which the overlap advisory covers.

mmapi_log_set_sinks(false, true);

// How many of a mod's log lines are a conflict warning that names the key.
function cf_conflicts(mod_name, key_name) {
    var lines = mmapi_log_buffer_lines(mod_name);
    var found = 0;
    for (var i = 0; i < array_length(lines); i++) {
        if (string_pos("mmapi hotkey conflict: " + key_name + " is registered by", lines[i]) > 0) { found += 1; }
    }
    return found;
}

function cf_first() { array_push(global.__test_fired, "first"); }
function cf_second() { array_push(global.__test_fired, "second"); }

// -- a key by its code, then as a binding of one part ----------------------------
mmapi_hotkey_register(mmapi_hotkey_vk_from_name("F5"), cf_first, { mod_name: "cf_code" });
deq("the first registration of a key is no conflict", cf_conflicts("cf_code", "F5"), 0);
mmapi_hotkey_register_binding(mmapi_hotkey_binding_from_name("F5"), cf_second, { mod_name: "cf_binding" });
deq("a binding of one part on a key that is registered by its code is warned", cf_conflicts("cf_binding", "F5"), 1);
test_keys([], ["F5"]);
mmapi_hotkeys_poll();
deq("  and both fire, as the warning says", test_fired_text(), "second,first");

// -- a binding of one part, then the key by its code -----------------------------
mmapi_hotkey_register_binding(mmapi_hotkey_binding_from_name("F7"), cf_first, { mod_name: "cf_binding" });
deq("the first registration of another key is no conflict", cf_conflicts("cf_binding", "F7"), 0);
mmapi_hotkey_register(mmapi_hotkey_vk_from_name("F7"), cf_second, { mod_name: "cf_code" });
deq("a key registered by its code where a binding of one part holds it is warned", cf_conflicts("cf_code", "F7"), 1);

// -- a chord is not the same key --------------------------------------------------
mmapi_hotkey_register(mmapi_hotkey_vk_from_name("G"), cf_first, { mod_name: "cf_code" });
mmapi_hotkey_register_binding(mmapi_hotkey_binding_from_name("SHIFT+G"), cf_second, { mod_name: "cf_binding" });
deq("a chord on a key that is registered by its code is no conflict", cf_conflicts("cf_binding", "G"), 0);

// -- a pad button the same way ----------------------------------------------------
// Raw codes stand in for the pad's buttons, which only the game names.
mmapi_hotkey_register_pad(32769, cf_first, { mod_name: "cf_code" });
mmapi_hotkey_register_binding({ parts: [ { device: "pad", code: 32769 } ] }, cf_second, { mod_name: "cf_pad_binding" });
deq("a binding of one part on a pad button that is registered by its code is warned", cf_conflicts("cf_pad_binding", "pad button 32769"), 1);
mmapi_hotkey_register_binding({ parts: [ { device: "pad", code: 32770 } ] }, cf_first, { mod_name: "cf_pad_binding" });
mmapi_hotkey_register_pad(32770, cf_second, { mod_name: "cf_pad_code" });
deq("  and so is the button by its code where a binding holds it", cf_conflicts("cf_pad_code", "pad button 32770"), 1);
test_keys([], []);
mmapi_log_set_sinks(false, false);
