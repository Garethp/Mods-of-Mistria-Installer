// MMAPI - A GML modding framework for Fields of Mistria
// Copyright (C) 2026 Anna Nomoly
//
// This file is part of MMAPI, distributed with the Mods of Mistria Installer.
// Licensed under the GNU General Public License v3.0 or later, WITH
// ADDITIONAL TERMS under GPLv3 section 7 (attribution preservation, no
// misrepresentation of origin, no trademark grant).
//
// See the LICENSE file in this directory for those additional terms.
// See LICENCE.txt at the repository root for the full GPL text.
//
// SPDX-License-Identifier: GPL-3.0-or-later

// mmapi_window.gml. An in-game window over the debug agent.
//
// The debug agent (mmapi_debug.gml) holds the watch list, the breakpoints, the
// function catalog, and the pause. The bar (mmapi_bar.gml) draws one line of
// status and takes no input. This module is the input surface. It is a window
// with five tabs. Watches adds, sets, and removes watched paths. Breaks adds,
// edits, toggles, and removes breakpoints, and holds the switch for a break on
// an error. Browse walks the game's globals and sets or watches a value, and
// lists the live instances of the game's objects. Call runs a registered
// function with arguments. Stack shows the call stack of the break the agent
// sits at, and runs the game on to a hook. The title band carries the agent's
// state with Pause or Resume and Step.
//
// Hosting. The window is one of the game's own popups, so the anchor mutes
// gameplay input under it, closes it on the Back key, and frees it on close and
// on a return to the title. A stock popup also pauses the world through its menu
// row, and the agent's step cannot run a world frame under that pause. The
// window therefore takes the popup's pause bit off when it opens. The world keeps
// running under the window, and the agent's Pause, Step, and Resume drive it.
//
// Look. Every box is the engine's pixel sprite with a color. A border is a
// pixel box with a fill box inset by one. Hover, lock, and selected looks are
// colors that a think sets from the node's own state. The engine's text shader
// looks each glyph up in a palette sprite and never tints its output, so a
// text role is a palette column and an alpha, and color reaches the window as
// a box behind or beside white text.
//
// Gates. Nothing registers until the agent is enabled (mmapi.json
// debug_enabled). Then, once per session, the tick reads `window_key` (a hotkey
// name, default "F8", or "off" for no hotkey) and registers the toggle
// under mod "mmapi". The window opens only in a world room. The console's
// `mmapi window on|off` and mmapi_debug_window_open() open and close it too.
//
// Every engine read and every node call is guarded. A build that throws logs a
// warning and leaves the game untouched.

#macro MMAPI_WINDOW_MOD "mmapi"
#macro MMAPI_WINDOW_DEFAULT_KEY "F8"
#macro MMAPI_WINDOW_W 600
#macro MMAPI_WINDOW_H 340
#macro MMAPI_WINDOW_FRAME_W 598
#macro MMAPI_WINDOW_FRAME_H 338
#macro MMAPI_WINDOW_HEAD_H 28
#macro MMAPI_WINDOW_BODY_Y 30
#macro MMAPI_WINDOW_BODY_H 282
#macro MMAPI_WINDOW_LIST_W 376
#macro MMAPI_WINDOW_LIST_Y 14
#macro MMAPI_WINDOW_LIST_H 268
#macro MMAPI_WINDOW_FORM_X 386
#macro MMAPI_WINDOW_FORM_W 204
#macro MMAPI_WINDOW_FOOT_Y 312
#macro MMAPI_WINDOW_FOOT_H 26
#macro MMAPI_WINDOW_ROW_H 16
#macro MMAPI_WINDOW_ROW_STEP 15
#macro MMAPI_WINDOW_LINE_H 13
#macro MMAPI_WINDOW_KIND_H 34
#macro MMAPI_WINDOW_PX_PER_CHAR 5.7
#macro MMAPI_WINDOW_REFRESH_EVERY 6
#macro MMAPI_WINDOW_BROWSE_MAX 300
#macro MMAPI_WINDOW_STATE_X 306
#macro MMAPI_WINDOW_STATE_W 46

// -- State -------------------------------------------------------------

// A color as the engine stores it, blue in the high byte.
function __mmapi_window_rgb(r, g, b) {
    return r + g * 256 + b * 65536;
}

function __mmapi_window_state() {
    if (global[$ "__mmapi_window"] == undefined) {
        global.__mmapi_window = {
            installed: false,        // the hotkey is registered
            key_name: undefined,     // window_key as configured, read once
            key_text: MMAPI_WINDOW_DEFAULT_KEY,   // the toggle's name, for the console
            menu: undefined,         // the open window's nodes, undefined while closed
            watches_sig: undefined,  // the watch list the Watches rows were built from, as one text
            calls_rev: -1,           // the count of the agent's listed registry that the Call rows were built from
            call_record: undefined,  // the registration the Call form was laid out from
            console_due: false,      // a field let go of the text slot, which the console gets back on the next frame
            tab: "watches",          // the tab shown, kept across opens
            watch_selected: "",      // the selected watch path
            break_index: -1,         // the breakpoint loaded into the form, or -1
            break_entry: undefined,  // and the entry itself, which finds its place again when the list changes
            break_kind: "condition", // the kind the Breaks form is for, "condition", "hook", or "error"
            hook_index: -1,          // the hook breakpoint loaded into the form, or -1
            hook_entry: undefined,   // and the entry itself
            breaks_sig: undefined,   // what the rows of the Breaks list showed when it was built
            break_op: "==",
            break_mode: "level",
            break_loaded_text: "",   // the Value field's text when a breakpoint was loaded
            break_loaded_value: undefined,   // and the value that text stood for
            browse: "",              // the path Browse shows, "" for the globals list
            browse_selected: "",
            browse_deep: false,      // the selected key holds a struct or an array
            browse_open: "",         // where the selected key opens, when it does
            browse_live: "",         // the selected row's kind: "live", "group", "instance", or "ref" for an instance or a list of them, "dotted" for a key no path reaches
            call: "",                // the selected function's name
            stack_index: -1,         // the row selected on the Stack tab, or -1
            stack_selected: "",      // that row as its path and line, for the footer
            stack_hook_auto: "",     // the hook name the Stack tab last put in its Hook field
            last_action: "",         // the footer's left text
            pal: {
                bg: __mmapi_window_rgb(13, 17, 23),
                title: __mmapi_window_rgb(22, 27, 34),
                panel: __mmapi_window_rgb(15, 22, 32),
                panel2: __mmapi_window_rgb(19, 28, 40),
                editor: __mmapi_window_rgb(11, 18, 32),
                field: __mmapi_window_rgb(10, 16, 26),
                line: __mmapi_window_rgb(36, 50, 68),
                line_strong: __mmapi_window_rgb(51, 65, 85),
                faint: __mmapi_window_rgb(93, 107, 124),
                blue: __mmapi_window_rgb(108, 182, 255),
                green: __mmapi_window_rgb(126, 231, 135),
                red: __mmapi_window_rgb(255, 123, 114),
                yellow: __mmapi_window_rgb(242, 204, 96),
                btn: __mmapi_window_rgb(23, 34, 51),
                btn_hover: __mmapi_window_rgb(28, 43, 64),
                danger_bg: __mmapi_window_rgb(43, 18, 20),
                danger_line: __mmapi_window_rgb(127, 29, 29),
                go_bg: __mmapi_window_rgb(16, 40, 24),
                go_line: __mmapi_window_rgb(29, 110, 54),
                warn_bg: __mmapi_window_rgb(46, 36, 10),
                warn_line: __mmapi_window_rgb(138, 106, 26),
                row_sel: __mmapi_window_rgb(16, 32, 51),
                row_hover: __mmapi_window_rgb(20, 31, 48),
                badge_green: __mmapi_window_rgb(18, 74, 40),
                badge_red: __mmapi_window_rgb(110, 30, 36),
                badge_yellow: __mmapi_window_rgb(110, 84, 20),
                badge_cyan: __mmapi_window_rgb(16, 84, 98),
            },
        };
    }
    return global.__mmapi_window;
}

function __mmapi_window_pal() {
    return __mmapi_window_state().pal;
}

// The footer's left text, the last thing the window did.
function __mmapi_window_say(text) {
    var state = __mmapi_window_state();
    state.last_action = string(text);
    __mmapi_window_refresh_footer();
}

// -- Live Reads --------------------------------------------------------

function __mmapi_window_world_up() {
    var up = false;
    try {
        up = instance_exists(obj_ari) && is_world_room(room());
    } catch (err) {
        up = false;
    }
    return up;
}

// The anchor is rebuilt on a return to the title, and the window goes with it.
// A mark on the anchor that hosted the window tells a later tick whether that
// anchor is still the live one.
function __mmapi_window_anchor_marked() {
    var marked = false;
    try {
        var anchor = global[$ "__anchor"];
        marked = (anchor != undefined) && (anchor[$ "__mmapi_window"] == true);
    } catch (err) {
        marked = false;
    }
    return marked;
}

function __mmapi_window_mark_anchor() {
    try {
        var anchor = global[$ "__anchor"];
        if (anchor != undefined) { anchor[$ "__mmapi_window"] = true; }
    } catch (err) { }
}

// A value for one row, encoded within a budget so a large struct costs the
// budget and not the struct.
function __mmapi_window_value_text(value) {
    if (mmapi_debug_is_unresolved(value)) { return "<unresolved>"; }
    // An instance reads as its object and label, and a method as a word, where
    // the encoder has nothing to say about either.
    if (__mmapi_debug_is_instance(value)) { return __mmapi_debug_instance_name(value) + " #" + __mmapi_debug_instance_label(value); }
    if (__mmapi_window_is_method(value)) { return "<method>"; }
    return __mmapi_debug_display_text(value, __mmapi_debug_json_preview(value, 160));
}

function __mmapi_window_is_method(value) {
    var is_one = false;
    try {
        is_one = (typeof(value) == "method");
    } catch (err) {
        is_one = false;
    }
    return is_one;
}

function __mmapi_window_summary(value) {
    if (mmapi_debug_is_unresolved(value)) { return "<unresolved>"; }
    if (is_array(value)) { return "array of " + string(array_length(value)); }
    if (is_struct(value)) { return "struct with " + string(array_length(struct_get_names(value))) + " keys"; }
    return __mmapi_window_value_text(value);
}

// A typed value. One pair of surrounding double quotes is removed and what is
// inside is text, whatever it looks like, which is how a number or a word such
// as true is passed as text. Nothing inside the quotes is an escape, so a path
// with backslashes reads as typed. Anything unquoted is read as the console
// reads a literal.
function __mmapi_window_read_value(raw) {
    raw = string(raw);
    if (__mmapi_window_is_quoted(raw)) { return string_copy(raw, 2, string_length(raw) - 2); }
    return mmapi_console_parse_value(raw);
}

// Whether a typed value sits inside one pair of double quotes.
function __mmapi_window_is_quoted(raw) {
    var len = string_length(raw);
    return len >= 2 && string_char_at(raw, 1) == "\"" && string_char_at(raw, len) == "\"";
}

// A value as a field shows it, the form the reader above turns back into the
// same value. Text goes between double quotes as it is, so a string that looks
// like a number stays a string. Everything else is the agent's encoding.
function __mmapi_window_field_form(value) {
    if (is_string(value)) { return "\"" + value + "\""; }
    return __mmapi_window_value_text(value);
}

// -- Measured Text -----------------------------------------------------

// Text width in the anchor's font. The per-character estimate is the fallback
// where the engine's measure is not available.
function __mmapi_window_text_w(text) {
    var w = -1;
    try {
        w = string_width_font(string(text), undefined);
    } catch (err) {
        w = -1;
    }
    if (w < 0) { w = string_length(string(text)) * MMAPI_WINDOW_PX_PER_CHAR; }
    return w;
}

// Text cut to a width with two dots at the cut. The right form keeps the start
// and the left form keeps the end, which is the part of a path that tells rows
// apart.
function __mmapi_window_elide_right(text, width) {
    text = string(text);
    if (__mmapi_window_text_w(text) <= width) { return text; }
    var len = string_length(text);
    var keep = floor(width / MMAPI_WINDOW_PX_PER_CHAR);
    if (keep > len) { keep = len; }
    if (keep < 1) { keep = 1; }
    while (keep < len && __mmapi_window_text_w(string_copy(text, 1, keep + 1) + "..") <= width) { keep += 1; }
    while (keep > 1 && __mmapi_window_text_w(string_copy(text, 1, keep) + "..") > width) { keep -= 1; }
    return string_copy(text, 1, keep) + "..";
}

function __mmapi_window_elide_left(text, width) {
    text = string(text);
    if (__mmapi_window_text_w(text) <= width) { return text; }
    var len = string_length(text);
    var keep = floor(width / MMAPI_WINDOW_PX_PER_CHAR);
    if (keep > len) { keep = len; }
    if (keep < 1) { keep = 1; }
    while (keep < len && __mmapi_window_text_w(".." + string_copy(text, len - keep, keep + 1)) <= width) { keep += 1; }
    while (keep > 1 && __mmapi_window_text_w(".." + string_copy(text, len - keep + 1, keep)) > width) { keep -= 1; }
    return ".." + string_copy(text, len - keep + 1, keep);
}

// Greedy wrap by measured width. A break may follow a space, an underscore, or
// a dot, so a sentence wraps at its words and a long function name wraps at its
// joints. A piece wider than a whole line is cut by characters. Past max_lines
// the last kept line takes the next one's text and is elided. Returns the lines.
function __mmapi_window_wrap(text, width, max_lines) {
    return __mmapi_window_wrap_at(text, width, max_lines, " _.");
}

// The same wrap with the characters a break may follow given as a text. A
// folder path wraps with "/" alone, so each of its names stays whole.
function __mmapi_window_wrap_at(text, width, max_lines, joints) {
    text = string(text);
    var lines = [];
    var line = "";
    var piece = "";
    var len = string_length(text);
    for (var i = 1; i <= len + 1; i++) {
        var ch = "";
        if (i <= len) {
            ch = string_char_at(text, i);
            piece += ch;
        }
        var at_joint = (i > len) || string_pos(ch, joints) > 0;
        if (at_joint == false || piece == "") { continue; }
        if (line != "" && __mmapi_window_text_w(line + piece) > width) {
            array_push(lines, line);
            line = "";
        }
        while (string_length(piece) > 1 && __mmapi_window_text_w(piece) > width) {
            var keep = string_length(piece) - 1;
            while (keep > 1 && __mmapi_window_text_w(string_copy(piece, 1, keep)) > width) { keep -= 1; }
            array_push(lines, string_copy(piece, 1, keep));
            piece = string_copy(piece, keep + 1, string_length(piece) - keep);
        }
        line += piece;
        piece = "";
    }
    if (line != "") { array_push(lines, line); }
    if (max_lines > 0 && array_length(lines) > max_lines) {
        var kept = [];
        for (var k = 0; k < max_lines; k++) { array_push(kept, lines[k]); }
        kept[max_lines - 1] = __mmapi_window_elide_right(kept[max_lines - 1] + lines[max_lines], width);
        lines = kept;
    }
    return lines;
}

function __mmapi_window_join_lines(lines) {
    var out = "";
    for (var i = 0; i < array_length(lines); i++) {
        if (i > 0) { out += "\n"; }
        out += lines[i];
    }
    return out;
}

// -- Text Focus --------------------------------------------------------
// The engine has one text input slot and no blur on a click away. The window
// releases its field's hold on the slot itself, on the Back key, on a click
// away, on a tab switch, and on close.
//
// The engine tells no node that another one took the slot. A node keeps its
// own flag until it is told to drop it, so two nodes can each read as taking
// input, and each would act on the same Enter. The game's console is such a
// node. So the window goes by the slot. A field is focused only while the slot
// is its own. The window drops a field whose slot was taken, and it tells a
// node that holds the slot to let go before it gives the slot to a field. The
// console takes typed text for as long as it is on screen, so it is given the
// slot back after the field lets go. It gets it on the next frame and not at
// once. A field lets go on the Enter that ran its action, and a console handed
// the slot in that same frame would run its own line on that Enter.

// The node that holds the engine's text slot, or undefined.
function __mmapi_window_slot_holder() {
    var holder = undefined;
    try {
        holder = global.__anchor[$ "text_input_node"];
    } catch (err) {
        holder = undefined;
    }
    return holder;
}

// Whether a field holds the slot, which is what makes it the focused one.
function __mmapi_window_holds_slot(node) {
    if (node == undefined) { return false; }
    var held = false;
    try {
        held = (node.get_takes_input() == true) && (__mmapi_window_slot_holder() == node);
    } catch (err) {
        held = false;
    }
    return held;
}

// The game's console's input line while the console is on screen, or
// undefined. A console that is hidden takes no text.
function __mmapi_window_console_line() {
    var line = undefined;
    try {
        var bugger = __mmapi_console_bugger();
        if (bugger != undefined && bugger.cli.canvas.get_enabled() == true) { line = bugger.cli.cli_input; }
    } catch (err) {
        line = undefined;
    }
    return line;
}

// Drops a field's own flag. The engine's release empties the slot as well, so
// a slot that another node holds by now is given back to that node. A slot the
// field held itself is owed to the console, which the window's tick settles on
// the next frame.
function __mmapi_window_release(node) {
    try {
        if (node.get_takes_input() != true) { return; }
        var holder = __mmapi_window_slot_holder();
        node.set_takes_input(false);
        if (holder != undefined && holder != node) {
            holder.set_takes_input(true);
        } else if (holder == node) {
            __mmapi_window_state().console_due = true;
            // The console takes the slot on the next frame when it is on
            // screen, so the hotkeys' poll between the two still reads the
            // keyboard as typed on. With no console there is nothing to wait
            // for, and the hotkeys work from the next frame.
            if (__mmapi_window_console_line() != undefined) { __mmapi_hotkey_typing_carry(); }
        }
    } catch (err) { }
}

// Gives the console the slot a field let go of, when the console is on screen
// and nothing took the slot in the meantime.
function __mmapi_window_return_console(state) {
    if (state.console_due != true) { return; }
    state.console_due = false;
    if (__mmapi_window_slot_holder() != undefined) { return; }
    try {
        var line = __mmapi_window_console_line();
        if (line != undefined) { line.set_takes_input(true); }
    } catch (err) { }
}

// The player's keyboard Back binding, read from the keyboard directly, because
// a focused text node empties the input layer's keyboard state for every key
// but Enter.
function __mmapi_window_back_key_pressed() {
    try {
        var group = global[$ "__bindings"].bindings[InputId.MenuBack];
        for (var i = 0; i < array_length(group); i++) {
            var binding = group[i];
            if (binding == undefined) { continue; }
            if (binding.type != BindingType.Keyboard) { continue; }
            if (keyboard_check_pressed(binding.keycode)) { return true; }
        }
        return false;
    } catch (err) {
        return keyboard_check_pressed(vk_escape);
    }
}

function __mmapi_window_blur() {
    var menu = __mmapi_window_state().menu;
    if (menu == undefined) { return; }
    var node = menu.focus_node;
    if (node != undefined) { __mmapi_window_release(node); }
    menu.focus_node = undefined;
}

// A tap on a text plate gives its field the slot. A node that holds the slot
// is told to let go first, since the engine does not tell it. So is the
// console's line, whose own flag can be up without the slot.
function __mmapi_window_focus(kind) {
    var menu = __mmapi_window_state().menu;
    if (menu == undefined) { return; }
    __mmapi_window_blur();
    var node = menu.controls[$ kind];
    if (node == undefined) { return; }
    try {
        var holder = __mmapi_window_slot_holder();
        if (holder != undefined && holder != node) { holder.set_takes_input(false); }
        var line = __mmapi_window_console_line();
        if (line != undefined && line != node && line.get_takes_input() == true) { line.set_takes_input(false); }
        node.set_takes_input(true);
        menu.focus_node = node;
    } catch (err) { }
}

// A field whose slot another node took is dropped. It then stops reading the
// keyboard, and an Enter typed into the other node does not run its action.
function __mmapi_window_blur_taken() {
    var menu = __mmapi_window_state().menu;
    if (menu == undefined || menu.focus_node == undefined) { return; }
    if (__mmapi_window_slot_holder() != menu.focus_node) { __mmapi_window_blur(); }
}

// A press anywhere but on a text plate releases the slot.
function __mmapi_window_blur_outside() {
    var menu = __mmapi_window_state().menu;
    if (menu == undefined || menu.focus_node == undefined) { return; }
    try {
        if (menu.focus_node.get_takes_input() != true) { menu.focus_node = undefined; return; }
        var hovered = ANCHOR.current_hovered_node;
        var kinds = struct_get_names(menu.plates);
        for (var i = 0; i < array_length(kinds); i++) {
            if (hovered != undefined && hovered == menu.plates[$ kinds[i]]) { return; }
        }
        var node_tapped = (hovered != undefined) && (hovered[$ "in_tap"] == true);
        if (node_tapped || INPUT.pressed(InputId.LeftMouse)) { __mmapi_window_blur(); }
    } catch (err) { }
}

