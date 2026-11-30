// The window's fields and the engine's one text slot. The engine tells no node
// that another one took the slot, so a node's own flag can outlive its hold on
// it. The window goes by the slot. A field is focused only while the slot is
// its own, a field whose slot was taken is dropped, and a node that holds the
// slot is told to let go before a field takes it. So an Enter typed into the
// game's console does not run a field's action, and an Enter typed into a
// field does not run the console's line. The console gets the slot back on the
// frame after a field lets go, since a field lets go on its own Enter.

mmapi_debug_set_enabled(true);
var debug = __mmapi_debug_state();
var ws = __mmapi_window_state();

// A text node as the engine has one. Taking input writes the slot and the
// node's own flag, and tells no other node.
function wf_node(text) {
    return {
        text: text,
        takes_input: false,
        set_takes_input: function(flag) {
            global.__anchor[$ "text_input_node"] = flag ? self : undefined;
            self.takes_input = flag;
            return self;
        },
        get_takes_input: function() { return self.takes_input; },
        get_text: function() { return self.text; },
    };
}
function wf_slot() { return global.__anchor[$ "text_input_node"]; }

// Enter, as the engine reports a key that was pressed this frame.
global.vk_enter = 13;
global.__wf_pressed = -1;
function keyboard_check_pressed(vk) { return vk == global.__wf_pressed; }

var wf_path = wf_node("");
var wf_hook = wf_node("wf.hook");
var wf_console = wf_node("");
// The game's console, on screen, with the node above as its input line.
global.__wf_console_shown = true;
global.__bugger = { cli: { canvas: { get_enabled: function() { return global.__wf_console_shown; } }, cli_input: wf_console } };
// The key the window's update reads when the game's own binding cannot be.
global.vk_escape = 27;
ws.menu = {
    focus_node: undefined,
    controls: { watch_path: wf_path, stack_hook: wf_hook },
    plates: {},
    placeholders: {},
    ghost_text: {},
    clip_w: {},
};

// -- a field takes the slot ----------------------------------------------------
__mmapi_window_focus("stack_hook");
dcheck("a tapped field takes the slot", wf_slot() == wf_hook && wf_hook.takes_input == true);
deq("  and is the focused one", __mmapi_window_holds_slot(wf_hook), true);
__mmapi_window_focus("watch_path");
dcheck("a tap on another field moves the slot to it", wf_slot() == wf_path && wf_path.takes_input == true);
deq("  and the first drops its flag", wf_hook.takes_input, false);
global.__wf_console_shown = false;
__mmapi_window_blur();
dcheck("a blur with no console on screen empties the slot", wf_slot() == undefined && wf_path.takes_input == false);
global.__wf_console_shown = true;

// -- the console opens over a focused field -------------------------------------
__mmapi_window_focus("stack_hook");
wf_console.set_takes_input(true);
deq("the engine leaves the field's own flag up when another node takes the slot", wf_hook.takes_input, true);
deq("  and the field is no longer the focused one", __mmapi_window_holds_slot(wf_hook), false);
global.__wf_pressed = 13;
debug.hook_breakpoints = [];
__mmapi_window_control_think("stack_hook");
deq("  so an Enter typed into the console does not run the field's action", array_length(debug.hook_breakpoints), 0);
__mmapi_window_think();
deq("the window's next update drops the field", wf_hook.takes_input, false);
dcheck("  and forgets it", ws.menu.focus_node == undefined);
dcheck("  and leaves the slot with the console", wf_slot() == wf_console && wf_console.takes_input == true);
__mmapi_window_control_think("stack_hook");
deq("  and Enter still runs nothing of the window's", array_length(debug.hook_breakpoints), 0);
global.__wf_pressed = -1;

// -- a field is tapped with the console open -------------------------------------
__mmapi_window_focus("stack_hook");
dcheck("a tap on a field takes the slot from the console", wf_slot() == wf_hook);
deq("  and tells the console to let go, so it reads no Enter", wf_console.takes_input, false);
global.__wf_pressed = 13;
__mmapi_window_control_think("stack_hook");
deq("an Enter in the focused field runs its action", array_length(debug.hook_breakpoints), 1);
deq("  which is the field's own", debug.hook_breakpoints[0].hook, "wf.hook");
// The action lets the field go. The console is on screen, with a line of its
// own that was typed and not sent, and it reads Enter by its own flag. So it
// is not handed the slot on the frame of that Enter.
deq("the action lets the field go", wf_hook.takes_input, false);
deq("  and the console is not handed the slot on the frame of that Enter", wf_console.takes_input, false);
dcheck("  which leaves the slot empty for the frame", wf_slot() == undefined);
deq("  with the slot owed to the console", ws.console_due, true);
global.__wf_pressed = -1;
debug.hook_breakpoints = [];
debug.resume_request = false;

