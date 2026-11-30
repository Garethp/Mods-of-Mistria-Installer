// The bar's draw. Nothing is drawn while hidden. When shown, one backing lies
// across the top and one line of text sits on it. Emit, the state, the frame,
// and the failure count follow the agent, and a value that carries a meaning
// sits on a colored box. A long break condition is cut to the room the rest
// leaves. The bar steps aside for the debug window, for the hide-UI toggle
// under the launch flag, and for a disabled agent, and a draw that throws is
// not raised and hands the palette and the camera back. The kinds of failure
// take a shorter form when the full one has no room, and the bar is not drawn
// while the agent is not ticking.

mmapi_debug_set_enabled(true);
var debug = __mmapi_debug_state();
var bs = __mmapi_bar_state();
bs.key_name = "F7";
mmapi_bar_tick();
global.__mmapi_installer_version = "9.8.7";
var pal = __mmapi_window_pal();

// The drawn text as one line, in draw order.
function bd_line() {
    var line = "";
    var texts = global.__test_draw.texts;
    for (var i = 0; i < array_length(texts); i++) { line += texts[i].text; }
    return line;
}

// The box that sits under a drawn word, or undefined.
function bd_box_under(word) {
    var texts = global.__test_draw.texts;
    var boxes = global.__test_draw.boxes;
    for (var i = 0; i < array_length(texts); i++) {
        if (texts[i].text != word) { continue; }
        for (var b = 1; b < array_length(boxes); b++) {
            if (boxes[b].x == texts[i].x - 2 && boxes[b].w == string_length(word) * 6 + 4) { return boxes[b]; }
        }
    }
    return undefined;
}

// One frame, in which the agent ticks and then the bar is drawn.
function bd_draw() {
    test_draw_clear();
    __mmapi_debug_state().engine_frame += 1;
    mmapi_emit("ui.draw_gui", 3);
}

// The failures counted so far, set by kind.
function bd_failures(kinds) {
    global.__mmapi_errors = { total: 0, kinds: kinds, mods: {}, path_calls: 0 };
}

// A draw with no tick before it, as on the title screen.
function bd_draw_idle() {
    test_draw_clear();
    mmapi_emit("ui.draw_gui", 3);
}

// ── hidden ─────────────────────────────────────────────────────────────────
mmapi_debug_bar_set_visible(false);
bd_draw();
deq("a hidden bar draws no box", array_length(global.__test_draw.boxes), 0);
deq("  and no text", array_length(global.__test_draw.texts), 0);

// ── shown ──────────────────────────────────────────────────────────────────
mmapi_debug_bar_set_visible(true);
debug.paused = false;
debug.emit = false;
debug.client_emit = false;
debug.active_break = undefined;
debug.game_frame = 5080;
bd_draw();
var cameras = global.__test_draw.cameras;
var camera = cameras[0];
dcheck("the draw sets the anchor's camera space", camera != undefined && camera[2] == 640 && camera[3] == 360);
// The game draws its cursor and its final color pass after the hook, for the
// camera its own UI render leaves, so the bar hands that camera back.
deq("  and sets the camera twice", array_length(cameras), 2);
dcheck("  the second time back to the full output size", cameras[1][0] == 0 && cameras[1][1] == 0 && cameras[1][2] == 1920 && cameras[1][3] == 1080);
deq("  in the anchor's font", global.__test_draw.font, "test_font");
deq("  with its text drawn from the left", global.__test_draw.halign, 10);
deq("  and from the top", global.__test_draw.valign, 20);
var backing = global.__test_draw.boxes[0];
deq("the backing is on the pixel sprite", backing.sprite, "spr_pixel");
dcheck("  at the top left corner", backing.x == 0 && backing.y == 0);
deq("  across the whole width", backing.w, 640);
deq("  one line high with its padding", backing.h, 14);
deq("  in black", backing.color, 0);
deq("  and mostly opaque", backing.alpha, 0.8);
deq("the bar reads as one line", bd_line(), "MMAPI v9.8.7 | Emit=Off | State=Running | Frame=5080 | Errors=0");
var one_line = true;
for (var t = 0; t < array_length(global.__test_draw.texts); t++) {
    if (global.__test_draw.texts[t].y != 2) { one_line = false; }
    if (global.__test_draw.texts[t].color != 16777215) { one_line = false; }
}
dcheck("  every piece on the same line, in white", one_line);
deq("  starting at the bar's inset", global.__test_draw.texts[0].x, 4);
deq("two values carry a meaning, so two boxes join the backing", array_length(global.__test_draw.boxes), 3);
deq("  Off sits on red", bd_box_under("Off").color, pal.badge_red);
deq("  Running sits on green", bd_box_under("Running").color, pal.badge_green);
deq("  a box is as tall as the line and a little more", bd_box_under("Off").h, 12);
deq("  and sits inside the bar", bd_box_under("Off").y, 1);
dcheck("  a failure count of zero has no box", bd_box_under("0") == undefined);
dcheck("the text draws through the anchor's white-on-black palette", array_length(global.__test_draw.kinds) == 1 && global.__test_draw.kinds[0].index == 13);
deq("  bound from the generic font palette sprite", global.__test_draw.lut_texture, "spr_ui_generic_font_lut");
deq("  and released after the text", global.__test_draw.resets, 1);