// Every field's think. The border shows the focus, the placeholder shows while
// the field is empty and unfocused, the text swings to the plate's right edge
// once it outgrows the plate, and Enter in a focused field runs its tab's action.
function __mmapi_window_control_think(kind) {
    var state = __mmapi_window_state();
    var menu = state.menu;
    if (menu == undefined) { return; }
    var node = menu.controls[$ kind];
    if (node == undefined) { return; }
    var pal = state.pal;
    var focused = __mmapi_window_holds_slot(node);
    var text = "";
    try {
        text = node.get_text();
    } catch (err) {
        text = "";
    }
    if (is_string(text) == false) { text = ""; }
    try {
        var line = pal.line;
        if (focused) { line = pal.blue; }
        menu.plates[$ kind].set_color(line);
        var tail = (__mmapi_window_text_w(text + "|") > menu.clip_w[$ kind]);
        if (node[$ "mmapi_tail"] != tail) {
            node[$ "mmapi_tail"] = tail;
            if (tail) {
                node.set_align(Align.RightIn, Align.Middle);
                node.set_x(-3);
            } else {
                node.set_align(Align.LeftIn, Align.Middle);
                node.set_x(3);
            }
        }
    } catch (err) { }
    var ghost = menu.placeholders[$ kind];
    if (ghost != undefined) {
        var show = (text == "") && (focused == false) && (menu.ghost_text[$ kind] != "");
        try {
            if (ghost.get_enabled() != show) { ghost.set_enabled(show); }
        } catch (err) { }
    }
    if (focused == false) { return; }
    try {
        if (keyboard_check_pressed(vk_enter) == false) { return; }
    } catch (err) {
        return;
    }
    if (kind == "watch_path") { __mmapi_window_watch_add_tapped(); }
    if (kind == "watch_value") { __mmapi_window_watch_set_tapped(); }
    if (kind == "break_path" || kind == "break_value") { __mmapi_window_break_save_tapped(); }
    if (kind == "break_hook") { __mmapi_window_hook_save_tapped(); }
    if (kind == "stack_hook") { __mmapi_window_run_hook_tapped(); }
    if (kind == "browse_value") { __mmapi_window_browse_set_tapped(); }
    if (string_copy(kind, 1, 3) == "arg") { __mmapi_window_call_tapped(); }
}

function __mmapi_window_field_text(kind) {
    var menu = __mmapi_window_state().menu;
    if (menu == undefined) { return ""; }
    var text = "";
    try {
        text = menu.controls[$ kind].get_text();
    } catch (err) {
        text = "";
    }
    if (is_string(text) == false) { text = ""; }
    return text;
}

function __mmapi_window_set_field(kind, text) {
    var menu = __mmapi_window_state().menu;
    if (menu == undefined) { return; }
    try {
        menu.controls[$ kind].set_text(string(text));
    } catch (err) { }
}

function __mmapi_window_set_placeholder(kind, text) {
    var menu = __mmapi_window_state().menu;
    if (menu == undefined) { return; }
    menu.ghost_text[$ kind] = string(text);
    try {
        menu.placeholders[$ kind].set_text(string(text));
    } catch (err) { }
}

// -- Flat Components ---------------------------------------------------

// A pixel box with a color.
function __mmapi_window_pixel(parent, x, y, w, h, color) {
    return ANCHOR.nine_slice(parent)
        .set_align(Align.LeftIn, Align.TopIn)
        .set_xy(x, y)
        .set_sprite(spr_pixel)
        .set_color(color)
        .set_size(w, h);
}

// A bordered box, a pixel border with a pixel fill inset by one. The outer
// node is the hit target and carries the fill as `fill_node`.
function __mmapi_window_box(parent, x, y, w, h, line, fill) {
    var outer = __mmapi_window_pixel(parent, x, y, w, h, line);
    outer[$ "fill_node"] = __mmapi_window_pixel(outer, 1, 1, w - 2, h - 2, fill);
    return outer;
}

// A text role as a palette column and an alpha. The roles are "ink", "muted",
// and "faint". The role is kept on the node, so a think only touches a change.
function __mmapi_window_style(node, style) {
    if (node[$ "mmapi_style"] == style) { return node; }
    node[$ "mmapi_style"] = style;
    var alpha = 1.0;
    if (style == "muted") { alpha = 0.62; }
    if (style == "faint") { alpha = 0.4; }
    node.set_lut(COMMON_LUT, CommonLutIndex.WhitePureBlack);
    node.set_alpha(alpha);
    return node;
}

// One line of text in a role.
function __mmapi_window_text(parent, text, x, y, w, style) {
    var node = ANCHOR.text(parent)
        .set_align(Align.LeftIn, Align.TopIn)
        .set_xy(x, y)
        .set_max_width(w)
        .allow_line_breaks(false)
        .set_text(string(text));
    return __mmapi_window_style(node, style);
}

// Wrapped text within a box of w by h, in a role.
function __mmapi_window_paragraph(parent, text, x, y, w, h, style) {
    var node = ANCHOR.text(parent)
        .set_align(Align.LeftIn, Align.TopIn)
        .set_xy(x, y)
        .set_max_size(w, h)
        .allow_line_breaks(true)
        .set_text(string(text));
    return __mmapi_window_style(node, style);
}

// A form label, muted.
function __mmapi_window_label(parent, text, x, y, w) {
    return __mmapi_window_text(parent, text, x, y, w, "muted");
}

// A badge is a pixel box with a centered word. A think sets its color, which
// is how a state shows as color behind white text.
function __mmapi_window_badge(parent, text, x, y, w, h) {
    var box = __mmapi_window_pixel(parent, x, y, w, h, __mmapi_window_pal().panel);
    box[$ "label_node"] = ANCHOR.text(box).set_align(Align.Center, Align.Middle)
        .set_max_width(w - 2)
        .allow_line_breaks(false)
        .set_text(string(text));
    __mmapi_window_style(box.label_node, "faint");
    return box;
}

// A key shown as the word on a dim box sized to the word. Yellow is a key
// that opens, and cyan is a live instance or a list of them. The word sits
// three in from the box's edge, so it lines up with a plain key.
function __mmapi_window_key_badge(row, text, color) {
    return __mmapi_window_word_badge(row, text, 3, color);
}

// A word on a dim box sized to the word, at x in a row.
function __mmapi_window_word_badge(row, text, x, color) {
    var w = ceil(__mmapi_window_text_w(text)) + 6;
    var box = __mmapi_window_pixel(row, x, 2, w, 12, color);
    var label = ANCHOR.text(box).set_align(Align.LeftIn, Align.Middle)
        .set_x(3)
        .set_max_width(w)
        .allow_line_breaks(false)
        .set_text(string(text));
    __mmapi_window_style(label, "ink");
    return box;
}

// A text plate. It is a bordered box whose border shows the focus, holding the
// text and a placeholder that the plate's think shows while the field is empty
// and unfocused. The engine refuses a typed character once the text is wider
// than its node's max width, so the node's width is generous and a clip canvas
// keeps the text inside the plate.
function __mmapi_window_textbox(parent, kind, x, y, w, h, placeholder) {
    var menu = __mmapi_window_state().menu;
    var pal = __mmapi_window_pal();
    var plate = __mmapi_window_box(parent, x, y, w, h, pal.line, pal.field)
        .listen_for_hovers()
        .listen_for_taps()
        .set_tap_callback(__mmapi_window_focus, [kind]);
    var clip = ANCHOR.canvas(plate.fill_node)
        .set_align(Align.LeftIn, Align.TopIn)
        .set_xy(0, 0)
        .set_size(w - 2, h - 2)
        .set_render_partial(0, 0, w - 2, h - 2);
    var text_node = ANCHOR.text(clip)
        .set_align(Align.LeftIn, Align.Middle)
        .set_x(3)
        .set_max_width(4000)
        .set_text("")
        .allow_line_breaks(false);
    __mmapi_window_style(text_node, "ink");
    text_node[$ "mmapi_tail"] = false;
    var ghost_text = "";
    if (is_string(placeholder)) { ghost_text = placeholder; }
    var ghost = ANCHOR.text(clip)
        .set_align(Align.LeftIn, Align.Middle)
        .set_x(3)
        .set_max_width(w - 8)
        .set_text(ghost_text)
        .allow_line_breaks(false);
    __mmapi_window_style(ghost, "faint");
    if (ghost_text == "") { ghost.set_enabled(false); }
    plate.set_think_callback(__mmapi_window_control_think, [kind]);
    menu.controls[$ kind] = text_node;
    menu.plates[$ kind] = plate;
    menu.placeholders[$ kind] = ghost;
    menu.ghost_text[$ kind] = ghost_text;
    menu.clip_w[$ kind] = w - 8;
    return plate;
}

// A button, a bordered box with a centered label. Its kind picks the colors.
// The kinds are "normal", "danger" (dark red), "go" (dark green), "warn" (dark
// yellow), "tab" (flat on the title band, with a blue top bar when selected),
// and "segment" (muted until selected).
function __mmapi_window_button(parent, label, x, y, w, h, cb, args, kind) {
    var pal = __mmapi_window_pal();
    var box = __mmapi_window_box(parent, x, y, w, h, pal.line_strong, pal.btn)
        .listen_for_hovers()
        .listen_for_taps()
        .set_tap_callback(cb, args);
    box[$ "label_node"] = ANCHOR.text(box).set_align(Align.Center, Align.Middle)
        .set_max_width(w - 4)
        .allow_line_breaks(false)
        .set_text(string(label));
    __mmapi_window_style(box.label_node, "ink");
    box[$ "kind"] = kind;
    box[$ "accent_node"] = undefined;
    if (kind == "tab") {
        box.accent_node = __mmapi_window_pixel(box, 0, 0, w, 2, pal.blue);
        box.accent_node.set_enabled(false);
    }
    box.set_think_callback(__mmapi_window_button_think, [box]);
    return box;
}

// Paints a button from its own state. A locked button goes dim through its box
// colors and the faint text role, so the look does not depend on how alpha
// reaches a node's children.
function __mmapi_window_button_think(box) {
    var pal = __mmapi_window_pal();
    var kind = box[$ "kind"];
    var unlocked = true;
    var hovered = false;
    var selected = false;
    try {
        unlocked = box.is_unlocked();
        hovered = box.is_hovered();
        selected = box.is_selected();
    } catch (err) { }
    var line = pal.line_strong;
    var fill = pal.btn;
    var text = "ink";
    if (kind == "danger") { line = pal.danger_line; fill = pal.danger_bg; }
    if (kind == "go") { line = pal.go_line; fill = pal.go_bg; }
    if (kind == "warn") { line = pal.warn_line; fill = pal.warn_bg; }
    if (kind == "tab") { line = pal.title; fill = pal.title; text = "muted"; }
    if (kind == "segment") { text = "muted"; }
    if (selected) {
        if (kind == "tab") { line = pal.title; fill = pal.title; text = "ink"; }
        else { line = pal.blue; fill = pal.row_sel; text = "ink"; }
    } else if (hovered && unlocked) {
        if (kind == "tab") { line = pal.panel2; fill = pal.panel2; text = "ink"; }
        else if (kind == "danger") { line = pal.red; }
        else if (kind == "go") { line = pal.green; }
        else if (kind == "warn") { line = pal.yellow; }
        else { line = pal.blue; fill = pal.btn_hover; text = "ink"; }
    }
    if (unlocked == false) { line = pal.line; fill = pal.editor; text = "faint"; }
    try {
        box.set_color(line);
        box.fill_node.set_color(fill);
        __mmapi_window_style(box.label_node, text);
        if (box.accent_node != undefined && box.accent_node.get_enabled() != selected) { box.accent_node.set_enabled(selected); }
    } catch (err) { }
}

// A button the lock pass and the footer reach by name.
function __mmapi_window_named_button(name, parent, label, x, y, w, h, cb, args, kind) {
    var menu = __mmapi_window_state().menu;
    var box = __mmapi_window_button(parent, label, x, y, w, h, cb, args, kind);
    menu.buttons[$ name] = box;
    return box;
}

function __mmapi_window_set_button_label(name, text) {
    var menu = __mmapi_window_state().menu;
    if (menu == undefined) { return; }
    var box = menu.buttons[$ name];
    if (box == undefined) { return; }
    try {
        if (box.label_node.get_text() != string(text)) { box.label_node.set_text(string(text)); }
    } catch (err) { }
}

// A locked button is dim and the anchor's hover pass skips it. Only a change
// is applied.
function __mmapi_window_lock_button(name, locked) {
    var menu = __mmapi_window_state().menu;
    if (menu == undefined) { return; }
    var box = menu.buttons[$ name];
    if (box == undefined) { return; }
    try {
        if (box.unlocked == locked) {
            if (locked) { box.lock(); } else { box.unlock(); }
        }
    } catch (err) { }
}

// -- Lists -------------------------------------------------------------
// Each tab's list is one of the engine's scrollers. The scroller disables the
// rows that are out of view each frame, so only the rows in view run their
// thinks, while its own pass over every row grows with the list.

// A scroller row comes with the engine's keyed sprites for every state. Every
// state sprite becomes the pixel, so the row is a flat box whatever the anchor
// picks, and the row's think paints it from its state.
function __mmapi_window_flatten(node, color) {
    node.set_sprite(spr_pixel);
    node.set_enabled_sprite(spr_pixel);
    node.set_hovered_sprite(spr_pixel);
    node.set_hovered_untappable_sprite(spr_pixel);
    node.set_pressed_sprite(spr_pixel);
    node.set_selected_sprite(spr_pixel);
    node.set_locked_sprite(spr_pixel);
    node.set_color(color);
}

function __mmapi_window_row_think(row, alt) {
    var pal = __mmapi_window_pal();
    var color = pal.panel;
    if (alt) { color = pal.panel2; }
    try {
        if (row.is_selected()) { color = pal.row_sel; }
        else if (row.is_hovered()) { color = pal.row_hover; }
        row.set_color(color);
    } catch (err) { }
}

function __mmapi_window_row_text(row, text, x, w, style) {
    var node = ANCHOR.text(row)
        .set_align(Align.LeftIn, Align.Middle)
        .set_x(x)
        .set_max_width(w)
        .allow_line_breaks(false)
        .set_text(string(text));
    return __mmapi_window_style(node, style);
}

// A list row. A tap selects it and the selected getter highlights it. A row
// carries no tappable children, because the anchor hands a hover to the row
// before any node inside it, so every action is a form button.
function __mmapi_window_row(tab, alt, cb, args, getter, getter_args) {
    var menu = __mmapi_window_state().menu;
    var pal = __mmapi_window_pal();
    var row = menu.scrollers[$ tab].new_element(MMAPI_WINDOW_ROW_H)
        .add_to_pilot(menu.pilots[$ tab], true)
        .set_tap_callback(cb, args)
        .set_selected_getter(getter, getter_args);
    var base = pal.panel;
    if (alt) { base = pal.panel2; }
    __mmapi_window_flatten(row, base);
    row.set_think_callback(__mmapi_window_row_think, [row, alt]);
    return row;
}

// A row that only carries a note, such as the one in an empty list.
function __mmapi_window_note_row(tab, text) {
    var menu = __mmapi_window_state().menu;
    var row = menu.scrollers[$ tab].new_element(MMAPI_WINDOW_ROW_H);
    __mmapi_window_flatten(row, __mmapi_window_pal().panel);
    __mmapi_window_row_text(row, text, 6, 340, "faint");
    return row;
}

function __mmapi_window_finish_list(scroller) {
    scroller.add_vertical_space(12);
    __mmapi_window_hide_bar_of_hidden_list(scroller);
}

// The game's scroller switches its scroll bar on by itself when its rows
// overflow, and a node that is switched on is drawn even inside a tab that is
// switched off. So the bar of a list that was built while its tab is not the
// one shown is taken out of the drawing again, the way hiding the tab takes
// its nodes out. The bar keeps its own switch, so showing the tab brings it
// back.
function __mmapi_window_hide_bar_of_hidden_list(scroller) {
    var state = __mmapi_window_state();
    var menu = state.menu;
    if (menu == undefined) { return; }
    try {
        if (menu.scrollers[$ state.tab] != scroller) { ANCHOR.disable_node(scroller.scroll_bar_root, false); }
    } catch (err) { }
}

// The scroll bar is restyled in place. The arrows are hidden, the range becomes
// a dark track, and the thumb becomes a lighter pixel box. The thumb keeps the
// scroller's own drag logic and the range keeps its click to jump, since
// neither node is replaced.
function __mmapi_window_flatten_scroll_bar(scroller) {
    var pal = __mmapi_window_pal();
    try {
        scroller.arrow_up.set_enabled(false);
        scroller.arrow_down.set_enabled(false);
        scroller.range.set_sprite(spr_pixel);
        scroller.range.set_color(pal.panel2);
        scroller.button.set_sprite(spr_pixel);
        scroller.button.set_color(pal.faint);
    } catch (err) { }
}

// A fresh scroller for a tab's list, replacing the one before it.
function __mmapi_window_new_list(tab) {
    var menu = __mmapi_window_state().menu;
    if (menu.scrollers[$ tab] != undefined) { menu.scrollers[$ tab].free(); }
    menu.pilots[$ tab].reset();
    var scroller = create_scroller(menu.lists[$ tab]);
    scroller.use_common_slice(false);
    __mmapi_window_flatten_scroll_bar(scroller);
    scroller.subscribe_to_pilot(menu.pilots[$ tab]);
    menu.scrollers[$ tab] = scroller;
    return scroller;
}

// -- Tabs --------------------------------------------------------------

function __mmapi_window_tab_selected(tab) {
    return __mmapi_window_state().tab == tab;
}

function __mmapi_window_show_tab(menu, tab) {
    var tabs = ["watches", "breaks", "browse", "call", "stack"];
    for (var i = 0; i < array_length(tabs); i++) {
        try {
            menu.bodies[$ tabs[i]].set_enabled(tabs[i] == tab);
        } catch (err) { }
    }
    try {
        ANCHOR.set_active_pilot(menu.pilots[$ tab]);
    } catch (err) { }
}

function __mmapi_window_tab_tapped(tab) {
    var state = __mmapi_window_state();
    var menu = state.menu;
    if (menu == undefined) { return; }
    __mmapi_window_blur();
    state.tab = tab;
    __mmapi_window_show_tab(menu, tab);
    // The tab's live values were last read when it was last shown.
    if (tab == "watches") { __mmapi_window_refresh_watches(); }
    if (tab == "browse") { __mmapi_window_refresh_browse(); }
    __mmapi_window_refresh_locks();
    __mmapi_window_rest();
}

// The window reads every path through this. A path that starts at a global
// the agent keeps from the game's own surfaces reads as one that is not found,
// so the window never shows its value, writes to it, or passes it on. The
// agent's own reads are untouched, and with them the file protocol.
function __mmapi_window_resolve(path) {
    if (__mmapi_debug_path_hidden(path)) { return __mmapi_debug_state().unresolved; }
    return mmapi_debug_resolve(path);
}

// Whether the window takes a typed path to watch, to write, or to break on. A
// path it does not read is answered as an @path that is not found is.
function __mmapi_window_path_open(path) {
    if (__mmapi_debug_path_hidden(path) == false) { return true; }
    __mmapi_window_say("Did not resolve: " + string(path));
    return false;
}

// Whether the window writes at a typed path. It writes to none of MMAPI's own
// globals, the three a path may read among them. They hold the agent's lists
// and the window's own state, and a value written there by hand would stand in
// for one the window checks before it writes it.
function __mmapi_window_set_open(path) {
    if (__mmapi_window_path_open(path) == false) { return false; }
    var name = __mmapi_debug_path_global(path);
    if (name == undefined || __mmapi_debug_global_own(name) == false) { return true; }
    __mmapi_window_say("Cannot set: MMAPI global");
    return false;
}

// Whether Set takes the value an @path gave. A struct or an array is handed
// over as itself and not as a copy, so the target would be a second name for
// it. A path through that name starts at no MMAPI global and would write to
// one all the same, so a struct or an array from an MMAPI global is refused.
// A plain value is a copy, and is taken from wherever the window reads.
function __mmapi_window_ref_open(ref_path, value) {
    if (is_struct(value) == false && is_array(value) == false) { return true; }
    var name = __mmapi_debug_path_global(ref_path);
    if (name == undefined || __mmapi_debug_global_own(name) == false) { return true; }
    __mmapi_window_say("Cannot copy: MMAPI struct or array");
    return false;
}

// The watches the tab lists, in their order. The list is shared with the file
// protocol, and a watch a client set on a path the window does not read has no
// row here.
function __mmapi_window_watch_rows() {
    var paths = __mmapi_debug_state().watch_paths;
    var rows = [];
    for (var i = 0; i < array_length(paths); i++) {
        if (__mmapi_debug_path_hidden(paths[i]) == false) { array_push(rows, paths[i]); }
    }
    return rows;
}

// The values of a call's arguments as the agent is handed them. An @path the
// window does not read goes as an unresolved one does, which is as undefined.
function __mmapi_window_seal_refs(values) {
    for (var i = 0; i < array_length(values); i++) {
        var value = values[i];
        if (is_struct(value) && struct_exists(value, "$ref") && __mmapi_debug_path_hidden(value[$ "$ref"])) {
            values[i] = undefined;
        }
    }
    return values;
}

// -- The Watches Tab ---------------------------------------------------

function __mmapi_window_watched(path) {
    var paths = __mmapi_debug_state().watch_paths;
    for (var i = 0; i < array_length(paths); i++) {
        if (paths[i] == path) { return true; }
    }
    return false;
}

