// Every place mmapi calls into mod-supplied code must isolate a failure.
//
// dispatch_isolation.gml covers the four hook dispatchers. mmapi calls mod code
// from two more places:
//
//   mmapi_run_installs()  the installer loop, driven by the Game.gml seam every
//                         frame. One mod's throwing installer must not stop the
//                         mods after it in the list from ever registering.
//   mmapi_hotkeys_poll()  per-frame key polling, the same shape.

// keyboard_check_pressed is a game-only name. Stub it as a settable global so a
// test can "press" a key. It is the only engine name this body needs.
global.__test_pressed_vk = -1;
function keyboard_check_pressed(vk) { return vk == global.__test_pressed_vk; }

global.mci_log = "";

// The file sink fills the per-mod buffer, which is where a failure's line is
// read back from. Nothing is written off the engine.
mmapi_log_set_sinks(false, true);

// How many of a mod's buffered lines hold both texts.
function mci_lines_with(mod_name, first, second) {
    var lines = mmapi_log_buffer_lines(mod_name);
    var found = 0;
    for (var i = 0; i < array_length(lines); i++) {
        if (string_pos(first, lines[i]) > 0 && string_pos(second, lines[i]) > 0) { found += 1; }
    }
    return found;
}

function mci_install_boom()  { throw "installer exploded"; }
function mci_install_a()     { global.mci_log += "a"; }
function mci_install_b()     { global.mci_log += "b"; }
// The line a function was called from, as a call stack gives it.
function mci_called_from() { return __mmapi_debug_stack_rows(debug_get_callstack(), "")[1].line; }
function mci_hotkey_boom()   { global.mci_boom_line = mci_called_from(); throw "hotkey exploded"; }
function mci_hotkey_ok()     { global.mci_log += "k"; }

// ── Installs: a throwing installer is isolated, the rest still install ──────
// The thrower is registered first, so the ones behind it can only run if the
// throw was contained.
__mmapi_register_as(mci_install_boom, "bad_mod");
__mmapi_register_as(mci_install_a, "good_mod");
__mmapi_register_as(mci_install_b, "other_mod");

mmapi_run_installs();
dcheck("a throwing installer did not propagate out of mmapi_run_installs", true);
deq("  and every installer behind it still ran", global.mci_log, "ab");

// Installers re-run every frame, so the isolation has to hold on the next pass
// too: a thrower must not poison the loop permanently.
global.mci_log = "";
mmapi_run_installs();
deq("the next frame's install pass is unaffected", global.mci_log, "ab");
deq("the installer's failure is logged once for the two passes, as an error",
    mci_lines_with("bad_mod", "[ERROR] mmapi installer from bad_mod failed", "installer exploded"), 1);
var mci_kinds = __mmapi_failure_counts();
var mci_installs_seen = mci_kinds[$ "installer"];
dcheck("  and counted, once for each pass at the least", mci_installs_seen >= 2);
// The framework's own ticks are in the list too, and off the engine some of
// them throw. So the thrower is counted by running it with nothing beside it.
var mci_all_installs = global.__mmapi_installs;
global.__mmapi_installs = [{ fn: mci_install_boom, mod_name: "bad_mod" }];
mmapi_run_installs();
global.__mmapi_installs = mci_all_installs;
deq("a throwing installer is one installer failure", mci_kinds[$ "installer"], mci_installs_seen + 1);
mci_installs_seen = mci_kinds[$ "installer"];
deq("the first install pass wrote the framework's opening line, once",
    mci_lines_with("mmapi", "[INFO ] MMAPI starting.", "starting"), 1);

// ── Hotkeys: a throwing callback is isolated ────────────────────────────────
global.mci_log = "";
mmapi_hotkey_register(112, mci_hotkey_boom, { mod_name: "bad_mod" });   // F1
mmapi_hotkey_register(113, mci_hotkey_ok, { mod_name: "good_mod" });    // F2

global.__test_pressed_vk = 112;      // press the throwing one
mmapi_hotkeys_poll();
dcheck("a throwing hotkey callback did not propagate out of the poll", true);
deq("  and it did not run the other key's callback", global.mci_log, "");

global.__test_pressed_vk = 113;      // press the good one
mmapi_hotkeys_poll();
deq("the other hotkey still fires after the thrower", global.mci_log, "k");
deq("the hotkey's failure is logged as an error",
    mci_lines_with("bad_mod", "[ERROR] mmapi hotkey ", "hotkey exploded"), 1);