// ── the line follows the agent ─────────────────────────────────────────────
debug.client_emit = true;
bd_draw();
dcheck("emit a client asked for reads On", string_pos("| Emit=On |", bd_line()) > 0);
deq("  on green", bd_box_under("On").color, pal.badge_green);
debug.client_emit = false;

debug.paused = true;
debug.game_frame = 5081;
bd_draw();
dcheck("a paused agent reads Paused, with the frame it stopped on", string_pos("State=Paused | Frame=5081", bd_line()) > 0);
deq("  on yellow", bd_box_under("Paused").color, pal.badge_yellow);

debug.active_break = { path: "global.__bd.x", op: ">=", value: 3 };
bd_draw();
dcheck("an agent stopped at a breakpoint reads BREAK with the condition", string_pos("State=BREAK global.__bd.x >= 3 | Frame=5081", bd_line()) > 0);
deq("  on red", bd_box_under("BREAK").color, pal.badge_red);
debug.active_break = { kind: "mmapi_debug_break", label: "wave_three" };
bd_draw();
dcheck("a break made from mod code reads its label", string_pos("State=BREAK wave_three | Frame=", bd_line()) > 0);
debug.active_break = { kind: "hook", hook: "game.clock_tick" };
bd_draw();
dcheck("a break on a hook reads the hook's name", string_pos("State=BREAK hook game.clock_tick | Frame=", bd_line()) > 0);
debug.active_break = { kind: "error", error_kind: "hook", mod_name: "warp_kit", hook: "items.use_guard" };
bd_draw();
dcheck("a break on an error reads the mod and the hook", string_pos("State=BREAK error in warp_kit on items.use_guard | Frame=", bd_line()) > 0);
debug.active_break = { kind: "error", error_kind: "installer", mod_name: "warp_kit" };
bd_draw();
dcheck("  or the kind of call, when it was no hook", string_pos("State=BREAK error in warp_kit installer | Frame=", bd_line()) > 0);

// ── failures ───────────────────────────────────────────────────────────────
// The number counts every kind of failure. The kinds are named after it only
// when it is above zero. One kind reads as its word, several read as a count
// and a word each, and a word is plural when its count is above one.
bd_failures({ hook: 1 });
bd_draw();
dcheck("one failure names its kind", string_pos("| Errors=1 (hook)", bd_line()) > 0);
deq("  with the number on red", bd_box_under("1").color, pal.badge_red);
dcheck("  and the kind on no box", bd_box_under(" (hook)") == undefined);
bd_failures({ hook: 3 });
bd_draw();
dcheck("several of one kind read as the plural", string_pos("| Errors=3 (hooks)", bd_line()) > 0);
bd_failures({ call: 1, hotkey: 1, hook: 2, command: 4 });
bd_draw();
dcheck("several kinds read as a count and a word each, in a fixed order",
    string_pos("| Errors=8 (2 hooks, 1 hotkey, 4 commands, 1 call)", bd_line()) > 0);
deq("  on red", bd_box_under("8").color, pal.badge_red);
bd_failures({ hook: 2, hotkey: 1, command: 4 });

// ── a long condition is cut ────────────────────────────────────────────────
var long_path = "global.__bd";
for (var p = 0; p < 30; p++) { long_path += ".a_long_part"; }
debug.active_break = { path: long_path, op: "==", value: 1 };
bd_draw();
var texts = global.__test_draw.texts;
var last = texts[array_length(texts) - 1];
dcheck("a condition too long for the bar is cut with two dots",
    string_pos(".. | Frame=5081 | Errors=7 (2 hooks, 1 hotkey, 4 commands)", bd_line()) > 0);