function __mmapi_window_watch_selected(path) {
    return __mmapi_window_state().watch_selected == path;
}

// The watch list as one text. It leads with how many paths the list holds,
// and each path goes in with its length, so no text inside one path can pass
// for another.
function __mmapi_window_watches_signature() {
    var paths = __mmapi_debug_state().watch_paths;
    var text = string(array_length(paths)) + "|";
    for (var i = 0; i < array_length(paths); i++) {
        var path = string(paths[i]);
        text += string(string_length(path)) + ":" + path + "\n";
    }
    return text;
}

// A client's control file can replace the watch list while the window is
// open. The rows are built again when the list is no longer the one they were
// built from. A selection is kept by its path, so it stays while its watch
// does, and is let go when its watch is gone, as Remove lets it go.
function __mmapi_window_watches_changed() {
    var state = __mmapi_window_state();
    if (__mmapi_window_watches_signature() == state.watches_sig) { return; }
    if (state.watch_selected != "" && __mmapi_window_watched(state.watch_selected) == false) {
        if (__mmapi_window_field_text("watch_path") == state.watch_selected) { __mmapi_window_set_field("watch_path", ""); }
        state.watch_selected = "";
        __mmapi_window_rest();
    }
    __mmapi_window_rebuild_watches();
    __mmapi_window_refresh_watches();
}

function __mmapi_window_rebuild_watches() {
    var menu = __mmapi_window_state().menu;
    __mmapi_window_state().watches_sig = __mmapi_window_watches_signature();
    if (menu == undefined) { return; }
    var scroller = __mmapi_window_new_list("watches");
    menu.watch_nodes = [];
    var paths = __mmapi_window_watch_rows();
    for (var i = 0; i < array_length(paths); i++) {
        var path = paths[i];
        var row = __mmapi_window_row("watches", i % 2 == 1, __mmapi_window_watch_tapped, [path], __mmapi_window_watch_selected, [path]);
        __mmapi_window_row_text(row, __mmapi_window_elide_left(path, 182), 6, 184, "ink");
        var value_node = __mmapi_window_row_text(row, "", 194, 150, "ink");
        array_push(menu.watch_nodes, { path: path, node: value_node, y: row.get_y() });
    }
    if (array_length(paths) == 0) {
        __mmapi_window_note_row("watches", "No watches set.");
    }
    __mmapi_window_finish_list(scroller);
    __mmapi_window_refresh_watches();
}

// The watch rows' values, re-read in place for the rows in view alone, so the
// cost does not grow with the list. A row out of view shows nothing that could
// be stale, and the think below reads it on the frame it scrolls into view.
// This is the window's display only. The agent reads every watch for its own
// snapshot, whatever the window shows.
function __mmapi_window_refresh_watches() {
    var menu = __mmapi_window_state().menu;
    if (menu == undefined) { return; }
    var nodes = menu.watch_nodes;
    var top = __mmapi_window_list_top("watches");
    var view = __mmapi_window_list_view("watches");
    menu.watch_top_seen = top;
    var range = __mmapi_window_view_range(top, view, array_length(nodes));
    for (var i = range.first; i <= range.last; i++) {
        var entry = nodes[i];
        if (entry.y + MMAPI_WINDOW_ROW_H < top || entry.y > top + view) { continue; }
        try {
            var text = __mmapi_window_elide_right(__mmapi_window_value_text(__mmapi_window_resolve(entry.path)), 148);
            if (entry.node.get_text() != text) { entry.node.set_text(text); }
        } catch (err) { }
    }
}

function __mmapi_window_watch_tapped(path) {
    var state = __mmapi_window_state();
    state.watch_selected = path;
    __mmapi_window_set_field("watch_path", path);
    __mmapi_window_rest();
}

// The glyph beside the path. It empties both fields and drops the selection.
function __mmapi_window_watch_clear_tapped() {
    var state = __mmapi_window_state();
    state.watch_selected = "";
    __mmapi_window_set_field("watch_path", "");
    __mmapi_window_set_field("watch_value", "");
    __mmapi_window_blur();
    __mmapi_window_say(__mmapi_window_prompt("watches"));
}

function __mmapi_window_watch_reset_tapped() {
    __mmapi_window_blur();
    __mmapi_window_clear_selection();
}

function __mmapi_window_watch_remove_tapped() {
    var state = __mmapi_window_state();
    var path = state.watch_selected;
    if (path == "") { __mmapi_window_say(__mmapi_window_prompt("watches")); return; }
    var debug = __mmapi_debug_state();
    for (var i = 0; i < array_length(debug.watch_paths); i++) {
        if (debug.watch_paths[i] == path) {
            array_delete(debug.watch_paths, i, 1);
            break;
        }
    }
    state.watch_selected = "";
    if (__mmapi_window_field_text("watch_path") == path) { __mmapi_window_set_field("watch_path", ""); }
    __mmapi_window_say("Unwatched: " + string(path));
    __mmapi_window_rebuild_watches();
}

// Whether a path's value is too large to watch. The agent writes a word in
// place of such a value in its snapshot, so the window refuses the watch and
// says to pick a value inside it. The limit is the agent's.
function __mmapi_window_watch_too_large(path) {
    var value = __mmapi_window_resolve(path);
    if (mmapi_debug_is_unresolved(value)) { return false; }
    return __mmapi_debug_watch_json(value) == undefined;
}

function __mmapi_window_add_watch(path) {
    if (is_string(path) == false || path == "") { __mmapi_window_say("Enter a Path"); return false; }
    if (__mmapi_window_path_open(path) == false) { return false; }
    if (__mmapi_window_watched(path)) { __mmapi_window_say("Already watching: " + path); return false; }
    if (__mmapi_window_watch_too_large(path)) { __mmapi_window_say("Too large to watch, pick a value inside it: " + path); return false; }
    array_push(__mmapi_debug_state().watch_paths, path);
    __mmapi_window_say("Watching: " + path);
    __mmapi_window_rebuild_watches();
    return true;
}

function __mmapi_window_watch_add_tapped() {
    var state = __mmapi_window_state();
    var path = __mmapi_window_field_text("watch_path");
    if (__mmapi_window_add_watch(path)) {
        state.watch_selected = path;
        __mmapi_window_blur();
    }
}

// The footer's words for a set the agent did not make.
function __mmapi_window_set_refusal(result) {
    var why = result.why;
    if (why == "parent") { return "Cannot set: path needs a parent, as in global.name"; }
    if (why == "key") { return "Cannot set: path ends without a key"; }
    if (why == "unresolved") { return "Did not resolve: " + string(result.detail); }
    if (why == "index") { return "Cannot set: no such index"; }
    if (why == "instance") { return "Cannot set: the path names an instance, and Set writes a variable"; }
    if (why == "threw" && result.detail != "") { return "Set failed: " + string(result.detail); }
    return "Set failed";
}

// Writes a typed value at a path through the agent. An @path is resolved once,
// here. The agent says whether it wrote, and the footer says Set only when it
// did.
function __mmapi_window_apply_set(path, raw) {
    if (is_string(path) == false || path == "") { __mmapi_window_say("Enter a Path"); return false; }
    if (is_string(raw) == false || raw == "") { __mmapi_window_say("Enter a Value"); return false; }
    if (__mmapi_window_set_open(path) == false) { return false; }
    var value = __mmapi_window_read_value(raw);
    if (is_struct(value) && struct_exists(value, "$ref")) {
        var ref_path = value[$ "$ref"];
        value = __mmapi_window_resolve(ref_path);
        if (mmapi_debug_is_unresolved(value)) { __mmapi_window_say("Did not resolve: " + raw); return false; }
        if (__mmapi_window_ref_open(ref_path, value) == false) { return false; }
    }
    try {
        var result = __mmapi_debug_apply_set(path, value);
        if (result.wrote == false) {
            __mmapi_window_say(__mmapi_window_set_refusal(result));
            return false;
        }
        __mmapi_window_say("Set: " + path + " = " + __mmapi_window_value_text(__mmapi_window_resolve(path)));
    } catch (err) {
        __mmapi_window_say("Set failed: " + string(err));
        return false;
    }
    return true;
}

function __mmapi_window_watch_set_tapped() {
    var path = __mmapi_window_field_text("watch_path");
    if (__mmapi_window_apply_set(path, __mmapi_window_field_text("watch_value"))) {
        __mmapi_window_blur();
        __mmapi_window_set_field("watch_value", "");
        __mmapi_window_refresh_watches();
    }
}

// -- The Breaks Tab ----------------------------------------------------
// The tab lists three kinds of breakpoint. A condition is a path, an operator,
// and a value, checked between frames. A hook is the name of a hook, checked
// when that hook is dispatched. The break on an error is one switch. The
// conditions and the hooks are two lists in the agent. The tab shows the
// conditions first, the hooks after them, and one row for the break on an
// error last while its switch is on, numbered straight through. The form's
// Kind switch picks which kind its fields are for.

function __mmapi_window_break_selected(index) {
    return __mmapi_window_state().break_index == index;
}

function __mmapi_window_op_selected(op) {
    return __mmapi_window_state().break_op == op;
}

function __mmapi_window_mode_selected(mode) {
    return __mmapi_window_state().break_mode == mode;
}

// A client's list may hold an entry that is no struct. The agent skips such an
// entry, and the window does not load one, as with a hook breakpoint.
function __mmapi_window_break_valid(index) {
    var breakpoints = __mmapi_debug_state().breakpoints;
    return index >= 0 && index < array_length(breakpoints) && is_struct(breakpoints[index]);
}

function __mmapi_window_break_enabled(index) {
    if (__mmapi_window_break_valid(index) == false) { return false; }
    return __mmapi_debug_state().breakpoints[index][$ "enabled"] != false;
}

// Whether the agent is paused at this breakpoint. The agent keeps the condition
// that fired as its active break, so the row and that record are matched by
// their signature. The record holds the breakpoint's mode as its kind, level
// or edge, which is read back as the mode here.
function __mmapi_window_break_active(index) {
    if (__mmapi_window_break_valid(index) == false) { return false; }
    var active = __mmapi_debug_state().active_break;
    if (active == undefined || active[$ "path"] == undefined) { return false; }
    var fired = { path: active[$ "path"], op: active[$ "op"], value: active[$ "value"], mode: active[$ "kind"] };
    return __mmapi_debug_bp_signature(fired) == __mmapi_debug_bp_signature(__mmapi_debug_state().breakpoints[index]);
}

// The state badge at a row's end. It reads active on red while the agent is
// paused at this breakpoint, on on green while the breakpoint is enabled, and
// off as a faint word on the row's own color otherwise.
function __mmapi_window_break_state_think(badge, row, index, kind) {
    var pal = __mmapi_window_pal();
    try {
        var word = "off";
        var style = "faint";
        var color = row.get_color();
        var enabled = false;
        var active = false;
        if (kind == "error") {
            enabled = true;
            active = __mmapi_window_error_break_active();
        } else if (kind == "hook") {
            enabled = __mmapi_window_hook_break_enabled(index);
            active = __mmapi_window_hook_break_active(index);
        } else {
            enabled = __mmapi_window_break_enabled(index);
            active = __mmapi_window_break_active(index);
        }
        if (enabled) { word = "on"; style = "ink"; color = pal.badge_green; }
        if (active) { word = "active"; style = "ink"; color = pal.badge_red; }
        if (badge.label_node.get_text() != word) { badge.label_node.set_text(word); }
        __mmapi_window_style(badge.label_node, style);
        badge.set_color(color);
    } catch (err) { }
}

// What a condition's row shows, which is its condition and its mode. An entry
// that is no struct keeps its place in the list and shows nothing else.
function __mmapi_window_break_words(bp) {
    var words = { cond: "", mode: "" };
    if (is_struct(bp)) {
        // A value that is a struct or an array is live data, so the row names
        // its kind.
        var value = bp[$ "value"];
        var shown = "";
        if (is_struct(value)) {
            shown = "<struct>";
        } else if (is_array(value)) {
            shown = "<array>";
        } else {
            shown = __mmapi_window_value_text(value);
        }
        words.cond = string(bp[$ "path"]) + " " + string(bp[$ "op"]) + " " + shown;
        var mode = bp[$ "mode"];
        if (mode == undefined) { mode = "level"; }
        words.mode = string(mode);
    }
    return words;
}

// What a hook's row shows, which is the hook's name.
function __mmapi_window_hook_word(entry) {
    if (is_struct(entry)) { return string(entry[$ "hook"]); }
    return "";
}

function __mmapi_window_rebuild_breaks() {
    var menu = __mmapi_window_state().menu;
    if (menu == undefined) { return; }
    var scroller = __mmapi_window_new_list("breaks");
    var breakpoints = __mmapi_debug_state().breakpoints;
    for (var i = 0; i < array_length(breakpoints); i++) {
        var bp = breakpoints[i];
        var row = __mmapi_window_row("breaks", i % 2 == 1, __mmapi_window_break_tapped, [i], __mmapi_window_break_selected, [i]);
        __mmapi_window_row_text(row, string(i), 6, 14, "muted");
        var words = __mmapi_window_break_words(bp);
        __mmapi_window_row_text(row, __mmapi_window_elide_right(words.cond, 236), 22, 238, "ink");
        __mmapi_window_row_text(row, words.mode, 264, 40, "muted");
        var badge = __mmapi_window_badge(row, "off", MMAPI_WINDOW_STATE_X, 2, MMAPI_WINDOW_STATE_W, 12);
        badge.set_think_callback(__mmapi_window_break_state_think, [badge, row, i, "condition"]);
    }
    // The hooks follow the conditions. The kind column reads a condition's
    // mode, level or edge, which only a condition has. A hook's row shows its
    // name where a condition goes, and "hook" in the kind column.
    var count = array_length(breakpoints);
    var hooks = __mmapi_debug_state().hook_breakpoints;
    for (var h = 0; h < array_length(hooks); h++) {
        var shown = count + h;
        var name = __mmapi_window_hook_word(hooks[h]);
        var hook_row = __mmapi_window_row("breaks", shown % 2 == 1, __mmapi_window_hook_break_tapped, [h], __mmapi_window_hook_break_selected, [h]);
        __mmapi_window_row_text(hook_row, string(shown), 6, 14, "muted");
        __mmapi_window_row_text(hook_row, __mmapi_window_elide_right(name, 236), 22, 238, "ink");
        __mmapi_window_row_text(hook_row, "hook", 264, 40, "muted");
        var hook_badge = __mmapi_window_badge(hook_row, "off", MMAPI_WINDOW_STATE_X, 2, MMAPI_WINDOW_STATE_W, 12);
        hook_badge.set_think_callback(__mmapi_window_break_state_think, [hook_badge, hook_row, h, "hook"]);
    }
    // The break on an error is one more row while its switch is on. A tap on
    // it shows the switch.
    if (__mmapi_debug_state().break_on_error == true) {
        var error_shown = count + array_length(hooks);
        var error_row = __mmapi_window_row("breaks", error_shown % 2 == 1, __mmapi_window_error_row_tapped, [], __mmapi_window_kind_selected, ["error"]);
        __mmapi_window_row_text(error_row, string(error_shown), 6, 14, "muted");
        __mmapi_window_row_text(error_row, "mod errors", 22, 238, "ink");
        __mmapi_window_row_text(error_row, "error", 264, 40, "muted");
        var error_badge = __mmapi_window_badge(error_row, "on", MMAPI_WINDOW_STATE_X, 2, MMAPI_WINDOW_STATE_W, 12);
        error_badge.set_think_callback(__mmapi_window_break_state_think, [error_badge, error_row, 0, "error"]);
    }
    if (__mmapi_window_break_count() == 0) {
        __mmapi_window_note_row("breaks", "No breakpoints set.");
    }
    __mmapi_window_state().breaks_sig = __mmapi_window_breaks_signature();
    __mmapi_window_finish_list(scroller);
    __mmapi_window_refresh_break_buttons();
}

// Counts the rows of the Breaks list, which are the conditions, the hooks,
// and one for the break on an error while its switch is on.
function __mmapi_window_break_count() {
    var debug = __mmapi_debug_state();
    var count = array_length(debug.breakpoints) + array_length(debug.hook_breakpoints);
    if (debug.break_on_error == true) { count += 1; }
    return count;
}

// A condition's value as the signature below takes it. It has to stand still
// while the breakpoint does. A struct or an array is live data that changes
// from frame to frame, so it signs as its kind alone. A long text signs as its
// start and its length, which also keeps the encoder from reading all of it on
// every frame.
function __mmapi_window_break_value_sign(value) {
    if (is_struct(value)) { return "<struct>"; }
    if (is_array(value)) { return "<array>"; }
    if (is_string(value) && string_length(value) > 160) {
        return __mmapi_window_value_text(string_copy(value, 1, 160)) + "+" + string(string_length(value));
    }
    return __mmapi_window_value_text(value);
}

// A text that tells one state of the two lists and the switch from another,
// by what a row is built from, in the rows' order. It leads with how many
// entries each list holds, and each entry and each part of a condition goes in
// with its length, so no text inside one can pass for another. A row's state
// is left out, since each row reads that live.
function __mmapi_window_breaks_signature() {
    var debug = __mmapi_debug_state();
    var breakpoints = debug.breakpoints;
    var hooks = debug.hook_breakpoints;
    var text = string(array_length(breakpoints)) + "+" + string(array_length(hooks)) + "|";
    for (var i = 0; i < array_length(breakpoints); i++) {
        var bp = breakpoints[i];
        var row = "";
        if (is_struct(bp)) {
            var mode = bp[$ "mode"];
            if (mode == undefined) { mode = "level"; }
            var path = string(bp[$ "path"]);
            var op = string(bp[$ "op"]);
            var sign = __mmapi_window_break_value_sign(bp[$ "value"]);
            row = string(string_length(path)) + ":" + path + string(string_length(op)) + ":" + op
                + string(string_length(sign)) + ":" + sign + string(mode);
        }
        text += string(string_length(row)) + ":" + row + "\n";
    }
    text += "|";
    for (var h = 0; h < array_length(hooks); h++) {
        var word = __mmapi_window_hook_word(hooks[h]);
        text += string(string_length(word)) + ":" + word + "\n";
    }
    text += "|";
    if (debug.break_on_error == true) { text += "error"; }
    return text;
}

// Where an entry sits in its list, or -1. The entry is looked for by itself
// and not by what it holds.
function __mmapi_window_place_of(list, entry) {
    if (is_struct(entry) == false || is_array(list) == false) { return -1; }
    for (var i = 0; i < array_length(list); i++) {
        if (is_struct(list[i]) && list[i] == entry) { return i; }
    }
    return -1;
}

// The list is built when the window opens and after each edit made here. A
// client's control file can change either list or the switch, and a hook
// breakpoint that fired once is removed when the game leaves its break. So the
// lists are looked at again on every frame the tab is shown, and before each
// button acts on a loaded entry. The two lists are told apart by the signature
// above.
//
// While the signature stands, the rows stay. The entry at the loaded place may
// still be a new struct, since a client's poll hands over fresh copies of the
// same entries, and a run to a hook swaps a spent entry for a fresh one of the
// same hook. That entry is the one the form shows, and it is kept in the old
// one's stead.
//
// When the signature changed, the list is built again. The loaded entry is
// found by itself, since its place may have moved, and the form rests when it
// is gone. A client's changed list holds only fresh copies, so a loaded entry
// is gone then.
function __mmapi_window_breaks_changed() {
    var state = __mmapi_window_state();
    var debug = __mmapi_debug_state();
    var sig = __mmapi_window_breaks_signature();
    if (sig == state.breaks_sig) {
        __mmapi_window_breaks_adopt(state, debug);
        return;
    }
    state.breaks_sig = sig;
    var gone = false;
    var moved = false;
    if (state.break_entry != undefined) {
        var break_place = __mmapi_window_place_of(debug.breakpoints, state.break_entry);
        if (break_place != state.break_index) { moved = true; }
        if (break_place < 0) { gone = true; }
        state.break_index = break_place;
    } else if (__mmapi_window_break_valid(state.break_index) == false) {
        state.break_index = -1;
    }
    if (state.hook_entry != undefined) {
        var hook_place = __mmapi_window_place_of(debug.hook_breakpoints, state.hook_entry);
        if (hook_place != state.hook_index) { moved = true; }
        if (hook_place < 0) { gone = true; }
        state.hook_index = hook_place;
    } else if (__mmapi_window_hook_break_valid(state.hook_index) == false) {
        state.hook_index = -1;
    }
    if (gone) { __mmapi_window_break_reset_form(); }
    __mmapi_window_rebuild_breaks();
    // The footer names the loaded breakpoint by its number, which just changed.
    if (moved) { __mmapi_window_rest(); }
}

// Settles the lists ahead of a tap on a row, and says whether they had moved.
// A row carries the place it was built for. When the lists moved since then,
// that place holds another entry than the row showed, so the tap is let go,
// and the rows built again show what a next tap takes.
function __mmapi_window_rows_moved() {
    var state = __mmapi_window_state();
    var before = state.breaks_sig;
    __mmapi_window_breaks_changed();
    return before != undefined && state.breaks_sig != before;
}