// Nothing pressed: no callback runs, and the poll is a no-op.
global.mci_log = "";
global.__test_pressed_vk = -1;
mmapi_hotkeys_poll();
deq("no key pressed means no callback", global.mci_log, "");

// ── Gamepad hotkeys: same isolation contract on the pad leg of the poll ─────
// Stub the two gamepad names the pad leg needs, mirroring keyboard_check_pressed:
// one connected pad at slot 0, presses driven by a settable global. GAMEPADS_COUNT
// stays unbound here, so this also exercises the poll's slot-cap fallback.
global.__test_pressed_pad = -1;
function gamepad_is_connected(device) { return device == 0; }
function gamepad_button_check_pressed(device, button) {
    return device == 0 && button == global.__test_pressed_pad;
}

function mci_pad_boom() { throw "pad hotkey exploded"; }
function mci_pad_ok()   { global.mci_log += "p"; }

// Raw codes stand in for gp_* constants (live-engine bindings this VM lacks),
// exactly as 112/113 stand in for vk_f1/vk_f2 above.
mmapi_hotkey_register_pad(32769, mci_pad_boom, { mod_name: "bad_mod" });
mmapi_hotkey_register_pad(32770, mci_pad_ok, { mod_name: "good_mod" });

global.mci_log = "";
global.__test_pressed_pad = 32769;   // press the throwing one
mmapi_hotkeys_poll();
dcheck("a throwing pad callback did not propagate out of the poll", true);
deq("  and it did not run the other pad button's callback", global.mci_log, "");

global.__test_pressed_pad = 32770;   // press the good one
mmapi_hotkeys_poll();
deq("the other pad hotkey still fires after the thrower", global.mci_log, "p");
deq("the pad hotkey's failure is logged as an error",
    mci_lines_with("bad_mod", "[ERROR] mmapi hotkey ", "pad hotkey exploded"), 1);

// Keyboard and pad registries are independent: a keyboard press must not fire
// pad callbacks, and vice versa.
global.mci_log = "";
global.__test_pressed_pad = -1;
global.__test_pressed_vk = 113;      // keyboard F2 only
mmapi_hotkeys_poll();
deq("a keyboard press fires only keyboard callbacks", global.mci_log, "k");

global.mci_log = "";
global.__test_pressed_vk = -1;
mmapi_hotkeys_poll();
deq("nothing pressed on either device means no callback", global.mci_log, "");

// ── Compound bindings: chord semantics + the suppression guarantee ──────────
// keyboard_check is the chord's LEVEL primitive; stub the down channel the way
// the press channel is stubbed above (the pad stubs already cover both).
global.__test_down_vk = -1;
function keyboard_check(vk) { return vk == global.__test_down_vk; }

function mci_chord_boom() { throw "chord exploded"; }
function mci_chord_ok()   { global.mci_log += "c"; }
function mci_bare_ok()    { global.mci_log += "b"; }

// Raw codes again: 16 stands in for vk_shift, 114 for vk_f3.
mmapi_hotkey_register(114, mci_bare_ok, { mod_name: "bare_mod" });
mmapi_hotkey_register_binding(
    { parts: [ { device: "kb", code: 16 }, { device: "kb", code: 114 } ] },
    mci_chord_ok, { mod_name: "chord_mod" });

// Trigger edge with the modifier UP: the chord does not match, the bare fires.
global.mci_log = "";
global.__test_pressed_vk = 114;
mmapi_hotkeys_poll();
deq("modifier up: bare fires, chord does not", global.mci_log, "b");

// Modifier DOWN + trigger edge: the chord fires and consumes - the bare stays quiet.
global.mci_log = "";
global.__test_down_vk = 16;
mmapi_hotkeys_poll();
deq("modifier down: chord fires and consumes the trigger", global.mci_log, "c");

// A throwing chord callback is isolated AND still consumes its trigger. The
// bare bind on 113 (mci_hotkey_ok, registered above) must stay quiet too.
mmapi_hotkey_register_binding(
    { parts: [ { device: "kb", code: 16 }, { device: "kb", code: 113 } ] },
    mci_chord_boom, { mod_name: "bad_mod" });
global.mci_log = "";
global.__test_pressed_vk = 113;
mmapi_hotkeys_poll();
dcheck("a throwing chord callback did not propagate out of the poll", true);
deq("  and it still consumed its trigger (the bare bind stayed quiet)", global.mci_log, "");
deq("the chord's failure is logged as an error",
    mci_lines_with("bad_mod", "[ERROR] mmapi hotkey ", "chord exploded"), 1);
