// A single-part binding registered through the binding API is a bare bind for
// the precedence rule. It stays quiet on a frame when a multi-part chord on the
// same trigger fires, it fires alone when no chord matches, the order the two
// were registered in makes no difference, and a chord on another key leaves it
// alone.

var bare = mmapi_hotkey_binding_from_name("F7");
var chord = mmapi_hotkey_binding_from_name("SHIFT+F7");
dcheck("the names resolve to bindings", is_struct(bare) && is_struct(chord));

mmapi_hotkey_register_binding(bare, test_fire_bare, { mod_name: "bare_mod" });
mmapi_hotkey_register_binding(chord, test_fire_chord, { mod_name: "chord_mod" });

test_keys(["SHIFT"], ["F7"]);
mmapi_hotkeys_poll();
deq("SHIFT held with F7 pressed fires the chord alone", test_fired_text(), "chord");

test_keys([], ["F7"]);
mmapi_hotkeys_poll();
deq("F7 alone fires the bare binding alone", test_fired_text(), "bare");

test_keys(["SHIFT"], []);
mmapi_hotkeys_poll();
deq("SHIFT held with no press fires nothing", test_fired_text(), "");

// The other registration order, on a fresh registry.
global.__mmapi_binding_hotkeys = [];
mmapi_hotkey_register_binding(chord, test_fire_chord, { mod_name: "chord_mod" });
mmapi_hotkey_register_binding(bare, test_fire_bare, { mod_name: "bare_mod" });
test_keys(["SHIFT"], ["F7"]);
mmapi_hotkeys_poll();
deq("registered the other way round, the chord still fires alone", test_fired_text(), "chord");
test_keys([], ["F7"]);
mmapi_hotkeys_poll();
deq("  and the bare binding still fires alone", test_fired_text(), "bare");

// A chord on another trigger consumes only its own key. The registry holds the
// bare binding and that chord alone, so nothing else could quiet the bare one.
global.__mmapi_binding_hotkeys = [];
var elsewhere = mmapi_hotkey_binding_from_name("SHIFT+F5");
mmapi_hotkey_register_binding(bare, test_fire_bare, { mod_name: "bare_mod" });
mmapi_hotkey_register_binding(elsewhere, test_fire_other, { mod_name: "third_mod" });
test_keys(["SHIFT"], ["F5", "F7"]);
mmapi_hotkeys_poll();
deq("a chord on another key leaves the bare binding to fire", test_fired_text(), "other,bare");

// The overlap advisory is for two different mods. A mod that binds a key and a
// chord over it chose the pair itself, so it gets no line.
function cp_advisories(mod_name) {
    var lines = mmapi_log_buffer_lines(mod_name);
    var count = 0;
    for (var i = 0; i < array_length(lines); i++) {
        if (string_pos("share a trigger", lines[i]) > 0) { count += 1; }
    }
    return count;
}
mmapi_log_set_sinks(false, true);
global.__mmapi_binding_hotkeys = [];
mmapi_hotkey_register_binding(bare, test_fire_bare, { mod_name: "one_mod" });
mmapi_hotkey_register_binding(chord, test_fire_chord, { mod_name: "one_mod" });
deq("one mod's own key and chord log no advisory", cp_advisories("one_mod"), 0);
global.__mmapi_binding_hotkeys = [];
mmapi_hotkey_register_binding(bare, test_fire_bare, { mod_name: "first_mod" });
mmapi_hotkey_register_binding(chord, test_fire_chord, { mod_name: "second_mod" });
deq("two mods on one trigger log the advisory to the later one", cp_advisories("second_mod"), 1);
mmapi_log_set_sinks(false, false);