// Keeps the entry at each loaded place as the loaded one. Its buttons read
// that entry's state, so they are written again when it is a new one.
function __mmapi_window_breaks_adopt(state, debug) {
    var adopted = false;
    if (state.break_entry != undefined && __mmapi_window_break_valid(state.break_index)) {
        var bp = debug.breakpoints[state.break_index];
        if (bp != state.break_entry) {
            state.break_entry = bp;
            adopted = true;
        }
    }
    if (state.hook_entry != undefined && __mmapi_window_hook_break_valid(state.hook_index)) {
        var entry = debug.hook_breakpoints[state.hook_index];
        if (entry != state.hook_entry) {
            state.hook_entry = entry;
            adopted = true;
        }
    }
    if (adopted) { __mmapi_window_refresh_break_buttons(); }
}

// Each toggle button reads On for a loaded breakpoint that is off, and Off
// otherwise.
function __mmapi_window_refresh_break_buttons() {
    var state = __mmapi_window_state();
    var toggle = "Off";
    if (__mmapi_window_break_valid(state.break_index) && __mmapi_window_break_enabled(state.break_index) == false) { toggle = "On"; }
    __mmapi_window_set_button_label("break_toggle", toggle);
    var hook_toggle = "Off";
    if (__mmapi_window_hook_break_valid(state.hook_index) && __mmapi_window_hook_break_enabled(state.hook_index) == false) { hook_toggle = "On"; }
    __mmapi_window_set_button_label("hook_toggle", hook_toggle);
}

// Shows the fields of the form's kind and hides those of the other kinds.
function __mmapi_window_show_break_kind() {
    var state = __mmapi_window_state();
    var menu = state.menu;
    if (menu == undefined) { return; }
    try {
        var panes = menu[$ "break_panes"];
        panes[$ "condition"].set_enabled(state.break_kind == "condition");
        panes[$ "hook"].set_enabled(state.break_kind == "hook");
        panes[$ "error"].set_enabled(state.break_kind == "error");
    } catch (err) { }
}

function __mmapi_window_kind_selected(kind) {
    return __mmapi_window_state().break_kind == kind;
}

// The Kind switch. Changing the kind puts the fields and the selection of
// the other kinds away.
function __mmapi_window_kind_tapped(kind) {
    var state = __mmapi_window_state();
    __mmapi_window_blur();
    if (state.break_kind != kind) {
        state.break_kind = kind;
        __mmapi_window_break_reset_form();
        __mmapi_window_show_break_kind();
    }
    var word = "Condition";
    if (kind == "hook") { word = "Hook"; }
    if (kind == "error") { word = "Error"; }
    __mmapi_window_say("Kind: " + word);
}

// The break on an error, the third kind. It is one switch on the agent, with
// no fields of its own.

// Whether the switch stands where a segment says, for the segment's look.
function __mmapi_window_error_break_is(on) {
    return (__mmapi_debug_state().break_on_error == true) == (on == true);
}

// Whether the agent is paused at an error.
function __mmapi_window_error_break_active() {
    var active = __mmapi_debug_state().active_break;
    return is_struct(active) && active[$ "kind"] == "error";
}

function __mmapi_window_error_break_tapped(on) {
    __mmapi_debug_state().break_on_error = (on == true);
    var word = "Off";
    if (on == true) { word = "On"; }
    __mmapi_window_say("Break on error: " + word);
    __mmapi_window_rebuild_breaks();
}

// A tap on the list's row for it shows the switch.
function __mmapi_window_error_row_tapped() {
    var state = __mmapi_window_state();
    __mmapi_window_blur();
    __mmapi_window_break_reset_form();
    state.break_kind = "error";
    __mmapi_window_show_break_kind();
    __mmapi_window_rest();
}

// A tap loads the breakpoint into the form.
function __mmapi_window_break_tapped(index) {
    var state = __mmapi_window_state();
    if (__mmapi_window_rows_moved()) { return; }
    if (__mmapi_window_break_valid(index) == false) { return; }
    var bp = __mmapi_debug_state().breakpoints[index];
    var mode = bp[$ "mode"];
    if (mode == undefined) { mode = "level"; }
    state.hook_index = -1;
    state.hook_entry = undefined;
    __mmapi_window_set_field("break_hook", "");
    state.break_kind = "condition";
    __mmapi_window_show_break_kind();
    state.break_index = index;
    state.break_entry = bp;
    state.break_op = string(bp[$ "op"]);
    state.break_mode = string(mode);
    __mmapi_window_set_field("break_path", string(bp[$ "path"]));
    __mmapi_window_set_field("break_value", __mmapi_window_field_form(bp[$ "value"]));
    // The field's text is read back, since that is what Save compares against.
    state.break_loaded_text = __mmapi_window_field_text("break_value");
    state.break_loaded_value = bp[$ "value"];
    __mmapi_window_refresh_break_buttons();
    __mmapi_window_rest();
}

function __mmapi_window_op_tapped(op) {
    __mmapi_window_state().break_op = op;
    __mmapi_window_say("Operator: " + op);
}

function __mmapi_window_mode_tapped(mode) {
    __mmapi_window_state().break_mode = mode;
    __mmapi_window_say("Mode: " + mode);
}

function __mmapi_window_break_clear_tapped() {
    __mmapi_window_set_field("break_path", "");
    __mmapi_window_blur();
    __mmapi_window_say("Path cleared");
}

function __mmapi_window_break_toggle_tapped() {
    var state = __mmapi_window_state();
    __mmapi_window_breaks_changed();
    if (__mmapi_window_break_valid(state.break_index) == false) { __mmapi_window_say(__mmapi_window_prompt("breaks")); return; }
    var bp = __mmapi_debug_state().breakpoints[state.break_index];
    bp[$ "enabled"] = (bp[$ "enabled"] == false);
    var word = "Disabled";
    if (bp[$ "enabled"]) { word = "Enabled"; }
    __mmapi_window_refresh_break_buttons();
    __mmapi_window_say(word + ": break " + string(state.break_index));
}

function __mmapi_window_break_remove_tapped() {
    var state = __mmapi_window_state();
    __mmapi_window_breaks_changed();
    if (__mmapi_window_break_valid(state.break_index) == false) { __mmapi_window_say(__mmapi_window_prompt("breaks")); return; }
    var removed = state.break_index;
    array_delete(__mmapi_debug_state().breakpoints, removed, 1);
    __mmapi_window_break_reset_form();
    __mmapi_window_say("Removed: break " + string(removed));
    __mmapi_window_rebuild_breaks();
}

// The Breaks form back to its resting state, for every kind. The kind shown
// stays as it is. The caller owns the footer's words.
function __mmapi_window_break_reset_form() {
    var state = __mmapi_window_state();
    state.hook_index = -1;
    state.hook_entry = undefined;
    __mmapi_window_set_field("break_hook", "");
    state.break_index = -1;
    state.break_entry = undefined;
    state.break_op = "==";
    state.break_mode = "level";
    state.break_loaded_text = "";
    state.break_loaded_value = undefined;
    __mmapi_window_set_field("break_path", "");
    __mmapi_window_set_field("break_value", "");
    __mmapi_window_refresh_break_buttons();
}

// The Clear button. The form rests and the footer returns to its prompt.
function __mmapi_window_break_reset_tapped() {
    __mmapi_window_blur();
    __mmapi_window_break_reset_form();
    __mmapi_window_say(__mmapi_window_prompt("breaks"));
}

// Save updates the loaded breakpoint, or adds a new one when none is loaded.
function __mmapi_window_break_save_tapped() {
    var state = __mmapi_window_state();
    __mmapi_window_breaks_changed();
    var path = __mmapi_window_field_text("break_path");
    var raw = __mmapi_window_field_text("break_value");
    if (path == "") { __mmapi_window_say("Enter a Path"); return; }
    if (raw == "") { __mmapi_window_say("Enter a Value"); return; }
    // A condition is read by the agent every frame, so one on a path the
    // window does not read is never saved from here.
    if (__mmapi_window_path_open(path) == false) { return; }
    var loaded = __mmapi_window_break_valid(state.break_index);
    var value = undefined;
    if (loaded && raw == state.break_loaded_text) {
        // A value the user left alone is kept as it was. The field shows a long
        // value or a struct only in part, so reading its text back would change
        // the value of a breakpoint whose path, operator, or mode was edited.
        value = state.break_loaded_value;
    } else {
        value = __mmapi_window_read_value(raw);
        if (is_struct(value) && struct_exists(value, "$ref")) {
            value = __mmapi_window_resolve(value[$ "$ref"]);
            if (mmapi_debug_is_unresolved(value)) { __mmapi_window_say("Did not resolve: " + raw); return; }
        }
    }
    var breakpoints = __mmapi_debug_state().breakpoints;
    var note = "";
    if (loaded) {
        var bp = breakpoints[state.break_index];
        bp[$ "path"] = path;
        bp[$ "op"] = state.break_op;
        bp[$ "value"] = value;
        bp[$ "mode"] = state.break_mode;
        note = "Saved: break " + string(state.break_index);
    } else {
        array_push(breakpoints, { path: path, op: state.break_op, value: value, mode: state.break_mode, enabled: true });
        note = "Added: break " + string(array_length(breakpoints) - 1);
    }
    __mmapi_window_blur();
    __mmapi_window_break_reset_form();
    __mmapi_window_say(note);
    __mmapi_window_rebuild_breaks();
}

// The hook breakpoints of the Breaks tab.

function __mmapi_window_hook_break_valid(index) {
    var hooks = __mmapi_debug_state().hook_breakpoints;
    return index >= 0 && index < array_length(hooks) && is_struct(hooks[index]);
}

function __mmapi_window_hook_break_selected(index) {
    return __mmapi_window_state().hook_index == index;
}

function __mmapi_window_hook_break_enabled(index) {
    if (__mmapi_window_hook_break_valid(index) == false) { return false; }
    return __mmapi_debug_state().hook_breakpoints[index][$ "enabled"] != false;
}

// Whether the agent is paused at this hook's breakpoint. An entry that is
// switched off cannot have fired, so it never reads as the one.
function __mmapi_window_hook_break_active(index) {
    if (__mmapi_window_hook_break_enabled(index) == false) { return false; }
    var active = __mmapi_debug_state().active_break;
    if (active == undefined || active[$ "kind"] != "hook") { return false; }
    return active[$ "hook"] == __mmapi_debug_state().hook_breakpoints[index][$ "hook"];
}

// A tap loads the hook breakpoint into the form and shows the hook's fields.
function __mmapi_window_hook_break_tapped(index) {
    var state = __mmapi_window_state();
    if (__mmapi_window_rows_moved()) { return; }
    if (__mmapi_window_hook_break_valid(index) == false) { return; }
    __mmapi_window_break_reset_form();
    state.hook_index = index;
    state.hook_entry = __mmapi_debug_state().hook_breakpoints[index];
    state.break_kind = "hook";
    __mmapi_window_set_field("break_hook", string(__mmapi_debug_state().hook_breakpoints[index][$ "hook"]));
    __mmapi_window_show_break_kind();
    __mmapi_window_refresh_break_buttons();
    __mmapi_window_rest();
}

function __mmapi_window_hook_clear_tapped() {
    __mmapi_window_set_field("break_hook", "");
    __mmapi_window_blur();
    __mmapi_window_say("Hook cleared");
}

function __mmapi_window_hook_toggle_tapped() {
    var state = __mmapi_window_state();
    __mmapi_window_breaks_changed();
    if (__mmapi_window_hook_break_valid(state.hook_index) == false) { __mmapi_window_say(__mmapi_window_prompt("breaks")); return; }
    var entry = __mmapi_debug_state().hook_breakpoints[state.hook_index];
    entry[$ "enabled"] = (entry[$ "enabled"] == false);
    var word = "Disabled";
    if (entry[$ "enabled"]) { word = "Enabled"; }
    __mmapi_window_refresh_break_buttons();
    __mmapi_window_say(word + ": hook " + string(entry[$ "hook"]));
}

function __mmapi_window_hook_remove_tapped() {
    var state = __mmapi_window_state();
    __mmapi_window_breaks_changed();
    if (__mmapi_window_hook_break_valid(state.hook_index) == false) { __mmapi_window_say(__mmapi_window_prompt("breaks")); return; }
    var hooks = __mmapi_debug_state().hook_breakpoints;
    var removed = string(hooks[state.hook_index][$ "hook"]);
    array_delete(hooks, state.hook_index, 1);
    __mmapi_window_break_reset_form();
    __mmapi_window_say("Removed: hook " + removed);
    __mmapi_window_rebuild_breaks();
}

function __mmapi_window_hook_save_tapped() {
    __mmapi_window_breaks_changed();
    __mmapi_window_hook_save(__mmapi_window_field_text("break_hook"));
}

// Save renames the loaded hook breakpoint, or adds a new one when none is
// loaded. Any name is taken, since a mod may dispatch a hook of its own. A
// hook is given one breakpoint.
function __mmapi_window_hook_save(name) {
    var state = __mmapi_window_state();
    __mmapi_window_breaks_changed();
    name = string(name);
    if (name == "") { __mmapi_window_say("Enter a Hook"); return; }
    var hooks = __mmapi_debug_state().hook_breakpoints;
    var loaded = __mmapi_window_hook_break_valid(state.hook_index);
    for (var i = 0; i < array_length(hooks); i++) {
        if (i == state.hook_index || is_struct(hooks[i]) == false) { continue; }
        if (hooks[i][$ "hook"] == name) { __mmapi_window_say("Already set: hook " + name); return; }
    }
    var note = "";
    if (loaded) {
        hooks[state.hook_index][$ "hook"] = name;
        note = "Saved: hook " + name;
    } else {
        array_push(hooks, { hook: name, enabled: true });
        note = "Added: hook " + name;
    }
    __mmapi_window_blur();
    __mmapi_window_break_reset_form();
    __mmapi_window_say(note);
    __mmapi_window_rebuild_breaks();
}

// -- The Browse Tab ----------------------------------------------------

// Where Browse starts, as paths in name order. The list holds every name on
// the global scope that the agent lets a listing show. A name that holds
// undefined is left out, since the agent reads such a global as not there.
function __mmapi_window_browse_roots() {
    var roots = [];
    try {
        var names = struct_get_names(global);
        array_sort(names, true);
        for (var i = 0; i < array_length(names); i++) {
            var name = string(names[i]);
            if (__mmapi_debug_global_hidden(name)) { continue; }
            if (__mmapi_window_dotted_excluded(name)) { continue; }
            if (global[$ name] == undefined) { continue; }
            array_push(roots, "global." + name);
        }
    } catch (err) {
        roots = [];
    }
    return roots;
}

// Whether a key passes the Browse filter. The filter matches anywhere in the
// key and ignores case, and an empty filter passes every key.
function __mmapi_window_filter_match(key, filter) {
    if (filter == "") { return true; }
    return string_pos(string_lower(string(filter)), string_lower(string(key))) > 0;
}

function __mmapi_window_browse_selected(path) {
    return __mmapi_window_state().browse_selected == path;
}

// The Browse path of an instance, which is its pinned form under the name of
// its own object. Every reference to an instance opens this one path, so a
// variable that holds an instance leads to that instance's list and never to a
// longer path through it.
function __mmapi_window_instance_path(inst) {
    return __mmapi_debug_instance_name(inst) + "#" + __mmapi_debug_instance_label(inst);
}

// How a count of instances reads.
function __mmapi_window_count_text(count) {
    if (count == 1) { return "1 instance"; }
    return string(count) + " instances";
}

// Whether a Browse path is in the list of live instances. "instances" lists the
// objects that have one, and "instances.<object>" lists that object's instances.
// Neither can be a path into the game's data, which always starts at "global.".
function __mmapi_window_live_level(path) {
    return path == "instances" || string_copy(path, 1, 10) == "instances.";
}

// The entries Browse lists at its current path, before the filter. Each is
// { key, path, open, deep, kind, ref, text }. `path` is what a tap selects and
// `open` is where a second tap goes. `kind` says how the row's value is read.
// It is "" for a path the agent resolves, "live" for the row that leads to the
// live instances, "group" for an object with its count, and "instance" for one
// instance, whose `path` is its pinned form and which opens the list of its
// variables. `deep` is left undefined for a path the agent resolves, and the
// row finds out when it is built. A row whose value turns out to be an instance
// is given the kind "ref" there. It is "dotted" for a key no path reaches,
// which is one with a dot in it or an empty one, and its `ref` is the key.
function __mmapi_window_browse_entries() {
    var at = __mmapi_window_state().browse;
    var entries = [];
    if (at == "") {
        // The live instances are not a global. Their row leads the globals list.
        array_push(entries, { key: "instances", path: "instances", open: "instances", deep: true, kind: "live", ref: undefined, text: "" });
        var roots = __mmapi_window_browse_roots();
        for (var r = 0; r < array_length(roots); r++) {
            var root_key = string_delete(roots[r], 1, 7);
            if (__mmapi_window_key_unreachable(root_key)) {
                array_push(entries, { key: root_key, path: roots[r], open: roots[r], deep: false, kind: "dotted", ref: root_key, text: "" });
                continue;
            }
            array_push(entries, { key: root_key, path: roots[r], open: roots[r], deep: undefined, kind: "", ref: undefined, text: "" });
        }
        return entries;
    }
    if (at == "instances") {
        var groups = __mmapi_debug_live_objects();
        for (var g = 0; g < array_length(groups); g++) {
            var group = groups[g];
            array_push(entries, { key: group.name, path: group.name, open: "instances." + group.name, deep: true, kind: "group", ref: group.obj, text: "" });
        }
        return entries;
    }
    if (__mmapi_window_live_level(at)) {
        var name = string_delete(at, 1, 10);
        var obj = __mmapi_debug_object(name);
        if (obj == undefined) { return entries; }
        var instances = __mmapi_debug_instances_of(obj);
        for (var n = 0; n < array_length(instances); n++) {
            var label = __mmapi_debug_instance_label(instances[n]);
            array_push(entries, { key: string(n), path: name + "#" + label, open: name + "#" + label, deep: true, kind: "instance", ref: instances[n],
                text: __mmapi_debug_instance_name(instances[n]) + " #" + label });
        }
        return entries;
    }
    // The agent lists the keys, and it reads every path. A path the window
    // does not read lists nothing here.
    if (__mmapi_debug_path_hidden(at)) { return entries; }
    var keys = [];
    try {
        var listed = __mmapi_debug_keys_raw(at);
        if (is_array(listed)) { keys = listed; }
    } catch (err) { keys = []; }
    for (var k = 0; k < array_length(keys); k++) {
        var key = string(keys[k]);
        var child = at + "." + key;
        // A path is split at its dots, so no path reaches a key that has one
        // in it. Such a row reads its value through the list's own container
        // and the key, and it takes no watch, no Set, and no open.
        if (__mmapi_window_key_unreachable(key)) {
            array_push(entries, { key: key, path: child, open: child, deep: false, kind: "dotted", ref: key, text: "" });
            continue;
        }
        array_push(entries, { key: key, path: child, open: child, deep: undefined, kind: "", ref: undefined, text: "" });
    }
    return entries;
}

// Whether a global belongs to an excluded mod, with a dot in its name read as
// an underscore is. So a mod that keeps itself out of the listings keeps a
// name with a dot in it out as well.
function __mmapi_window_dotted_excluded(name) {
    return __mmapi_debug_global_excluded(string_replace_all(name, ".", "_"));
}

// Whether no path reaches a key. A path is split at its dots and holds no
// empty part, so a key with a dot in it and a key that is empty are both out
// of a path's reach.
function __mmapi_window_key_unreachable(key) {
    return key == "" || string_pos(".", key) > 0;
}

// The value at a key of the container Browse lists, read through the
// container and the key. It is how a key no path reaches is read. The globals
// list has no container to resolve, and reads the global scope itself.
function __mmapi_window_keyed_value(at, key) {
    if (at == "") {
        // A global of an excluded mod reads as not found here, as a path to
        // it does.
        if (__mmapi_window_dotted_excluded(key)) { return __mmapi_debug_state().unresolved; }
        var held = global[$ key];
        if (held == undefined) { return __mmapi_debug_state().unresolved; }
        return held;
    }
    var container = __mmapi_window_resolve(at);
    if (mmapi_debug_is_unresolved(container)) { return container; }
    return __mmapi_debug_member(container, key);
}