deq("the key, the pad button, and the chord are three hotkey failures", mci_kinds[$ "hotkey"], 3);
deq("  and the installer's count has not moved", mci_kinds[$ "installer"], mci_installs_seen);

// Modifier released: the same press edge reaches the bare bind again.
global.__test_down_vk = -1;
global.mci_log = "";
mmapi_hotkeys_poll();
deq("modifier released: the bare bind fires again", global.mci_log, "k");

// With the debug agent's break on an error on, a throwing callback pauses the
// game, as an error of the hotkey kind, and the poll still contains it.
mmapi_debug_set_enabled(true);
var mci_agent = __mmapi_debug_state();
mci_agent.break_on_error = true;
global.mci_log = "";
global.__test_pressed_vk = 112;
mmapi_hotkeys_poll();
deq("with the break on an error on, a throwing hotkey callback pauses the agent", mci_agent.paused, true);
deq("  as an error of the hotkey kind", mci_agent.active_break.error_kind, "hotkey");
deq("  from the mod whose callback threw", mci_agent.active_break.mod_name, "bad_mod");
dcheck("  with the message", string_pos("hotkey exploded", mci_agent.active_break.message) > 0);
// The stack of the throw starts in the callback that threw, and the row under
// it is the framework's, which called it. The callback took its own line just
// ahead of its throw. The engine's line for a row can run a little ahead of
// the true one, so the first row is held to be no earlier than that line, and
// the framework's row, which is far up in the file, to be before it. The
// stack read at the catch, which stands in when an error carries none, starts
// in the framework.
var mci_stack = mci_agent.active_break.stack;
dcheck("  and the stack of the throw, the callback first with the framework's row under it",
    is_array(mci_stack) && array_length(mci_stack) >= 2 && mci_stack[0].line >= global.mci_boom_line && mci_stack[1].line < global.mci_boom_line);
global.__test_pressed_vk = 113;
mmapi_hotkeys_poll();
deq("a callback that works still runs with it on", global.mci_log, "k");

// A callback's self is its registration's entry, since the poll calls it as a
// field of that entry. That holds with the switch on as with it off, for a
// key, a pad button, and a chord, and it is never the struct whose code ran
// the poll.
global.mci_selves = [];
function mci_self_key()   { array_push(global.mci_selves, self); }
function mci_self_pad()   { array_push(global.mci_selves, self); }
function mci_self_chord() { array_push(global.mci_selves, self); }
mmapi_hotkey_register(115, mci_self_key, { mod_name: "good_mod" });
mmapi_hotkey_register_pad(32771, mci_self_pad, { mod_name: "good_mod" });
mmapi_hotkey_register_binding(
    { parts: [ { device: "kb", code: 17 }, { device: "kb", code: 116 } ] },
    mci_self_chord, { mod_name: "good_mod" });
var mci_site = {
    press_each: function() {
        global.__test_down_vk = -1;
        global.__test_pressed_pad = -1;
        global.__test_pressed_vk = 115;
        mmapi_hotkeys_poll();
        global.__test_pressed_vk = -1;
        global.__test_pressed_pad = 32771;
        mmapi_hotkeys_poll();
        global.__test_pressed_pad = -1;
        global.__test_down_vk = 17;
        global.__test_pressed_vk = 116;
        mmapi_hotkeys_poll();
        global.__test_down_vk = -1;
        global.__test_pressed_vk = -1;
    },
};
mci_agent.break_on_error = false;
mci_site.press_each();
mci_agent.break_on_error = true;
mci_site.press_each();
deq("a key, a pad button, and a chord each ran with the switch off and with it on", array_length(global.mci_selves), 6);
var mci_same_self = true;
var mci_site_seen = false;
for (var mci_s = 0; mci_s < 3; mci_s++) {
    if (global.mci_selves[mci_s] != global.mci_selves[mci_s + 3]) { mci_same_self = false; }
    if (global.mci_selves[mci_s] == mci_site || global.mci_selves[mci_s + 3] == mci_site) { mci_site_seen = true; }
}
dcheck("  each with the same self both times", mci_same_self);
dcheck("  which is never the struct whose code ran the poll", mci_site_seen == false);
global.__test_pressed_vk = -1;
mci_agent.break_on_error = false;
mci_agent.paused = false;
mci_agent.active_break = undefined;
mmapi_debug_set_enabled(false);
