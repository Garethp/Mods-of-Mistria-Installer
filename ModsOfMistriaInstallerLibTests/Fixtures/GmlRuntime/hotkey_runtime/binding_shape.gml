// What mmapi_hotkey_register_binding takes. A binding is a struct whose parts
// each carry a device and a code, which is what mmapi_hotkey_binding_from_name
// makes. The poll reads both of every part on every frame, so anything else is
// turned away with a warning and is never polled.

mmapi_log_set_sinks(false, true);

// How many of a mod's log lines turn a binding away.
function bs_refusals(mod_name) {
    var lines = mmapi_log_buffer_lines(mod_name);
    var found = 0;
    for (var i = 0; i < array_length(lines); i++) {
        if (string_pos("rejected: not a binding", lines[i]) > 0) { found += 1; }
    }
    return found;
}

function bs_good() { array_push(global.__test_fired, "good"); }
function bs_bad() { array_push(global.__test_fired, "bad"); }

mmapi_hotkey_register_binding({ parts: [{ code: 118 }] }, bs_bad, { mod_name: "bs_mod" });
deq("a binding whose part has no device is turned away with a warning", bs_refusals("bs_mod"), 1);
mmapi_hotkey_register_binding({ parts: [{ device: "kb" }] }, bs_bad, { mod_name: "bs_mod" });
deq("  and so is one whose part has no code", bs_refusals("bs_mod"), 2);
mmapi_hotkey_register_binding("F5", bs_bad, { mod_name: "bs_mod" });
deq("  and a name that was never resolved", bs_refusals("bs_mod"), 3);
deq("none of them is registered", array_length(global.__mmapi_binding_hotkeys), 0);

mmapi_hotkey_register_binding(mmapi_hotkey_binding_from_name("F5"), bs_good, { mod_name: "bs_mod" });
deq("a binding from the resolver is taken", array_length(global.__mmapi_binding_hotkeys), 1);
test_keys([], ["F5", "F7"]);
mmapi_hotkeys_poll();
deq("  and it fires, with nothing fired for the ones turned away", test_fired_text(), "good");
mmapi_log_set_sinks(false, false);