// The list at the current path, narrowed by the filter. A list is cut at the
// row cap with a note for the rest. Keys are read here, when the list is built,
// so a key that appears, goes away, or turns into a struct shows on the next
// visit, and so does an instance that is created or destroyed.
function __mmapi_window_rebuild_browse() {
    var state = __mmapi_window_state();
    var menu = state.menu;
    if (menu == undefined) { return; }
    var pal = state.pal;
    var scroller = __mmapi_window_new_list("browse");
    menu.browse_nodes = [];
    menu.browse_aligned = true;
    menu.browse_top_seen = -1;
    var filter = __mmapi_window_field_text("browse_filter");
    menu.browse_filter = filter;
    var at = state.browse;
    var live_level = __mmapi_window_live_level(at);
    // The globals list and the instance lists give the key a wider column,
    // since a global's or an object's name runs longer than a key.
    var wide = (at == "" || live_level);
    var key_w = 142;
    var value_x = 160;
    var value_w = 186;
    if (wide) {
        key_w = 196;
        value_x = 212;
        value_w = 132;
    }
    // The value head sits over the value column, which moves with the level.
    try {
        menu.heads[$ "browse"][1].set_x(value_x);
    } catch (err) { }
    var entries = __mmapi_window_browse_entries();
    var unfiltered = array_length(entries);
    if (filter != "") {
        var kept = [];
        for (var f = 0; f < unfiltered; f++) {
            if (__mmapi_window_filter_match(entries[f].key, filter)) { array_push(kept, entries[f]); }
        }
        entries = kept;
    }
    var total = array_length(entries);
    // The agent lists an array's first indices only, so with no filter the
    // array's own length is the real total.
    if (at != "" && live_level == false && filter == "") {
        try {
            var container = __mmapi_window_resolve(at);
            if (is_array(container)) { total = array_length(container); }
        } catch (err) { }
    }
    var shown = array_length(entries);
    if (shown > MMAPI_WINDOW_BROWSE_MAX) { shown = MMAPI_WINDOW_BROWSE_MAX; }
    // The instance whose variables are listed, when the path is one.
    var here = undefined;
    if (at != "" && live_level == false) {
        try {
            var listed_value = __mmapi_window_resolve(at);
            if (__mmapi_debug_is_instance(listed_value)) { here = listed_value; }
        } catch (err) { here = undefined; }
    }
    for (var i = 0; i < shown; i++) {
        var entry = entries[i];
        try {
            var deep = entry.deep;
            var open = entry.open;
            var kind = entry.kind;
            // A cyan key is an instance or a list of them.
            var cyan = (kind != "" && kind != "dotted");
            if (deep == undefined) {
                var value = __mmapi_window_resolve(entry.path);
                deep = is_struct(value) || is_array(value);
                // A variable that holds an instance opens that instance's own
                // list. One that holds the instance being listed, as `id`
                // does, has nowhere new to go and does not open.
                if (__mmapi_debug_is_instance(value)) {
                    cyan = true;
                    kind = "ref";
                    open = __mmapi_window_instance_path(value);
                    deep = (here == undefined || value != here);
                }
            }
            var key_row = __mmapi_window_row("browse", i % 2 == 1, __mmapi_window_browse_tapped, [entry.path, deep, open, kind], __mmapi_window_browse_selected, [entry.path]);
            if (cyan) {
                __mmapi_window_key_badge(key_row, __mmapi_window_elide_right(entry.key, key_w), pal.badge_cyan);
            } else if (deep) {
                __mmapi_window_key_badge(key_row, __mmapi_window_elide_right(entry.key, key_w), pal.badge_yellow);
            } else {
                __mmapi_window_row_text(key_row, __mmapi_window_elide_right(entry.key, key_w + 6), 6, key_w + 8, "ink");
            }
            var value_node = __mmapi_window_row_text(key_row, "", value_x, value_w, "muted");
            // A "ref" row is read through its path, like any variable.
            array_push(menu.browse_nodes, { path: entry.path, node: value_node, width: value_w - 2, summary: at == "", raw: undefined, y: key_row.get_y(),
                kind: entry.kind, ref: entry.ref, text: entry.text });
        } catch (err) {
            menu.browse_aligned = false;
            mmapi_warn_rate_limited("window:browse", MMAPI_WINDOW_MOD, "window: the Browse row " + entry.path + " failed to build: " + string(err));
        }
    }
    if (shown == 0) {
        var empty_note = "No keys here.";
        if (live_level) { empty_note = "No instances here."; }
        if (unfiltered > 0) { empty_note = "No keys match the filter."; }
        __mmapi_window_note_row("browse", empty_note);
    }
    if (total > shown) {
        __mmapi_window_note_row("browse", string(total - shown) + " more not shown");
    }
    __mmapi_window_finish_list(scroller);
    __mmapi_window_refresh_browse();
    __mmapi_window_refresh_browse_form();
}

// The list follows the filter as it is typed. It is rebuilt on a frame where
// the field's text differs from the filter the list was built with.
function __mmapi_window_follow_browse_filter() {
    var menu = __mmapi_window_state().menu;
    if (menu == undefined) { return; }
    if (__mmapi_window_field_text("browse_filter") != menu.browse_filter) { __mmapi_window_rebuild_browse(); }
}

// How far a tab's list is scrolled, in pixels from its top.
function __mmapi_window_list_top(tab) {
    var top = 0;
    try {
        top = __mmapi_window_state().menu.scrollers[$ tab].get_current_y();
    } catch (err) { top = 0; }
    return top;
}

// The height of a tab's list that is in view.
function __mmapi_window_list_view(tab) {
    var view = MMAPI_WINDOW_LIST_H;
    try {
        view = __mmapi_window_state().menu.scrollers[$ tab].view_height;
    } catch (err) { view = MMAPI_WINDOW_LIST_H; }
    return view;
}

// The run of row indices in view, with a row of margin at each end. Rows sit
// one step apart, so the run follows from the scroll offset.
function __mmapi_window_view_range(top, view, count) {
    var first = floor(top / MMAPI_WINDOW_ROW_STEP) - 1;
    if (first < 0) { first = 0; }
    var last = first + ceil(view / MMAPI_WINDOW_ROW_STEP) + 2;
    if (last > count - 1) { last = count - 1; }
    return { first: first, last: last };
}

// The Browse rows' values, re-read in place for the rows in view alone, so the
// cost does not grow with the list. A row's text is elided and set only when
// its encoded value changed.
function __mmapi_window_refresh_browse() {
    var menu = __mmapi_window_state().menu;
    if (menu == undefined) { return; }
    var nodes = menu.browse_nodes;
    var count = array_length(nodes);
    var top = __mmapi_window_list_top("browse");
    var view = __mmapi_window_list_view("browse");
    menu.browse_top_seen = top;
    // A row that failed to build leaves the entries out of step with the rows,
    // and then every entry is checked by its own position.
    var range = { first: 0, last: count - 1 };
    if (menu.browse_aligned) { range = __mmapi_window_view_range(top, view, count); }
    for (var i = range.first; i <= range.last; i++) {
        var entry = nodes[i];
        if (entry.y + MMAPI_WINDOW_ROW_H < top || entry.y > top + view) { continue; }
        try {
            var raw = "";
            if (entry.kind == "live") {
                raw = __mmapi_window_count_text(__mmapi_debug_live_count());
            } else if (entry.kind == "group") {
                raw = __mmapi_window_count_text(__mmapi_debug_instance_count(entry.ref));
            } else if (entry.kind == "instance") {
                raw = "<unresolved>";
                if (__mmapi_debug_instance_alive(entry.ref)) { raw = entry.text; }
            } else if (entry.kind == "dotted") {
                raw = __mmapi_window_value_text(__mmapi_window_keyed_value(__mmapi_window_state().browse, entry.ref));
            } else {
                var value = __mmapi_window_resolve(entry.path);
                if (entry.summary) { raw = __mmapi_window_summary(value); } else { raw = __mmapi_window_value_text(value); }
            }
            if (raw != entry.raw) {
                entry.raw = raw;
                entry.node.set_text(__mmapi_window_elide_right(raw, entry.width));
            }
        } catch (err) { }
    }
}

function __mmapi_window_refresh_browse_form() {
    var state = __mmapi_window_state();
    var menu = state.menu;
    if (menu == undefined) { return; }
    try {
        var at = "globals";
        if (state.browse != "") { at = state.browse; }
        if (menu.browse_label.get_text() != at) { menu.browse_label.set_text(at); }
        var picked = "nothing selected";
        if (state.browse_selected != "") { picked = __mmapi_window_elide_left(state.browse_selected, MMAPI_WINDOW_FORM_W); }
        if (menu.browse_selected_label.get_text() != picked) { menu.browse_selected_label.set_text(picked); }
    } catch (err) { }
}

function __mmapi_window_browse_go(path) {
    var state = __mmapi_window_state();
    state.browse = path;
    state.browse_selected = "";
    state.browse_deep = false;
    state.browse_open = "";
    state.browse_live = "";
    __mmapi_window_blur();
    __mmapi_window_set_field("browse_value", "");
    __mmapi_window_set_field("browse_filter", "");
    var where = path;
    if (where == "") { where = "globals"; }
    __mmapi_window_say("Browsing: " + where);
    __mmapi_window_rebuild_browse();
}

// A tap selects. A second tap on a selected key that opens goes to `open`, and
// the Open button does the same. `kind` is the entry's kind, kept for the
// buttons, which are locked for an instance, for a list of them, and for a key
// no path reaches.
function __mmapi_window_browse_tapped(path, deep, open, kind) {
    var state = __mmapi_window_state();
    if (deep && state.browse_selected == path) {
        __mmapi_window_browse_go(open);
        return;
    }
    state.browse_selected = path;
    state.browse_deep = deep;
    state.browse_open = open;
    state.browse_live = kind;
    __mmapi_window_refresh_browse_form();
    __mmapi_window_rest();
}

// Clear empties the filter along with the selection. A tap on the empty part
// of the list drops the selection alone.
function __mmapi_window_browse_reset_tapped() {
    __mmapi_window_blur();
    __mmapi_window_set_field("browse_filter", "");
    __mmapi_window_follow_browse_filter();
    __mmapi_window_clear_selection();
}

function __mmapi_window_browse_open_tapped() {
    var state = __mmapi_window_state();
    if (state.browse_selected == "" || state.browse_deep == false) { __mmapi_window_say("Select a Struct or Array"); return; }
    __mmapi_window_browse_go(state.browse_open);
}

// The path one level up. A top-level entry's parent is the globals list, which
// is the empty path.
function __mmapi_window_parent_path(path) {
    var dot = 0;
    for (var i = string_length(path); i >= 1; i--) {
        if (string_char_at(path, i) == ".") { dot = i; break; }
    }
    var parent = "";
    if (dot > 1) { parent = string_copy(path, 1, dot - 1); }
    if (parent == "global") { parent = ""; }
    // A pinned instance is listed under its object in the instances list.
    var hash = string_pos("#", path);
    if (dot == 0 && hash > 1) { parent = "instances." + string_copy(path, 1, hash - 1); }
    return parent;
}

function __mmapi_window_browse_up_tapped() {
    var state = __mmapi_window_state();
    if (state.browse == "") { return; }
    __mmapi_window_browse_go(__mmapi_window_parent_path(state.browse));
}

function __mmapi_window_browse_globals_tapped() {
    __mmapi_window_browse_go("");
}

// An instance is not a value to watch, and neither is a list of instances. A
// watch on one would show the engine's handle and nothing of the instance. So
// Watch is locked for those rows, and this refusal is for a press that gets
// past the lock. Opening the instance lists its variables, and Watch on one of
// those adds it like any other key.
function __mmapi_window_browse_watch_tapped() {
    var state = __mmapi_window_state();
    if (state.browse_selected == "") { __mmapi_window_say(__mmapi_window_prompt("browse")); return; }
    if (state.browse_live == "dotted") { __mmapi_window_say("Cannot watch: no path reaches this key"); return; }
    if (state.browse_live != "") { __mmapi_window_say("Cannot watch: instance"); return; }
    __mmapi_window_add_watch(state.browse_selected);
}

function __mmapi_window_browse_set_tapped() {
    var state = __mmapi_window_state();
    if (state.browse_selected == "") { __mmapi_window_say(__mmapi_window_prompt("browse")); return; }
    if (state.browse_live == "dotted") { __mmapi_window_say("Cannot set: no path reaches this key"); return; }
    if (state.browse_live != "") { __mmapi_window_say("Cannot set: instance"); return; }
    if (state.browse_deep) { __mmapi_window_say("Cannot set: struct or array"); return; }
    if (__mmapi_window_apply_set(state.browse_selected, __mmapi_window_field_text("browse_value"))) {
        __mmapi_window_blur();
        __mmapi_window_set_field("browse_value", "");
        __mmapi_window_rebuild_browse();
        __mmapi_window_refresh_watches();
    }
}

// -- The Call Tab ------------------------------------------------------

function __mmapi_window_arg_text(d) {
    if (is_struct(d) == false) { return string(d); }
    var text = string(d[$ "name"]);
    if (d[$ "type"] != undefined) { text += ":" + string(d.type); }
    return text;
}

// A declared argument with a default, or one marked optional, may be left
// empty. The console takes the same two marks.
function __mmapi_window_arg_required(d) {
    if (is_struct(d) == false) { return true; }
    return d[$ "default"] == undefined && d[$ "optional"] != true;
}

// What an argument that was given no value passes. It is the declared default,
// which is undefined when the argument declares none.
function __mmapi_window_arg_default(d) {
    if (is_struct(d) == false) { return undefined; }
    return d[$ "default"];
}

// The placeholder of an argument's field. It shows the default an empty field
// passes, or says that the argument may be left empty.
function __mmapi_window_arg_ghost(d) {
    if (is_struct(d) == false) { return ""; }
    var value = d[$ "default"];
    if (value != undefined) {
        if (is_string(value)) { return "default " + value; }
        return "default " + __mmapi_window_value_text(value);
    }
    if (d[$ "optional"] == true) { return "optional"; }
    return "";
}

// An unquoted value typed for a declared argument. null and an @path mean what
// they mean in every value field. Any other value is coerced by the declared
// type as the console coerces it, so a function gets the same value from
// either surface. An argument that declares no type is read as a literal.
function __mmapi_window_arg_plain(d, text) {
    if (text == "null" || text == "undefined") { return undefined; }
    if (string_length(text) > 1 && string_char_at(text, 1) == "@") { return mmapi_console_parse_value(text); }
    var kind = undefined;
    if (is_struct(d)) { kind = d[$ "type"]; }
    return __mmapi_console_coerce(text, kind);
}

// The value one labeled field stands for. An empty field passes the argument's
// default, and a value in double quotes is text, as in every value field.
function __mmapi_window_field_value(d, raw) {
    raw = string(raw);
    if (raw == "") { return __mmapi_window_arg_default(d); }
    if (__mmapi_window_is_quoted(raw)) { return string_copy(raw, 2, string_length(raw) - 2); }
    return __mmapi_window_arg_plain(d, raw);
}

// The selected function's declared arguments.
function __mmapi_window_call_args() {
    var state = __mmapi_window_state();
    if (state.call == "") { return []; }
    var record = __mmapi_debug_state().fns[$ state.call];
    if (record == undefined) { return []; }
    if (is_array(record[$ "args"])) { return record.args; }
    return [];
}

// How the form takes arguments for a count of declared ones. "fields" is one
// labeled field each, for one to four. "line" is a single line of values, for
// a function that declares none, which says nothing about whether it takes
// any, and for one that declares more than four.
function __mmapi_window_call_mode(declared) {
    if (declared >= 1 && declared <= 4) { return "fields"; }
    return "line";
}

// A line of arguments split on spaces. Double quotes keep a phrase whole and
// are dropped, so "two words" is one value and "" is an empty text. Each piece
// says whether it was quoted, since a quoted piece stays text whatever it
// looks like.
function __mmapi_window_split_args(line) {
    line = string(line);
    var out = [];
    var piece = "";
    var open = false;
    var quoted = false;
    var in_quote = false;
    var len = string_length(line);
    for (var i = 1; i <= len; i++) {
        var ch = string_char_at(line, i);
        if (ch == "\"") {
            in_quote = (in_quote == false);
            open = true;
            quoted = true;
            continue;
        }
        if (ch == " " && in_quote == false) {
            if (open) { array_push(out, { text: piece, quoted: quoted }); }
            piece = "";
            open = false;
            quoted = false;
            continue;
        }
        piece += ch;
        open = true;
    }
    if (open) { array_push(out, { text: piece, quoted: quoted }); }
    return out;
}

// The values a line of arguments stands for. A quoted piece is text. Any other
// piece is read by the type of the argument declared at its place, and as the
// console reads a literal when no argument is declared there. A declared
// argument the line does not reach passes its default, so the function gets one
// value for each declared argument, as it does from the console.
function __mmapi_window_line_values(line, args) {
    if (is_array(args) == false) { args = []; }
    var declared = array_length(args);
    var pieces = __mmapi_window_split_args(line);
    var values = [];
    for (var i = 0; i < array_length(pieces); i++) {
        if (pieces[i].quoted) {
            array_push(values, pieces[i].text);
        } else if (i < declared) {
            array_push(values, __mmapi_window_arg_plain(args[i], pieces[i].text));
        } else {
            array_push(values, mmapi_console_parse_value(pieces[i].text));
        }
    }
    for (var j = array_length(pieces); j < declared; j++) {
        array_push(values, __mmapi_window_arg_default(args[j]));
    }
    return values;
}

// How many values a line must hold, which is every argument up to the last
// required one.
function __mmapi_window_args_needed(args) {
    var need = 0;
    for (var i = 0; i < array_length(args); i++) {
        if (__mmapi_window_arg_required(args[i])) { need = i + 1; }
    }
    return need;
}

function __mmapi_window_call_ready() {
    var state = __mmapi_window_state();
    if (state.call == "") { return false; }
    var args = __mmapi_window_call_args();
    var count = array_length(args);
    if (__mmapi_window_call_mode(count) == "line") {
        var need = __mmapi_window_args_needed(args);
        if (need == 0) { return true; }
        return array_length(__mmapi_window_split_args(__mmapi_window_field_text("arg0"))) >= need;
    }
    for (var i = 0; i < count; i++) {
        if (__mmapi_window_arg_required(args[i]) && __mmapi_window_field_text("arg" + string(i)) == "") { return false; }
    }
    return true;
}

function __mmapi_window_call_is_selected(name) {
    return __mmapi_window_state().call == name;
}

// A mod can register a function while the window is open, or register one
// again with another description or other arguments, which makes a new record
// of it. The rows are built again when the registry is no longer the one they
// were built from, and the form of the selected function is laid out again
// from its new record, or rests when the function is gone.
function __mmapi_window_calls_changed() {
    var state = __mmapi_window_state();
    if (__mmapi_debug_state().fns_rev == state.calls_rev) { return; }
    __mmapi_window_rebuild_calls();
    if (state.call == "") { return; }
    var record = __mmapi_debug_state().fns[$ state.call];
    if (record == undefined) {
        state.call = "";
        state.call_record = undefined;
        __mmapi_window_call_reset_form();
        return;
    }
    // Another function's registration leaves this one's form, and what is
    // typed into it, as it is.
    if (record != state.call_record) { __mmapi_window_call_selected(state.call); }
}

function __mmapi_window_rebuild_calls() {
    var menu = __mmapi_window_state().menu;
    __mmapi_window_state().calls_rev = __mmapi_debug_state().fns_rev;
    if (menu == undefined) { return; }
    var scroller = __mmapi_window_new_list("call");
    var fns = __mmapi_debug_state().fns;
    var names = struct_get_names(fns);
    array_sort(names, true);
    for (var i = 0; i < array_length(names); i++) {
        var record = fns[$ names[i]];
        var row = __mmapi_window_row("call", i % 2 == 1, __mmapi_window_call_selected, [names[i]], __mmapi_window_call_is_selected, [names[i]]);
        __mmapi_window_row_text(row, __mmapi_window_elide_right(names[i], 218), 6, 220, "ink");
        __mmapi_window_row_text(row, __mmapi_window_elide_right(string(record[$ "mod_name"]), 118), 230, 120, "muted");
    }
    if (array_length(names) == 0) {
        __mmapi_window_note_row("call", "No functions registered.");
    }
    __mmapi_window_finish_list(scroller);
}

// A tap on a function fills the form for it.
function __mmapi_window_call_selected(name) {
    var state = __mmapi_window_state();
    var menu = state.menu;
    if (menu == undefined) { return; }
    state.call = name;
    state.call_record = __mmapi_debug_state().fns[$ name];
    var args = __mmapi_window_call_args();
    var description = "";
    var record = __mmapi_debug_state().fns[$ name];
    if (record != undefined && record[$ "description"] != undefined) { description = string(record.description); }
    if (description == "") { description = "no description"; }
    var name_lines = __mmapi_window_wrap(name, MMAPI_WINDOW_FORM_W, 3);
    var desc_lines = __mmapi_window_wrap(description, MMAPI_WINDOW_FORM_W, 4);
    try {
        menu.call_name.set_text(__mmapi_window_join_lines(name_lines));
        __mmapi_window_style(menu.call_name, "ink");
        menu.call_label.set_text(__mmapi_window_join_lines(desc_lines));
    } catch (err) { }
    __mmapi_window_blur();
    var declared = array_length(args);
    var mode = __mmapi_window_call_mode(declared);
    var field_count = 1;
    if (mode == "fields") { field_count = declared; }
    for (var i = 0; i < 4; i++) {
        var kind = "arg" + string(i);
        __mmapi_window_set_field(kind, "");
        var present = (i < field_count);
        var label = "";
        // The line's placeholder says how to fill it. A labeled field's shows
        // what the field passes when it is left empty.
        var ghost = "";
        if (present) {
            label = "Arguments";
            ghost = "values separated by spaces";
            if (mode == "fields") {
                label = __mmapi_window_arg_text(args[i]);
                ghost = __mmapi_window_arg_ghost(args[i]);
            }
        }
        var room = menu.clip_w[$ kind];
        if (room != undefined) { ghost = __mmapi_window_elide_right(ghost, room); }
        __mmapi_window_set_placeholder(kind, ghost);
        try {
            menu.arg_labels[i].set_text(label);
            menu.arg_labels[i].set_enabled(present);
            menu.plates[$ kind].set_enabled(present);
        } catch (err) { }
    }
    // More than four declared arguments are listed above the line, in order.
    var sig_lines = [];
    if (mode == "line" && declared > 0) {
        var sig = "";
        for (var d = 0; d < declared; d++) {
            if (d > 0) { sig += ", "; }
            sig += __mmapi_window_arg_text(args[d]);
        }
        sig_lines = __mmapi_window_wrap(sig, MMAPI_WINDOW_FORM_W, 4);
    }
    var hint = "The Call button is disabled until every required argument has a value.";
    if (mode == "line" && declared == 0) {
        hint = "This function declares no arguments. Enter any it takes separated by spaces, with double quotes around a value that contains spaces.";
    } else if (mode == "line") {
        hint = "Enter the arguments in the order shown, separated by spaces, with double quotes around a value that contains spaces. The Call button is disabled until every required argument has a value.";
    }
    var hint_lines = __mmapi_window_wrap(hint, MMAPI_WINDOW_FORM_W, 6);
    try {
        menu.call_sig.set_text(__mmapi_window_join_lines(sig_lines));
        menu.call_hint.set_text(__mmapi_window_join_lines(hint_lines));
    } catch (err) { }
    __mmapi_window_call_layout(array_length(name_lines), array_length(desc_lines), array_length(sig_lines), field_count, array_length(hint_lines));
    __mmapi_window_rest();
}