deq("  and the kinds of failure keep their room", last.text, " (2 hooks, 1 hotkey, 4 commands)");
dcheck("  inside the bar's width", last.x + string_length(last.text) * 6 <= 640 - 4);
debug.active_break = undefined;
debug.paused = false;

// ── kinds too long for the bar take their shorter form ─────────────────────
// The counts go and the words stay, which is the form one kind has anyway.
bd_failures({ hook: 2, installer: 2, hotkey: 2, command: 2 });
bd_draw();
texts = global.__test_draw.texts;
last = texts[array_length(texts) - 1];
dcheck("the number is whole", string_pos("| Errors=8", bd_line()) > 0);
deq("  and the kinds read without their counts", last.text, " (hooks, installers, hotkeys, commands)");
dcheck("  inside the bar's width", last.x + string_length(last.text) * 6 <= 640 - 4);

// ── and are cut when that does not fit either ──────────────────────────────
bd_failures({ hook: 111111, installer: 222222, hotkey: 333333, save: 444444, command: 555555, call: 666666 });
bd_draw();
texts = global.__test_draw.texts;
last = texts[array_length(texts) - 1];
dcheck("the number is whole", string_pos("| Errors=2333331", bd_line()) > 0);
dcheck("  and the shorter form is cut with two dots",
    string_pos(" (hooks, ", last.text) == 1 && string_copy(last.text, string_length(last.text) - 1, 2) == "..");
dcheck("  inside the bar's width", last.x + string_length(last.text) * 6 <= 640 - 4);
global.__mmapi_errors = undefined;

// ── the debug window ───────────────────────────────────────────────────────
__mmapi_window_state().menu = {};
bd_draw();
deq("the bar is not drawn while the debug window is open", array_length(global.__test_draw.texts), 0);
deq("  and the bar is still switched on", mmapi_debug_bar_visible(), true);
__mmapi_window_state().menu = undefined;
bd_draw();
dcheck("  and comes back when the window closes", array_length(global.__test_draw.texts) > 0);

// ── the hide-UI toggle under the launch flag ───────────────────────────────
// The toggle lives on the console, and the bodies before this one built none,
// so one is built here.
test_console_reset();
global.__bugger.hide_ui = true;
bd_draw();
deq("hide_ui under the flag draws nothing", array_length(global.__test_draw.texts), 0);
bs.flag = "off";
bd_draw();
dcheck("  and is ignored without the flag", array_length(global.__test_draw.texts) > 0);
global.__bugger.hide_ui = false;
bs.flag = "on";

// ── an agent that is not ticking hides the bar ─────────────────────────────
// The agent ticks only while a save is loaded, and the draw hook fires on the
// title screen too. A few draws with no tick between them are let through,
// and then the bar stops until the agent ticks again.
bd_draw();
bd_draw_idle();
bd_draw_idle();
bd_draw_idle();
dcheck("three draws with no tick are still drawn", array_length(global.__test_draw.texts) > 0);
bd_draw_idle();
deq("the fourth is not drawn", array_length(global.__test_draw.texts), 0);
bd_draw_idle();
deq("  nor any after it", array_length(global.__test_draw.texts), 0);
deq("the bar is still switched on", mmapi_debug_bar_visible(), true);
bd_draw();
dcheck("it is drawn again once the agent ticks", array_length(global.__test_draw.texts) > 0);

// ── a disabled agent hides the bar ─────────────────────────────────────────
mmapi_debug_set_enabled(false);
bd_draw();
deq("a disabled agent draws nothing", array_length(global.__test_draw.texts), 0);
mmapi_debug_set_enabled(true);

// ── a draw that throws hands back what it held ─────────────────────────────
global.__test_draw_throws = true;
bd_draw();
// The text threw with the bar's palette bound and its camera set. Both are
// handed back all the same, since the game draws more after the hook.
deq("a draw that throws has the palette it had bound released", global.__test_draw.resets, 1);
var thrown_cameras = global.__test_draw.cameras;
dcheck("  and the camera is put back to the full output size",
    array_length(thrown_cameras) == 2 && thrown_cameras[1][2] == 1920 && thrown_cameras[1][3] == 1080);
global.__test_draw_throws = false;
bd_draw();
dcheck("  and the next draw works", array_length(global.__test_draw.texts) > 0);