// -- the console gets the slot back on the next frame ----------------------------
// The console takes typed text for as long as it is on screen. The window's
// tick runs first in the next frame and hands it the slot.
global.__anchor[$ "__mmapi_window"] = true;
mmapi_window_tick();
dcheck("the window's tick on the next frame gives the slot to the console that is on screen", wf_slot() == wf_console && wf_console.takes_input == true);
deq("  and owes it nothing more", ws.console_due, false);
// A field that took the slot in the meantime keeps it.
__mmapi_window_focus("stack_hook");
__mmapi_window_blur();
__mmapi_window_focus("watch_path");
mmapi_window_tick();
dcheck("a field tapped before the tick keeps the slot", wf_slot() == wf_path && wf_console.takes_input == false);
__mmapi_window_blur();
// A console that is hidden by then is given nothing.
global.__wf_console_shown = false;
mmapi_window_tick();
dcheck("a console that is hidden by the next frame is given nothing", wf_slot() == undefined && wf_console.takes_input == false);
global.__wf_console_shown = true;
__mmapi_window_focus("stack_hook");
__mmapi_window_blur();
mmapi_window_tick();
deq("a blur of the focused field drops the field", wf_hook.takes_input, false);
dcheck("  and the console that is on screen has the slot from the next frame", wf_slot() == wf_console && wf_console.takes_input == true);
// The frame between the two has no node in the slot. The field's letting go
// is carried to the next poll of the hotkeys, so a key typed in that frame is
// still text.
global.__mmapi_hotkey_typing_carried = false;
__mmapi_window_focus("stack_hook");
__mmapi_window_blur();
deq("a field that lets go of the slot carries its typing to the next poll of the hotkeys", global.__mmapi_hotkey_typing_carried, true);
mmapi_window_tick();
global.__mmapi_hotkey_typing_carried = false;
// With no console on screen nothing takes the slot next, so nothing is
// carried and a hotkey works on the very next frame.
global.__wf_console_shown = false;
__mmapi_window_focus("stack_hook");
__mmapi_window_blur();
deq("with no console on screen a field that lets go carries nothing", global.__mmapi_hotkey_typing_carried, false);
mmapi_window_tick();
global.__wf_console_shown = true;
__mmapi_window_focus("stack_hook");
__mmapi_window_blur();
mmapi_window_tick();
global.__mmapi_hotkey_typing_carried = false;

// A console whose own flag is up without the slot is told to let go as well.
global.__anchor[$ "text_input_node"] = undefined;
__mmapi_window_focus("stack_hook");
deq("a tap on a field drops a console flag that is up without the slot", wf_console.takes_input, false);
dcheck("  and the field has the slot", wf_slot() == wf_hook);

// The console is hidden while the field holds the slot, which empties the slot.
global.__wf_console_shown = false;
global.__anchor[$ "text_input_node"] = undefined;
__mmapi_window_think();
deq("a field whose slot was emptied is dropped by the window's next update", wf_hook.takes_input, false);
dcheck("  and the slot stays empty, since no console is on screen", wf_slot() == undefined && wf_console.takes_input == false);
global.__wf_console_shown = true;

// -- the window lets go of a field whose slot was taken ---------------------------
// The engine's release empties the slot, so the slot is given back to the node
// that holds it.
__mmapi_window_focus("stack_hook");
wf_console.set_takes_input(true);
__mmapi_window_blur();
deq("a blur of a field whose slot the console took drops the field", wf_hook.takes_input, false);
dcheck("  and the console keeps the slot", wf_slot() == wf_console && wf_console.takes_input == true);
wf_console.set_takes_input(false);

// -- closing the window ---------------------------------------------------------
global.__wf_console_shown = false;
__mmapi_window_focus("watch_path");
__mmapi_window_closed();
dcheck("closing the window empties a slot its field held", wf_slot() == undefined && wf_path.takes_input == false);
deq("  and the window reads as closed", mmapi_debug_window_is_open(), false);
global.__wf_console_shown = true;
ws.menu = {
    focus_node: undefined,
    controls: { watch_path: wf_path, stack_hook: wf_hook },
    plates: {},
    placeholders: {},
    ghost_text: {},
    clip_w: {},
};
__mmapi_window_focus("watch_path");
wf_console.set_takes_input(true);
__mmapi_window_closed();
deq("closing the window with the console over a field drops the field", wf_path.takes_input, false);
dcheck("  and leaves the slot with the console", wf_slot() == wf_console && wf_console.takes_input == true);
wf_console.set_takes_input(false);
ws.menu = undefined;

// -- the agent switched off while the console is owed the slot -------------------
// The window's tick settles what a field owed with the agent off as well.
ws.console_due = true;
global.__anchor[$ "text_input_node"] = undefined;
mmapi_debug_set_enabled(false);
mmapi_window_tick();
dcheck("with the agent off the window's tick still gives the console the slot it was owed", wf_slot() == wf_console && wf_console.takes_input == true);
deq("  and owes it nothing more", ws.console_due, false);
mmapi_debug_set_enabled(true);
wf_console.set_takes_input(false);
global.__bugger = undefined;