// The Call form packs downward. The name comes first, then the description, the
// declared arguments when they are listed, one field per shown argument or the
// single line, the buttons, and the hint. Nothing holds room it does not use,
// and the hint gives way when the rest leaves no room for it.
function __mmapi_window_call_layout(name_lines, desc_lines, sig_lines, field_count, hint_lines) {
    var menu = __mmapi_window_state().menu;
    if (menu == undefined) { return; }
    try {
        var top = 20 + name_lines * MMAPI_WINDOW_LINE_H;
        menu.call_label.set_y(top);
        top += desc_lines * MMAPI_WINDOW_LINE_H;
        if (desc_lines > 0) { top += 4; }
        menu.call_sig.set_y(top);
        menu.call_sig.set_enabled(sig_lines > 0);
        if (sig_lines > 0) { top += sig_lines * MMAPI_WINDOW_LINE_H + 4; }
        for (var i = 0; i < 4; i++) {
            if (i >= field_count) { continue; }
            menu.arg_labels[i].set_y(top);
            menu.plates[$ "arg" + string(i)].set_y(top + 10);
            top += 28;
        }
        top += 4;
        menu.buttons[$ "call_run"].set_y(top);
        menu.buttons[$ "call_clear"].set_y(top);
        top += 26;
        menu.call_hint.set_y(top);
        menu.call_hint.set_enabled(top + hint_lines * MMAPI_WINDOW_LINE_H <= MMAPI_WINDOW_BODY_H);
    } catch (err) { }
}

// The form's resting state, with no function, no description, and no fields.
function __mmapi_window_call_reset_form() {
    var state = __mmapi_window_state();
    var menu = state.menu;
    if (menu == undefined) { return; }
    state.call = "";
    try {
        menu.call_name.set_text("tap a function");
        __mmapi_window_style(menu.call_name, "faint");
        menu.call_label.set_text("");
    } catch (err) { }
    for (var i = 0; i < 4; i++) {
        var kind = "arg" + string(i);
        __mmapi_window_set_field(kind, "");
        __mmapi_window_set_placeholder(kind, "");
        try {
            menu.arg_labels[i].set_enabled(false);
            menu.plates[$ kind].set_enabled(false);
        } catch (err) { }
    }
    var hint_lines = __mmapi_window_wrap("The Call button is disabled until every required argument has a value.", MMAPI_WINDOW_FORM_W, 6);
    try {
        menu.call_sig.set_text("");
        menu.call_hint.set_text(__mmapi_window_join_lines(hint_lines));
    } catch (err) { }
    __mmapi_window_call_layout(1, 0, 0, 0, array_length(hint_lines));
}

function __mmapi_window_call_clear_tapped() {
    for (var i = 0; i < 4; i++) { __mmapi_window_set_field("arg" + string(i), ""); }
    __mmapi_window_blur();
    __mmapi_window_say("Arguments cleared");
}

// Runs the selected function through the agent, so the call is logged and
// kept as the agent's last call like any other. The result lands in the
// footer, and the log holds it up to the agent's limit of 4,000 characters.
// An error lands in the footer as its message, and the log and the agent's
// record hold its backtrace.
function __mmapi_window_call_tapped() {
    var state = __mmapi_window_state();
    if (state.call == "") { __mmapi_window_say(__mmapi_window_prompt("call")); return; }
    if (__mmapi_window_call_ready() == false) { __mmapi_window_say("Enter the Required Arguments"); return; }
    var args = __mmapi_window_call_args();
    var count = array_length(args);
    var call_args = [];
    if (__mmapi_window_call_mode(count) == "line") {
        call_args = __mmapi_window_line_values(__mmapi_window_field_text("arg0"), args);
    } else {
        for (var i = 0; i < count; i++) {
            array_push(call_args, __mmapi_window_field_value(args[i], __mmapi_window_field_text("arg" + string(i))));
        }
    }
    __mmapi_window_blur();
    try {
        __mmapi_debug_apply_call({ fn: state.call, args: __mmapi_window_seal_refs(call_args) });
        __mmapi_debug_flush_call_log();
    } catch (err) {
        __mmapi_window_say("Call failed: " + string(err));
        return;
    }
    var last = __mmapi_debug_state().last_call;
    if (last == undefined) {
        __mmapi_window_say("Nothing ran: " + state.call);
    } else if (last[$ "error"] != undefined) {
        // The record holds the engine's text, which is quoted and carries the
        // backtrace. The footer shows the message it stands for.
        __mmapi_window_say("Call error: " + state.call + ": " + __mmapi_debug_error_display(last.error));
    } else {
        __mmapi_window_say("Called: " + state.call + " -> " + __mmapi_window_value_text(last[$ "result"]));
    }
    __mmapi_window_refresh_watches();
}

// -- The Stack Tab -----------------------------------------------------
// The call stack of the break the agent sits at, the innermost call first. The
// agent captured it when the break fired, since the game is paused between
// frames and has no stack of its own by then. A break on a condition and a
// manual pause have none. A row is an owner, a file, and a line. The form
// names the break and the selected row, and runs the game on to a hook.

// The rows of the active break's stack, or undefined when it has none.
function __mmapi_window_stack_rows() {
    var active = __mmapi_debug_state().active_break;
    if (is_struct(active) == false) { return undefined; }
    var rows = active[$ "stack"];
    if (is_array(rows) == false || array_length(rows) == 0) { return undefined; }
    return rows;
}

// The row at an index, or undefined when there is none or it is hidden.
function __mmapi_window_stack_row(index) {
    var rows = __mmapi_window_stack_rows();
    if (is_array(rows) == false || index < 0 || index >= array_length(rows)) { return undefined; }
    var row = rows[index];
    if (is_struct(row) == false || row[$ "path"] == undefined) { return undefined; }
    return row;
}

function __mmapi_window_stack_selected(index) {
    return __mmapi_window_state().stack_index == index;
}

// The box color an owner's name sits on, or undefined for a plain name. The
// framework is cyan and a mod is green. The game is plain, and so is an owner
// that could not be told.
function __mmapi_window_owner_color(owner) {
    var pal = __mmapi_window_pal();
    if (owner == "mmapi") { return pal.badge_cyan; }
    if (owner == undefined || owner == "game" || owner == "unknown") { return undefined; }
    return pal.badge_green;
}

// The two lines an empty list shows. No stack is captured in a session where
// an excluded mod's folder could not be read, and the second line says so. A
// break on a hook, an error, or a label should carry a stack, so one with no
// rows says that its stack could not be read. A condition's break always has a
// path, and those three never do.
function __mmapi_window_stack_note() {
    var hidden = global[$ "__mmapi_debug_hidden"];
    if (hidden != undefined && hidden[$ "stack_off"] == true) {
        return ["No call stack.", "An excluded mod's folder could not be read this session."];
    }
    var active = __mmapi_debug_state().active_break;
    if (is_struct(active) && active[$ "path"] == undefined) {
        return ["No call stack.", "This break's call stack could not be read."];
    }
    return ["No call stack.", "A condition breakpoint and a manual pause produce none."];
}

// A text that tells what the tab shows from what it should show. It is the
// break in words, its frame, how many rows its stack has, and where the first
// row is.
function __mmapi_window_stack_signature() {
    var active = __mmapi_debug_state().active_break;
    if (is_struct(active) == false) { return "none"; }
    var text = __mmapi_window_break_text(active) + "|" + string(active[$ "game_frame"]);
    var rows = __mmapi_window_stack_rows();
    if (is_array(rows) == false) { return text + "|0"; }
    text += "|" + string(array_length(rows));
    if (is_struct(rows[0])) { text += "|" + string(rows[0][$ "path"]) + ":" + string(rows[0][$ "line"]); }
    return text;
}

function __mmapi_window_rebuild_stack() {
    var state = __mmapi_window_state();
    var menu = state.menu;
    if (menu == undefined) { return; }
    var pal = state.pal;
    var scroller = __mmapi_window_new_list("stack");
    menu.stack_sig = __mmapi_window_stack_signature();
    state.stack_index = -1;
    state.stack_selected = "";
    var rows = __mmapi_window_stack_rows();
    var count = 0;
    if (is_array(rows)) { count = array_length(rows); }
    for (var i = 0; i < count; i++) {
        var entry = rows[i];
        var alt = (i % 2 == 1);
        if (is_struct(entry) == false || entry[$ "path"] == undefined) {
            // A hidden frame keeps its place in the list and shows nothing
            // else. It takes no tap.
            var blank = scroller.new_element(MMAPI_WINDOW_ROW_H);
            var base = pal.panel;
            if (alt) { base = pal.panel2; }
            __mmapi_window_flatten(blank, base);
            __mmapi_window_row_text(blank, string(i), 6, 14, "muted");
            __mmapi_window_row_text(blank, "hidden", 25, 120, "faint");
            continue;
        }
        var row = __mmapi_window_row("stack", alt, __mmapi_window_stack_tapped, [i], __mmapi_window_stack_selected, [i]);
        __mmapi_window_row_text(row, string(i), 6, 14, "muted");
        var owner = __mmapi_window_elide_right(string(entry[$ "owner"]), 114);
        var color = __mmapi_window_owner_color(entry[$ "owner"]);
        if (color != undefined) {
            __mmapi_window_word_badge(row, owner, 22, color);
        } else {
            __mmapi_window_row_text(row, owner, 25, 120, "muted");
        }
        __mmapi_window_row_text(row, __mmapi_window_elide_right(__mmapi_stack_file_name(entry[$ "path"]), 156), 150, 158, "ink");
        __mmapi_window_row_text(row, string(entry[$ "line"]), 314, 40, "muted");
    }
    if (count == 0) {
        var note = __mmapi_window_stack_note();
        for (var n = 0; n < array_length(note); n++) {
            __mmapi_window_note_row("stack", note[n]);
        }
    }
    __mmapi_window_finish_list(scroller);
    // A break that came from a hook puts the hook's name in the Hook field,
    // unless a name typed there is waiting.
    var active = __mmapi_debug_state().active_break;
    if (is_struct(active) && active[$ "hook"] != undefined) {
        var typed = __mmapi_window_field_text("stack_hook");
        if (typed == "" || typed == state.stack_hook_auto) {
            state.stack_hook_auto = string(active[$ "hook"]);
            __mmapi_window_set_field("stack_hook", state.stack_hook_auto);
        }
    }
    __mmapi_window_refresh_stack_form();
}

// The list is built when the window opens, and again when what it shows is no
// longer what the agent sits at. A footer that named the selected row returns
// to the tab's prompt, since the row is gone.
function __mmapi_window_stack_changed() {
    var state = __mmapi_window_state();
    var menu = state.menu;
    if (menu == undefined) { return; }
    if (menu.stack_sig == __mmapi_window_stack_signature()) { return; }
    var named = (state.stack_selected != "" && state.last_action == __mmapi_window_rest_text("stack"));
    __mmapi_window_rebuild_stack();
    if (named) { __mmapi_window_rest(); }
}

// Places the form under the break's own text, which takes one line or two. A
// break on an error has a Message block of one to three lines, and no other
// break has one. The selected row's folder takes one line, or as many as
// three. Everything under each moves down a line for each line more. At the
// most of all three the last button still ends inside the form, and the help
// text is put away whenever the form has no room left for it.
function __mmapi_window_stack_layout(break_lines, message_lines, folder_lines) {
    var menu = __mmapi_window_state().menu;
    if (menu == undefined) { return; }
    try {
        var top = 20 + break_lines * MMAPI_WINDOW_LINE_H + 11;
        menu.stack_frame_label.set_y(top);
        menu.stack_frame.set_y(top + 10);
        top += 34;
        var has_message = (message_lines > 0);
        if (menu.stack_message_label.get_enabled() != has_message) { menu.stack_message_label.set_enabled(has_message); }
        if (menu.stack_message.get_enabled() != has_message) { menu.stack_message.set_enabled(has_message); }
        if (has_message) {
            menu.stack_message_label.set_y(top);
            menu.stack_message.set_y(top + 10);
            top += 10 + message_lines * MMAPI_WINDOW_LINE_H + 11;
        }
        menu.stack_selected_label.set_y(top);
        menu.stack_folder.set_y(top + 10);
        top += 10 + folder_lines * MMAPI_WINDOW_LINE_H;
        menu.stack_file.set_y(top);
        top += 23;
        menu.stack_hook_label.set_y(top);
        menu.plates[$ "stack_hook"].set_y(top + 10);
        menu.buttons[$ "stack_hook_clear"].set_y(top + 10);
        menu.buttons[$ "stack_run_hook"].set_y(top + 34);
        menu.stack_help.set_y(top + 66);
        var help_fits = (top + 66 + 2 * MMAPI_WINDOW_LINE_H <= MMAPI_WINDOW_BODY_H);
        if (menu.stack_help.get_enabled() != help_fits) { menu.stack_help.set_enabled(help_fits); }
    } catch (err) { }
}

// The lines of a break's own text in the form. A long one wraps to a second
// line and is cut there.
function __mmapi_window_stack_break_lines(active) {
    if (is_struct(active) == false) { return ["none"]; }
    var lines = __mmapi_window_wrap(__mmapi_window_break_text(active), MMAPI_WINDOW_FORM_W, 2);
    if (array_length(lines) == 0) { lines = [""]; }
    return lines;
}

// The lines of the Message block for a break, which only a break on an error
// has. An error with no text still gets a line, so the block shows.
function __mmapi_window_stack_message(active) {
    if (is_struct(active) == false || active[$ "kind"] != "error") { return []; }
    var lines = __mmapi_window_wrap(string(active[$ "message"]), MMAPI_WINDOW_FORM_W, 3);
    if (array_length(lines) == 0) { lines = ["(no message)"]; }
    return lines;
}

// The form's texts for the break and for the selected row. The row's path is
// shown whole, its folder first, wrapped after a slash, and then its file with
// the line.
function __mmapi_window_refresh_stack_form() {
    var state = __mmapi_window_state();
    var menu = state.menu;
    if (menu == undefined) { return; }
    var active = __mmapi_debug_state().active_break;
    var what_lines = __mmapi_window_stack_break_lines(active);
    var what = __mmapi_window_join_lines(what_lines);
    var what_style = "faint";
    var frame = "";
    if (is_struct(active)) {
        what_style = "ink";
        if (active[$ "game_frame"] != undefined) { frame = string(active[$ "game_frame"]); }
    }
    var folder_lines = ["nothing selected"];
    var folder_style = "faint";
    var file = "";
    var row = __mmapi_window_stack_row(state.stack_index);
    if (is_struct(row)) {
        var path = string(row[$ "path"]);
        var name = __mmapi_stack_file_name(path);
        folder_lines = __mmapi_window_wrap_at(string_copy(path, 1, string_length(path) - string_length(name)), MMAPI_WINDOW_FORM_W, 3, "/");
        if (array_length(folder_lines) == 0) { folder_lines = [""]; }
        folder_style = "muted";
        file = __mmapi_window_elide_right(name + ":" + string(row[$ "line"]), MMAPI_WINDOW_FORM_W);
    }
    var folder = __mmapi_window_join_lines(folder_lines);
    var message_lines = __mmapi_window_stack_message(active);
    var message = __mmapi_window_join_lines(message_lines);
    __mmapi_window_stack_layout(array_length(what_lines), array_length(message_lines), array_length(folder_lines));
    try {
        if (menu.stack_message.get_text() != message) { menu.stack_message.set_text(message); }
        if (menu.stack_break.get_text() != what) { menu.stack_break.set_text(what); }
        __mmapi_window_style(menu.stack_break, what_style);
        if (menu.stack_frame.get_text() != frame) { menu.stack_frame.set_text(frame); }
        if (menu.stack_folder.get_text() != folder) { menu.stack_folder.set_text(folder); }
        __mmapi_window_style(menu.stack_folder, folder_style);
        if (menu.stack_file.get_text() != file) { menu.stack_file.set_text(file); }
    } catch (err) { }
}

// A tap selects the row. A hidden row takes none.
function __mmapi_window_stack_tapped(index) {
    var state = __mmapi_window_state();
    var row = __mmapi_window_stack_row(index);
    if (is_struct(row) == false) { return; }
    state.stack_index = index;
    state.stack_selected = string(row[$ "path"]) + ":" + string(row[$ "line"]);
    __mmapi_window_refresh_stack_form();
    __mmapi_window_rest();
}

function __mmapi_window_stack_hook_clear_tapped() {
    __mmapi_window_set_field("stack_hook", "");
    __mmapi_window_blur();
    __mmapi_window_say("Hook cleared");
}

function __mmapi_window_run_hook_tapped() {
    __mmapi_window_run_to_hook(__mmapi_window_field_text("stack_hook"));
}

// Run to hook resumes the game until the named hook is next dispatched. It
// adds a hook breakpoint that fires once. A hook that already has a
// breakpoint switched on stops the game there anyway, so nothing is added for
// it. An entry that fired once and is still listed, because the game sits at
// its break, is spent and goes first, so a run to the same hook gets a fresh
// one. Returns whether the run started.
function __mmapi_window_run_to_hook(name) {
    name = string(name);
    if (name == "") {
        __mmapi_window_say("Enter a Hook");
        return false;
    }
    if (__mmapi_window_agent_off()) { return false; }
    var debug = __mmapi_debug_state();
    __mmapi_debug_drop_spent_once(debug);
    var hooks = debug.hook_breakpoints;
    var armed = false;
    for (var i = 0; i < array_length(hooks); i++) {
        if (is_struct(hooks[i]) && hooks[i][$ "hook"] == name && hooks[i][$ "enabled"] != false) { armed = true; }
    }
    if (armed == false) { array_push(hooks, { hook: name, enabled: true, once: true }); }
    __mmapi_window_blur();
    __mmapi_debug_request_resume(debug);
    __mmapi_window_say("Running to: hook " + name);
    return true;
}

// -- The Title Band And The Footer -------------------------------------

// The window's buttons ask the agent's pass, which does not run while the
// agent is switched off. The window closes on the next frame then, and a
// button pressed before that says so and asks for nothing.
function __mmapi_window_agent_off() {
    if (__mmapi_debug_state().enabled == true) { return false; }
    __mmapi_window_say("The agent is off");
    return true;
}

function __mmapi_window_pause_tapped() {
    if (__mmapi_window_agent_off()) { return; }
    var debug = __mmapi_debug_state();
    if (__mmapi_debug_sits_paused(debug)) {
        __mmapi_debug_request_resume(debug);
        __mmapi_window_say("Resumed");
    } else {
        debug.paused = true;
        debug.step_request = false;
        debug.resume_request = false;
        __mmapi_window_say("Paused: game_frame " + string(debug.game_frame));
    }
}

// Step pauses the agent when it is running, then asks for one frame.
function __mmapi_window_step_tapped() {
    if (__mmapi_window_agent_off()) { return; }
    var debug = __mmapi_debug_state();
    if (debug.paused == false) { debug.paused = true; }
    __mmapi_debug_request_step(debug);
    __mmapi_window_say("Stepped: game_frame " + string(debug.game_frame) + " -> " + string(debug.game_frame + 1));
}

// The installer release that built the archive, the one the title screen
// shows. A build without the stamp shows the bare name.
function __mmapi_window_version_text() {
    var version = global[$ "__mmapi_installer_version"];
    if (version == undefined) { return "MMAPI"; }
    return "MMAPI v" + string(version);
}

// A break in words. It is a hook's name, a condition, a label, or the mod
// that threw and where. The footer and the Stack tab both show it.
function __mmapi_window_break_text(active) {
    if (is_struct(active) == false) { return ""; }
    if (active[$ "kind"] == "error") { return __mmapi_debug_error_break_text(active); }
    if (active[$ "kind"] == "hook") { return "hook " + string(active[$ "hook"]); }
    if (active[$ "path"] != undefined) {
        return string(active[$ "path"]) + " " + string(active[$ "op"]) + " " + __mmapi_window_value_text(active[$ "value"]);
    }
    return string(active[$ "label"]);
}

// The title band's state and the footer. The state badge and the Pause button
// follow the agent. The footer's left text is the last action. While the agent
// is paused at a break, the break shows there in its place, as white text on a
// red box sized to the text.
function __mmapi_window_refresh_footer() {
    var state = __mmapi_window_state();
    var menu = state.menu;
    if (menu == undefined) { return; }
    var pal = state.pal;
    var debug = __mmapi_debug_state();
    try {
        var pause_label = "Pause";
        var pause_kind = "warn";
        var word = "running";
        var color = pal.badge_green;
        // A resume that was asked for is shown as made. The agent's next pass
        // makes it, and the footer is not written again for some frames.
        var sits_paused = __mmapi_debug_sits_paused(debug);
        if (sits_paused) {
            pause_label = "Resume";
            pause_kind = "go";
            word = "paused";
            color = pal.badge_red;
        }
        __mmapi_window_set_button_label("pause", pause_label);
        var pause_box = menu.buttons[$ "pause"];
        pause_box[$ "kind"] = pause_kind;
        if (menu.state_badge.label_node.get_text() != word) { menu.state_badge.label_node.set_text(word); }
        __mmapi_window_style(menu.state_badge.label_node, "ink");
        menu.state_badge.set_color(color);
        var left_text = __mmapi_window_elide_right(state.last_action, 440);
        if (menu.footer_left.get_text() != left_text) { menu.footer_left.set_text(left_text); }
        var alert = "";
        var active = debug.active_break;
        if (active != undefined && sits_paused) { alert = "BREAK: " + __mmapi_window_break_text(active); }
        var show_alert = (alert != "");
        if (menu.footer_left.get_enabled() == show_alert) { menu.footer_left.set_enabled(show_alert == false); }
        if (menu.footer_alert.get_enabled() != show_alert) { menu.footer_alert.set_enabled(show_alert); }
        if (menu.footer_alert_box.get_enabled() != show_alert) { menu.footer_alert_box.set_enabled(show_alert); }
        if (show_alert) {
            var alert_text = __mmapi_window_elide_right(alert, 430);
            if (menu.footer_alert.get_text() != alert_text) {
                menu.footer_alert.set_text(alert_text);
                menu.footer_alert_box.set_size(ceil(__mmapi_window_text_w(alert_text)) + 8, 16);
            }
        }
    } catch (err) { }
}

// Every form button is locked until its inputs are valid. The pass runs each
// frame, for the tab shown.
function __mmapi_window_refresh_locks() {
    var state = __mmapi_window_state();
    var menu = state.menu;
    if (menu == undefined) { return; }
    var tab = state.tab;
    if (tab == "watches") {
        __mmapi_window_watches_changed();
        var watch_path = __mmapi_window_field_text("watch_path");
        var watch_value = __mmapi_window_field_text("watch_value");
        __mmapi_window_lock_button("watch_clear", watch_path == "");
        __mmapi_window_lock_button("watch_add", watch_path == "" || __mmapi_window_watched(watch_path));
        __mmapi_window_lock_button("watch_set", watch_path == "" || watch_value == "");
        __mmapi_window_lock_button("watch_remove", state.watch_selected == "" || __mmapi_window_watched(state.watch_selected) == false);
    } else if (tab == "breaks") {
        __mmapi_window_breaks_changed();
        var break_path = __mmapi_window_field_text("break_path");
        var break_value = __mmapi_window_field_text("break_value");
        var loaded = __mmapi_window_break_valid(state.break_index);
        __mmapi_window_lock_button("break_clear", break_path == "");
        __mmapi_window_lock_button("break_save", break_path == "" || break_value == "");
        __mmapi_window_lock_button("break_toggle", loaded == false);
        __mmapi_window_lock_button("break_remove", loaded == false);
        var break_hook = __mmapi_window_field_text("break_hook");
        var hook_loaded = __mmapi_window_hook_break_valid(state.hook_index);
        __mmapi_window_lock_button("hook_clear", break_hook == "");
        __mmapi_window_lock_button("hook_save", break_hook == "");
        __mmapi_window_lock_button("hook_toggle", hook_loaded == false);
        __mmapi_window_lock_button("hook_remove", hook_loaded == false);
    } else if (tab == "browse") {
        var picked = (state.browse_selected != "");
        __mmapi_window_lock_button("browse_up", state.browse == "");
        __mmapi_window_lock_button("browse_open", picked == false || state.browse_deep == false);
        __mmapi_window_lock_button("browse_watch", picked == false || state.browse_live != "");
        __mmapi_window_lock_button("browse_set", picked == false || state.browse_deep || state.browse_live != "" || __mmapi_window_field_text("browse_value") == "");
    } else if (tab == "call") {
        __mmapi_window_calls_changed();
        __mmapi_window_lock_button("call_run", __mmapi_window_call_ready() == false);
        var any_arg = false;
        for (var a = 0; a < 4; a++) {
            if (__mmapi_window_field_text("arg" + string(a)) != "") { any_arg = true; }
        }
        __mmapi_window_lock_button("call_clear", any_arg == false);
    } else if (tab == "stack") {
        __mmapi_window_stack_changed();
        var stack_hook = __mmapi_window_field_text("stack_hook");
        __mmapi_window_lock_button("stack_hook_clear", stack_hook == "");
        __mmapi_window_lock_button("stack_run_hook", stack_hook == "");
    }
}

// The footer's words while a tab waits for a selection.
function __mmapi_window_prompt(tab) {
    if (tab == "watches") { return "Select a Watch"; }
    if (tab == "breaks") { return "Select a Breakpoint"; }
    if (tab == "browse") { return "Select a Key"; }
    if (tab == "stack") { return "Select a Row"; }
    return "Select a Function";
}

// The footer's resting text for a tab, which is what the footer shows for the
// tab's selection. With nothing selected it is the tab's prompt. Otherwise it
// names the selection in full, which the list and the form may cut short. It is
// what a row's tap writes, and what a tab switch and the open return to.
function __mmapi_window_rest_text(tab) {
    var state = __mmapi_window_state();
    if (tab == "watches" && state.watch_selected != "") { return "Selected: " + string(state.watch_selected); }
    if (tab == "browse" && state.browse_selected != "") { return "Selected: " + string(state.browse_selected); }
    if (tab == "breaks" && __mmapi_window_break_valid(state.break_index)) { return "Editing: break " + string(state.break_index); }
    // A row of the Breaks list is named by its number, whatever its kind. The
    // hooks are numbered on from the conditions, and the break on an error is
    // the last row.
    if (tab == "breaks" && __mmapi_window_hook_break_valid(state.hook_index)) {
        return "Editing: break " + string(array_length(__mmapi_debug_state().breakpoints) + state.hook_index);
    }
    if (tab == "breaks" && state.break_kind == "error" && __mmapi_debug_state().break_on_error == true) {
        return "Editing: break " + string(__mmapi_window_break_count() - 1);
    }
    if (tab == "call" && state.call != "") { return "Selected: " + string(state.call); }
    if (tab == "stack" && state.stack_selected != "") { return "Selected: " + string(state.stack_selected); }
    return __mmapi_window_prompt(tab);
}

// Returns the footer to the resting text of the tab shown.
function __mmapi_window_rest() {
    __mmapi_window_say(__mmapi_window_rest_text(__mmapi_window_state().tab));
}

// Drops the selection of the tab shown and returns the footer to its prompt.
// The Watches fields empty with it, the Breaks form empties since a loaded row
// is its selection, and the Call form rests.
function __mmapi_window_clear_selection() {
    var state = __mmapi_window_state();
    if (state.tab == "watches") {
        state.watch_selected = "";
        __mmapi_window_set_field("watch_path", "");
        __mmapi_window_set_field("watch_value", "");
    } else if (state.tab == "breaks") {
        __mmapi_window_break_reset_form();
    } else if (state.tab == "browse") {
        state.browse_selected = "";
        state.browse_deep = false;
        state.browse_open = "";
        state.browse_live = "";
        __mmapi_window_set_field("browse_value", "");
        __mmapi_window_refresh_browse_form();
    } else if (state.tab == "call") {
        __mmapi_window_call_reset_form();
    } else if (state.tab == "stack") {
        state.stack_index = -1;
        state.stack_selected = "";
        __mmapi_window_refresh_stack_form();
    }
    __mmapi_window_say(__mmapi_window_prompt(state.tab));
}

// A press inside the list with nothing under the pointer is a tap on the empty
// part of the list, and it drops the selection. A row, the scroll bar, and the
// form all take the hover, so they never read as empty.
function __mmapi_window_blank_tap() {
    var state = __mmapi_window_state();
    var menu = state.menu;
    if (menu == undefined) { return; }
    try {
        if (INPUT.pressed(InputId.LeftMouse) == false) { return; }
        if (ANCHOR.current_hovered_node != undefined) { return; }
        if (ANCHOR.point_in_node(menu.lists[$ state.tab], MOUSE_GUI_X, MOUSE_GUI_Y) == false) { return; }
        __mmapi_window_clear_selection();
    } catch (err) { }
}

// This is the popup's think, on its backplate, and the game's UI calls it once
// a frame. A throw here would leave the framework's code inside the game's own
// update, so it is contained and logged at a limited rate, as the bar's draw
// is.
function __mmapi_window_think() {
    try {
        __mmapi_window_think_raw();
    } catch (err) {
        mmapi_warn_rate_limited("window:think", MMAPI_WINDOW_MOD, "window: the frame's update failed: " + string(err));
    }
}

// The window's own think, wrapped by the guarded caller above. It owns the
// focus releases, the Browse filter, the lock pass, and the refresh of live
// values, which runs every few frames and on any frame the Watches or Browse
// list was scrolled.
function __mmapi_window_think_raw() {
    var state = __mmapi_window_state();
    var menu = state.menu;
    if (menu == undefined) { return; }
    if (__mmapi_window_back_key_pressed()) { __mmapi_window_blur(); }
    __mmapi_window_blur_taken();
    __mmapi_window_blur_outside();
    __mmapi_window_blank_tap();
    __mmapi_window_follow_browse_filter();
    __mmapi_window_refresh_locks();
    menu.ticks += 1;
    if (menu.ticks % MMAPI_WINDOW_REFRESH_EVERY != 0) {
        // A scroll brings rows into view that the last refresh did not read.
        if (state.tab == "browse" && __mmapi_window_list_top("browse") != menu.browse_top_seen) { __mmapi_window_refresh_browse(); }
        if (state.tab == "watches" && __mmapi_window_list_top("watches") != menu.watch_top_seen) { __mmapi_window_refresh_watches(); }
        return;
    }
    __mmapi_window_refresh_footer();
    if (state.tab == "watches") { __mmapi_window_refresh_watches(); }
    if (state.tab == "browse") { __mmapi_window_refresh_browse(); }
}

// -- Open And Close ----------------------------------------------------

// The popup's menu row asks the game to pause while the menu is open. The menu
// sets that bit when it is constructed, from a row it shares with every other
// popup, and takes off whatever its row says when it is freed. The window gets
// a copy of the row that asks for no pause, so nothing is taken off at close.
// The bit set at construction is removed here, and the bits of every other
// open menu are put back, which is what the anchor does after it frees a menu.
function __mmapi_window_clear_pause(popup) {
    var copy = {};
    var names = struct_get_names(popup.data);
    for (var i = 0; i < array_length(names); i++) {
        copy[$ names[i]] = popup.data[$ names[i]];
    }
    copy[$ "pause"] = PauseStatus.EMPTY;
    popup.data = copy;
    PAUSE_STATUS = remove_flag(PAUSE_STATUS, PauseStatus.MENU);
    var menus = ANCHOR.open_menus;
    for (var m = 0; m < menus.count(); m++) {
        var open_menu = menus.get(m);
        if (open_menu == popup) { continue; }
        PAUSE_STATUS = PAUSE_STATUS | open_menu.data.pause;
    }
}

// One tab's body. A list pane at the left holds a line of column heads, given
// as text and x pairs, over the scroller's parent. The head nodes are kept, so
// a tab whose columns move can move its heads. A form pane sits at the right.
// Returns the form pane.
function __mmapi_window_build_tab_body(menu, popup, frame, tab, heads) {
    var body = ANCHOR.positional(frame)
        .set_align(Align.LeftIn, Align.TopIn)
        .set_xy(0, MMAPI_WINDOW_BODY_Y)
        .set_size(MMAPI_WINDOW_FRAME_W, MMAPI_WINDOW_BODY_H);
    var list_pane = __mmapi_window_pixel(body, 0, 0, MMAPI_WINDOW_LIST_W, MMAPI_WINDOW_BODY_H, __mmapi_window_pal().panel);
    var head_nodes = [];
    for (var k = 0; k < array_length(heads); k++) {
        array_push(head_nodes, __mmapi_window_text(list_pane, heads[k][0], heads[k][1], 2, 150, "faint"));
    }
    menu.heads[$ tab] = head_nodes;
    // The scroller's canvas starts one to the left of its parent, so the list
    // sits one in from the pane's edge, or every row would cover the window's
    // left border.
    var list = ANCHOR.positional(list_pane)
        .set_align(Align.LeftIn, Align.TopIn)
        .set_xy(1, MMAPI_WINDOW_LIST_Y)
        .set_size(MMAPI_WINDOW_LIST_W - 1, MMAPI_WINDOW_LIST_H);
    var form = ANCHOR.positional(body)
        .set_align(Align.LeftIn, Align.TopIn)
        .set_xy(MMAPI_WINDOW_FORM_X, 0)
        .set_size(MMAPI_WINDOW_FORM_W, MMAPI_WINDOW_BODY_H);
    menu.bodies[$ tab] = body;
    menu.lists[$ tab] = list;
    menu.pilots[$ tab] = popup.new_pilot().allow_vertical_wrapping();
    return form;
}

function __mmapi_window_build_watches_form(menu, popup, frame) {
    var form = __mmapi_window_build_tab_body(menu, popup, frame, "watches", [["path", 6], ["value", 194]]);
    __mmapi_window_label(form, "Path", 0, 10, 100);
    __mmapi_window_textbox(form, "watch_path", 0, 20, 184, 16, "a dotted path");
    __mmapi_window_named_button("watch_clear", form, "x", 188, 20, 16, 16, __mmapi_window_watch_clear_tapped, [], "normal");
    __mmapi_window_label(form, "Value", 0, 44, 100);
    __mmapi_window_textbox(form, "watch_value", 0, 54, MMAPI_WINDOW_FORM_W, 16, "a value, or @path to copy one");
    __mmapi_window_named_button("watch_add", form, "Add", 0, 78, 46, 18, __mmapi_window_watch_add_tapped, [], "normal");
    __mmapi_window_named_button("watch_set", form, "Set", 50, 78, 46, 18, __mmapi_window_watch_set_tapped, [], "normal");
    __mmapi_window_named_button("watch_remove", form, "Remove", 100, 78, 56, 18, __mmapi_window_watch_remove_tapped, [], "danger");
    __mmapi_window_named_button("watch_reset", form, "Clear", 160, 78, 44, 18, __mmapi_window_watch_reset_tapped, [], "normal");
    __mmapi_window_paragraph(form, "Enter a Path and click Add to watch it. With a row selected input any Value and click Set to modify it, or Remove to stop watching it.", 0, 110, MMAPI_WINDOW_FORM_W, 110, "faint");
}

function __mmapi_window_build_breaks_form(menu, popup, frame) {
    var form = __mmapi_window_build_tab_body(menu, popup, frame, "breaks", [["#", 6], ["condition", 22], ["kind", 264], ["state", MMAPI_WINDOW_STATE_X]]);
    // The state head is centered over the state badge, whose word is centered.
    try {
        menu.heads[$ "breaks"][3].set_x(MMAPI_WINDOW_STATE_X + floor((MMAPI_WINDOW_STATE_W - __mmapi_window_text_w("state")) / 2));
    } catch (err) { }
    // The Kind switch, and under it one pane for each kind's fields. The pane
    // of the kind picked is the one shown.
    __mmapi_window_label(form, "Kind", 0, 10, 100);
    __mmapi_window_button(form, "Condition", 0, 20, 66, 16, __mmapi_window_kind_tapped, ["condition"], "segment")
        .set_selected_getter(__mmapi_window_kind_selected, ["condition"]);
    __mmapi_window_button(form, "Hook", 69, 20, 66, 16, __mmapi_window_kind_tapped, ["hook"], "segment")
        .set_selected_getter(__mmapi_window_kind_selected, ["hook"]);
    __mmapi_window_button(form, "Error", 138, 20, 66, 16, __mmapi_window_kind_tapped, ["error"], "segment")
        .set_selected_getter(__mmapi_window_kind_selected, ["error"]);
    var condition = ANCHOR.positional(form)
        .set_align(Align.LeftIn, Align.TopIn)
        .set_xy(0, MMAPI_WINDOW_KIND_H)
        .set_size(MMAPI_WINDOW_FORM_W, MMAPI_WINDOW_BODY_H - MMAPI_WINDOW_KIND_H);
    var hook = ANCHOR.positional(form)
        .set_align(Align.LeftIn, Align.TopIn)
        .set_xy(0, MMAPI_WINDOW_KIND_H)
        .set_size(MMAPI_WINDOW_FORM_W, MMAPI_WINDOW_BODY_H - MMAPI_WINDOW_KIND_H);
    var error = ANCHOR.positional(form)
        .set_align(Align.LeftIn, Align.TopIn)
        .set_xy(0, MMAPI_WINDOW_KIND_H)
        .set_size(MMAPI_WINDOW_FORM_W, MMAPI_WINDOW_BODY_H - MMAPI_WINDOW_KIND_H);
    menu[$ "break_panes"] = { condition: condition, hook: hook, error: error };

    __mmapi_window_label(condition, "Path", 0, 10, 100);
    __mmapi_window_textbox(condition, "break_path", 0, 20, 184, 16, "a dotted path");
    __mmapi_window_named_button("break_clear", condition, "x", 188, 20, 16, 16, __mmapi_window_break_clear_tapped, [], "normal");
    __mmapi_window_label(condition, "Operator", 0, 44, 100);
    var ops = ["==", "!=", "<", "<=", ">", ">="];
    for (var o = 0; o < array_length(ops); o++) {
        __mmapi_window_button(condition, ops[o], o * 34, 54, 31, 16, __mmapi_window_op_tapped, [ops[o]], "segment")
            .set_selected_getter(__mmapi_window_op_selected, [ops[o]]);
    }
    __mmapi_window_label(condition, "Value", 0, 78, 100);
    __mmapi_window_textbox(condition, "break_value", 0, 88, MMAPI_WINDOW_FORM_W, 16, "a value, or @path to copy one");
    __mmapi_window_label(condition, "Mode", 0, 112, 100);
    __mmapi_window_button(condition, "level", 0, 122, 99, 16, __mmapi_window_mode_tapped, ["level"], "segment")
        .set_selected_getter(__mmapi_window_mode_selected, ["level"]);
    __mmapi_window_button(condition, "edge", 105, 122, 99, 16, __mmapi_window_mode_tapped, ["edge"], "segment")
        .set_selected_getter(__mmapi_window_mode_selected, ["edge"]);
    __mmapi_window_named_button("break_save", condition, "Save", 0, 148, 48, 18, __mmapi_window_break_save_tapped, [], "normal");
    __mmapi_window_named_button("break_toggle", condition, "Off", 52, 148, 40, 18, __mmapi_window_break_toggle_tapped, [], "normal");
    __mmapi_window_named_button("break_remove", condition, "Remove", 96, 148, 56, 18, __mmapi_window_break_remove_tapped, [], "danger");
    __mmapi_window_named_button("break_reset", condition, "Clear", 156, 148, 48, 18, __mmapi_window_break_reset_tapped, [], "normal");
    __mmapi_window_paragraph(condition, "Enter a Path, an Operator, a Value, and a Mode, then click Save. With a row selected, Save updates it, Off or On toggles it, and Remove deletes it.", 0, 180, MMAPI_WINDOW_FORM_W, 66, "faint");

    __mmapi_window_label(hook, "Hook", 0, 10, 100);
    __mmapi_window_textbox(hook, "break_hook", 0, 20, 184, 16, "a hook name");
    __mmapi_window_named_button("hook_clear", hook, "x", 188, 20, 16, 16, __mmapi_window_hook_clear_tapped, [], "normal");
    __mmapi_window_named_button("hook_save", hook, "Save", 0, 46, 48, 18, __mmapi_window_hook_save_tapped, [], "normal");
    __mmapi_window_named_button("hook_toggle", hook, "Off", 52, 46, 40, 18, __mmapi_window_hook_toggle_tapped, [], "normal");
    __mmapi_window_named_button("hook_remove", hook, "Remove", 96, 46, 56, 18, __mmapi_window_hook_remove_tapped, [], "danger");
    __mmapi_window_named_button("hook_reset", hook, "Clear", 156, 46, 48, 18, __mmapi_window_break_reset_tapped, [], "normal");
    __mmapi_window_paragraph(hook, "Enter a Hook name and click Save to break each time that hook is dispatched. With a row selected, Save updates it, Off or On toggles it, and Remove deletes it.", 0, 78, MMAPI_WINDOW_FORM_W, 100, "faint");

    __mmapi_window_label(error, "Break on error", 0, 10, 150);
    __mmapi_window_button(error, "Off", 0, 20, 99, 16, __mmapi_window_error_break_tapped, [false], "segment")
        .set_selected_getter(__mmapi_window_error_break_is, [false]);
    __mmapi_window_button(error, "On", 105, 20, 99, 16, __mmapi_window_error_break_tapped, [true], "segment")
        .set_selected_getter(__mmapi_window_error_break_is, [true]);
    __mmapi_window_paragraph(error, "On pauses the game when a mod's code throws inside a call MMAPI made. The Stack tab then shows where it threw.", 0, 46, MMAPI_WINDOW_FORM_W, 100, "faint");
    __mmapi_window_show_break_kind();
}

function __mmapi_window_build_browse_form(menu, popup, frame) {
    var form = __mmapi_window_build_tab_body(menu, popup, frame, "browse", [["key", 6], ["value", 160]]);
    __mmapi_window_label(form, "At", 0, 10, 100);
    menu.browse_label = __mmapi_window_paragraph(form, "globals", 0, 20, MMAPI_WINDOW_FORM_W, 20, "ink");
    __mmapi_window_named_button("browse_up", form, "Up", 0, 44, 32, 18, __mmapi_window_browse_up_tapped, [], "normal");
    __mmapi_window_named_button("browse_globals", form, "Globals", 36, 44, 56, 18, __mmapi_window_browse_globals_tapped, [], "normal");
    __mmapi_window_textbox(form, "browse_filter", 96, 45, MMAPI_WINDOW_FORM_W - 96, 16, "filter");
    __mmapi_window_label(form, "Selected", 0, 72, 100);
    menu.browse_selected_label = __mmapi_window_text(form, "nothing selected", 0, 82, MMAPI_WINDOW_FORM_W, "ink");
    __mmapi_window_label(form, "Value", 0, 106, 100);
    __mmapi_window_textbox(form, "browse_value", 0, 116, MMAPI_WINDOW_FORM_W, 16, "a value, or @path to copy one");
    __mmapi_window_named_button("browse_set", form, "Set", 0, 140, 44, 18, __mmapi_window_browse_set_tapped, [], "normal");
    __mmapi_window_named_button("browse_watch", form, "Watch", 48, 140, 52, 18, __mmapi_window_browse_watch_tapped, [], "normal");
    __mmapi_window_named_button("browse_open", form, "Open", 104, 140, 52, 18, __mmapi_window_browse_open_tapped, [], "normal");
    __mmapi_window_named_button("browse_reset", form, "Clear", 160, 140, 44, 18, __mmapi_window_browse_reset_tapped, [], "normal");
    __mmapi_window_paragraph(form, "Click Globals to return to the global root. Click Up to go up one level. Enter a Filter to narrow the list. Single click a row to select it, edit the Value, or Watch it. Keys in yellow contain structs or arrays. Double click those rows to drill down. Keys in cyan are live instances.", 0, 172, MMAPI_WINDOW_FORM_W, 108, "faint");
}

function __mmapi_window_build_call_form(menu, popup, frame) {
    var form = __mmapi_window_build_tab_body(menu, popup, frame, "call", [["function", 6], ["mod", 230]]);
    __mmapi_window_label(form, "Function", 0, 10, 100);
    menu.call_name = __mmapi_window_paragraph(form, "tap a function", 0, 20, MMAPI_WINDOW_FORM_W, 3 * MMAPI_WINDOW_LINE_H, "faint");
    menu.call_label = __mmapi_window_paragraph(form, "", 0, 34, MMAPI_WINDOW_FORM_W, 4 * MMAPI_WINDOW_LINE_H, "muted");
    menu.call_sig = __mmapi_window_paragraph(form, "", 0, 60, MMAPI_WINDOW_FORM_W, 4 * MMAPI_WINDOW_LINE_H, "faint");
    menu.call_sig.set_enabled(false);
    for (var a = 0; a < 4; a++) {
        var arg_label = __mmapi_window_label(form, "", 0, 80 + a * 28, MMAPI_WINDOW_FORM_W);
        arg_label.set_enabled(false);
        array_push(menu.arg_labels, arg_label);
        __mmapi_window_textbox(form, "arg" + string(a), 0, 90 + a * 28, MMAPI_WINDOW_FORM_W, 16, "");
        menu.plates[$ "arg" + string(a)].set_enabled(false);
    }
    __mmapi_window_named_button("call_run", form, "Call", 0, 200, 70, 18, __mmapi_window_call_tapped, [], "normal");
    __mmapi_window_named_button("call_clear", form, "Clear", 76, 200, 56, 18, __mmapi_window_call_clear_tapped, [], "normal");
    menu.call_hint = __mmapi_window_paragraph(form, "", 0, 228, MMAPI_WINDOW_FORM_W, 6 * MMAPI_WINDOW_LINE_H, "faint");
}

function __mmapi_window_build_stack_form(menu, popup, frame) {
    // The owner head sits over the word, which is three in from its box.
    var form = __mmapi_window_build_tab_body(menu, popup, frame, "stack", [["#", 6], ["owner", 25], ["file", 150], ["line", 314]]);
    __mmapi_window_label(form, "Break", 0, 10, 100);
    // The break's text may wrap to two lines, and the layout moves what is
    // under it.
    menu.stack_break = __mmapi_window_paragraph(form, "none", 0, 20, MMAPI_WINDOW_FORM_W, 2 * MMAPI_WINDOW_LINE_H, "faint");
    menu.stack_frame_label = __mmapi_window_label(form, "Frame", 0, 44, 100);
    menu.stack_frame = __mmapi_window_text(form, "", 0, 54, MMAPI_WINDOW_FORM_W, "ink");
    // A break on an error shows its message here, and the layout shows these
    // two nodes for that kind of break alone.
    menu.stack_message_label = __mmapi_window_label(form, "Message", 0, 78, 100);
    menu.stack_message = __mmapi_window_paragraph(form, "", 0, 88, MMAPI_WINDOW_FORM_W, 3 * MMAPI_WINDOW_LINE_H, "ink");
    menu.stack_message_label.set_enabled(false);
    menu.stack_message.set_enabled(false);
    menu.stack_selected_label = __mmapi_window_label(form, "Selected", 0, 78, 100);
    // The folder may wrap to three lines. The nodes under it are kept, so the
    // layout can move them down for each line past the first.
    menu.stack_folder = __mmapi_window_paragraph(form, "nothing selected", 0, 88, MMAPI_WINDOW_FORM_W, 3 * MMAPI_WINDOW_LINE_H, "faint");
    menu.stack_file = __mmapi_window_text(form, "", 0, 101, MMAPI_WINDOW_FORM_W, "ink");
    menu.stack_hook_label = __mmapi_window_label(form, "Hook", 0, 124, 100);
    __mmapi_window_textbox(form, "stack_hook", 0, 134, 184, 16, "a hook name");
    __mmapi_window_named_button("stack_hook_clear", form, "x", 188, 134, 16, 16, __mmapi_window_stack_hook_clear_tapped, [], "normal");
    __mmapi_window_named_button("stack_run_hook", form, "Run to hook", 0, 158, 99, 18, __mmapi_window_run_hook_tapped, [], "normal");
    menu.stack_help = __mmapi_window_paragraph(form, "Run to hook resumes and stops the next time that hook is dispatched.", 0, 190, MMAPI_WINDOW_FORM_W, 4 * MMAPI_WINDOW_LINE_H, "faint");
}

// Builds and spawns the window. Throws when the engine refuses any part of
// it, and the caller turns that into a warning.
function __mmapi_window_build(state) {
    var pal = state.pal;
    var popup = popup_creator(undefined);
    popup.use_pilot(false);
    popup.backplate.set_size(MMAPI_WINDOW_W, MMAPI_WINDOW_H);
    popup.backplate.set_sprite(spr_pixel);
    popup.backplate.set_color(pal.line);
    __mmapi_window_clear_pause(popup);

    var menu = {
        popup: popup,
        bodies: {},              // tab name to its body node
        lists: {},               // tab name to its scroller's parent
        heads: {},               // tab name to its column head nodes, in column order
        pilots: {},              // tab name to its navigator, from new_pilot()
        scrollers: {},           // tab name to its scroller
        controls: {},            // field kind to its text node
        plates: {},              // field kind to its plate
        placeholders: {},        // field kind to its placeholder node
        ghost_text: {},          // field kind to its placeholder text
        clip_w: {},              // field kind to the width its text may fill
        buttons: {},             // button name to its box
        focus_node: undefined,   // the field the window gave the engine's input slot to
        watch_nodes: [],         // { path, node, y } per watch row
        watch_top_seen: -1,      // the scroll offset at the last Watches refresh
        browse_nodes: [],        // { path, node, width, summary, raw, y, kind, ref, text } per Browse row
        browse_aligned: true,    // the entries line up with the rows, one for one
        browse_top_seen: -1,     // the scroll offset at the last Browse refresh
        browse_filter: "",       // the filter the Browse list was built with
        browse_label: undefined,
        browse_selected_label: undefined,
        call_name: undefined,
        call_label: undefined,
        call_sig: undefined,
        call_hint: undefined,
        arg_labels: [],
        stack_sig: undefined,    // what the Stack list was built from, as a text
        stack_break: undefined,
        stack_frame: undefined,
        stack_folder: undefined,
        stack_file: undefined,
        stack_hook_label: undefined,
        stack_help: undefined,
        stack_frame_label: undefined,
        stack_message_label: undefined,
        stack_message: undefined,
        stack_selected_label: undefined,
        state_badge: undefined,
        footer_left: undefined,
        footer_alert: undefined,
        footer_alert_box: undefined,
        ticks: 0,
    };
    state.menu = menu;

    // The frame inside the border, then the title band, the separators, and the
    // footer band.
    var frame = __mmapi_window_pixel(popup.backplate, 1, 1, MMAPI_WINDOW_FRAME_W, MMAPI_WINDOW_FRAME_H, pal.bg);
    __mmapi_window_pixel(frame, 0, 0, MMAPI_WINDOW_FRAME_W, MMAPI_WINDOW_HEAD_H, pal.title);
    __mmapi_window_pixel(frame, 0, MMAPI_WINDOW_HEAD_H, MMAPI_WINDOW_FRAME_W, 1, pal.line);
    __mmapi_window_pixel(frame, MMAPI_WINDOW_LIST_W, MMAPI_WINDOW_BODY_Y, 1, MMAPI_WINDOW_BODY_H, pal.line);
    __mmapi_window_pixel(frame, 0, MMAPI_WINDOW_FOOT_Y - 1, MMAPI_WINDOW_FRAME_W, 1, pal.line);
    __mmapi_window_pixel(frame, 0, MMAPI_WINDOW_FOOT_Y, MMAPI_WINDOW_FRAME_W, MMAPI_WINDOW_FOOT_H, pal.title);
    __mmapi_window_text(frame, "MMAPI Debug", 10, 9, 90, "ink");

    // The tabs, the agent's state, and the agent's buttons in the title band.
    __mmapi_window_button(frame, "Watches", 108, 2, 60, 24, __mmapi_window_tab_tapped, ["watches"], "tab")
        .set_selected_getter(__mmapi_window_tab_selected, ["watches"]);
    __mmapi_window_button(frame, "Breaks", 170, 2, 54, 24, __mmapi_window_tab_tapped, ["breaks"], "tab")
        .set_selected_getter(__mmapi_window_tab_selected, ["breaks"]);
    __mmapi_window_button(frame, "Browse", 226, 2, 56, 24, __mmapi_window_tab_tapped, ["browse"], "tab")
        .set_selected_getter(__mmapi_window_tab_selected, ["browse"]);
    __mmapi_window_button(frame, "Call", 284, 2, 44, 24, __mmapi_window_tab_tapped, ["call"], "tab")
        .set_selected_getter(__mmapi_window_tab_selected, ["call"]);
    __mmapi_window_button(frame, "Stack", 330, 2, 50, 24, __mmapi_window_tab_tapped, ["stack"], "tab")
        .set_selected_getter(__mmapi_window_tab_selected, ["stack"]);
    menu.state_badge = __mmapi_window_badge(frame, "running", 440, 6, 54, 16);
    __mmapi_window_named_button("pause", frame, "Pause", 500, 4, 50, 20, __mmapi_window_pause_tapped, [], "warn");
    __mmapi_window_named_button("step", frame, "Step", 554, 4, 40, 20, __mmapi_window_step_tapped, [], "normal");

    __mmapi_window_build_watches_form(menu, popup, frame);
    __mmapi_window_build_breaks_form(menu, popup, frame);
    __mmapi_window_build_browse_form(menu, popup, frame);
    __mmapi_window_build_call_form(menu, popup, frame);
    __mmapi_window_build_stack_form(menu, popup, frame);

    // The footer's texts, the red box that holds an active break, and the
    // version at the right.
    menu.footer_left = __mmapi_window_text(frame, "", 10, MMAPI_WINDOW_FOOT_Y + 8, 440, "muted");
    menu.footer_alert_box = __mmapi_window_pixel(frame, 8, MMAPI_WINDOW_FOOT_Y + 5, 10, 16, pal.badge_red);
    menu.footer_alert_box.set_enabled(false);
    menu.footer_alert = ANCHOR.text(menu.footer_alert_box)
        .set_align(Align.LeftIn, Align.Middle)
        .set_x(4)
        .set_max_width(430)
        .allow_line_breaks(false)
        .set_text("");
    __mmapi_window_style(menu.footer_alert, "ink");
    menu.footer_alert.set_enabled(false);
    var version_node = ANCHOR.text(frame)
        .set_align(Align.RightIn, Align.TopIn)
        .set_xy(-10, MMAPI_WINDOW_FOOT_Y + 8)
        .set_max_width(140)
        .allow_line_breaks(false)
        .set_text(__mmapi_window_version_text());
    __mmapi_window_style(version_node, "faint");

    popup.backplate.set_think_callback(__mmapi_window_think, []);
    popup.close_callback = __mmapi_window_closed;
    popup.spawn();
    __mmapi_window_mark_anchor();

    __mmapi_window_rebuild_watches();
    // A breakpoint loaded in an earlier open is not carried over, since the
    // fields that held it are new.
    __mmapi_window_break_reset_form();
    __mmapi_window_rebuild_breaks();
    __mmapi_window_rebuild_browse();
    __mmapi_window_rebuild_calls();
    __mmapi_window_rebuild_stack();
    // A function selected in an earlier open may be gone from the catalog.
    if (state.call != "" && __mmapi_debug_state().fns[$ state.call] != undefined) {
        __mmapi_window_call_selected(state.call);
    } else {
        __mmapi_window_call_reset_form();
    }
    __mmapi_window_show_tab(menu, state.tab);
    __mmapi_window_refresh_locks();
    __mmapi_window_rest();
}

// The popup's close callback. It runs for the Back key, the hotkey, and the
// console alike, and releases the text slot when one of the window's fields
// still holds it.
function __mmapi_window_closed() {
    var state = __mmapi_window_state();
    var menu = state.menu;
    if (menu != undefined) {
        var kinds = struct_get_names(menu.controls);
        for (var i = 0; i < array_length(kinds); i++) {
            __mmapi_window_release(menu.controls[$ kinds[i]]);
        }
    }
    state.menu = undefined;
}

// Open the window from mod code, the hotkey, or the console. Returns
// "opened", "already_open", "disabled" while the agent is off, "no_world"
// outside a world room, or "build_failed".
function mmapi_debug_window_open() {
    var state = __mmapi_window_state();
    if (state.menu != undefined) { return "already_open"; }
    if (__mmapi_debug_is_enabled(__mmapi_debug_state()) == false) { return "disabled"; }
    if (__mmapi_window_world_up() == false) { return "no_world"; }
    var opens = __mmapi_window_opens_before();
    try {
        __mmapi_window_build(state);
    } catch (err) {
        __mmapi_window_opens_restore(opens);
        __mmapi_window_abandon_build(state);
        mmapi_warn_rate_limited("window:build", MMAPI_WINDOW_MOD, "window: the build failed: " + string(err));
        return "build_failed";
    }
    __mmapi_window_opens_restore(opens);
    return "opened";
}

// The game counts every menu it spawns, in a stat that is saved with the game.
// The window is one of the game's popups, so its spawn is counted too. The
// count is read before the build and written back after it, which leaves the
// save as the game alone would have it. undefined when there is no count to
// keep.
function __mmapi_window_opens_before() {
    var kept = undefined;
    try {
        var stats = global[$ "__game_stats"];
        if (stats == undefined || stats[$ "menu_opens"] == undefined) { return undefined; }
        var key = menu_to_string(Menu.Popup);
        var count = stats.menu_opens[$ key];
        if (is_real(count)) { kept = { key: key, count: count }; }
    } catch (err) {
        kept = undefined;
    }
    return kept;
}

function __mmapi_window_opens_restore(kept) {
    if (kept == undefined) { return; }
    try {
        var stats = global[$ "__game_stats"];
        if (stats != undefined && stats[$ "menu_opens"] != undefined) { stats.menu_opens[$ kept.key] = kept.count; }
    } catch (err) { }
}

// Leaves nothing of a build that threw. The build puts its popup on screen
// before it fills its lists, so a throw in a list would leave that popup up
// with nothing behind it. The window reads as closed first, and the popup is
// then closed. A popup that never got on screen has nothing to close.
function __mmapi_window_abandon_build(state) {
    var built = state.menu;
    state.menu = undefined;
    if (built == undefined) { return; }
    try {
        built.popup.close();
    } catch (err) {
        // The popup was not up yet, or is already gone.
    }
}

// Close the window. Returns "closing" or "not_open".
function mmapi_debug_window_close() {
    var menu = __mmapi_window_state().menu;
    if (menu == undefined) { return "not_open"; }
    try {
        menu.popup.close();
    } catch (err) {
        mmapi_warn_rate_limited("window:close", MMAPI_WINDOW_MOD, "window: the close failed: " + string(err));
    }
    return "closing";
}

function mmapi_debug_window_is_open() {
    return __mmapi_window_state().menu != undefined;
}

function __mmapi_window_hotkey_toggle() {
    if (mmapi_debug_window_is_open()) {
        mmapi_debug_window_close();
    } else {
        mmapi_debug_window_open();
    }
}

// -- Configuration -----------------------------------------------------

// The window_key value of mmapi.json, read once. "off" (or false, or an empty
// string) registers no hotkey, and the console's `mmapi window` still works.
function __mmapi_window_read_key(state) {
    if (state.key_name != undefined) { return state.key_name; }
    var raw = MMAPI_WINDOW_DEFAULT_KEY;
    try {
        var cfg = mmapi_config_load("mmapi");
        raw = mmapi_config_get(cfg, "window_key", MMAPI_WINDOW_DEFAULT_KEY);
    } catch (err) {
        raw = MMAPI_WINDOW_DEFAULT_KEY;
    }
    if (raw == undefined || raw == false || raw == "" || raw == "off") {
        state.key_name = "off";
    } else {
        state.key_name = string(raw);
    }
    return state.key_name;
}

// The toggle binding for a configured name. An unknown name warns and falls
// back to the default, and the name the window ends up on is kept for the
// console.
function __mmapi_window_binding(state, name) {
    var binding = mmapi_hotkey_binding_from_name(name);
    if (binding == undefined && name != MMAPI_WINDOW_DEFAULT_KEY) {
        mmapi_log_warn(MMAPI_WINDOW_MOD, "mmapi.json window_key: " + string(name)
            + " is not a hotkey name, using " + MMAPI_WINDOW_DEFAULT_KEY);
        binding = mmapi_hotkey_binding_from_name(MMAPI_WINDOW_DEFAULT_KEY);
        name = MMAPI_WINDOW_DEFAULT_KEY;
    }
    state.key_text = name;
    return binding;
}

// -- The Per-Frame Tick ------------------------------------------------
// Runs from Game begin_step via the install drain. One install per session,
// once the agent is enabled. After that the tick gives the console back a text
// slot a field let go of, forgets a window whose anchor was rebuilt under it,
// and closes the window when the agent is switched off.

function mmapi_window_tick() {
    var debug = __mmapi_debug_state();
    if (__mmapi_debug_is_enabled(debug) == false) {
        // The window is the agent's own surface. It closes when the agent is
        // switched off, since its buttons would ask a pass that no longer runs.
        // A session that never opened one has no window state to make here.
        var opened = global[$ "__mmapi_window"];
        if (opened != undefined && opened.menu != undefined) { mmapi_debug_window_close(); }
        if (opened != undefined) { __mmapi_window_return_console(opened); }
        return;
    }
    var state = __mmapi_window_state();
    __mmapi_window_return_console(state);
    if (state.installed == false) {
        state.installed = true;
        var name = __mmapi_window_read_key(state);
        try {
            if (name == "off") {
                state.key_text = "off";
            } else {
                var binding = __mmapi_window_binding(state, name);
                if (binding != undefined) {
                    mmapi_hotkey_register_binding(binding, __mmapi_window_hotkey_toggle, { mod_name: MMAPI_WINDOW_MOD });
                }
            }
        } catch (err) {
            mmapi_log_warn(MMAPI_WINDOW_MOD, "window: hotkey not registered: " + string(err));
        }
        mmapi_log_info(MMAPI_WINDOW_MOD, "window: ready, toggle " + string(state.key_text) + ", `mmapi window on|off` on the console");
    }
    // A return to the title frees the anchor and the window with it, without
    // the close callback.
    if (state.menu != undefined && __mmapi_window_anchor_marked() == false) { state.menu = undefined; }
}

__mmapi_register_as(mmapi_window_tick, "mmapi");
