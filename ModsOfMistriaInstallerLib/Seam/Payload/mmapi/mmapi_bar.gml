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

// mmapi_bar.gml. A one-line status bar across the top of the screen.
//
// The debug agent (mmapi_debug.gml) keeps its state in memory. This module
// draws the part of it worth seeing at a glance. That is the installer's
// version, whether emit is on, whether the game is running, paused, or stopped
// at a break, the game frame, and how many times a mod's code has failed, with
// the kinds of failure. The bar is read-only. The debug window
// (mmapi_window.gml) is the input surface, and the bar steps aside while that
// window is open, since the window shows the same state.
//
// The agent ticks only while a save is loaded, and the draw hook fires on the
// title screen too. With no tick the frame stands still, the state is stale,
// and the toggle is dead, since hotkeys are polled by the same drain. So the
// bar is not drawn while the agent is not ticking.
//
// The ui.draw_gui hook fires right after the anchor has drawn the game's UI,
// with the display's resize amount as ctx. The anchor draws through a camera
// override of the window's output size divided by that amount, so the bar sets
// the same override and works in that space, where the anchor's text font
// draws at scale one. That font is the one the game's console uses, since the
// console sets none of its own. The backing and the boxes are stretched pixel
// sprites and every piece of text is one text draw, the two draw calls the
// shipped game attests outside its debug-only code. The hook's emit sits
// outside the engine's hide-UI gate, so the bar honors BUGGER.hide_ui itself
// when the launch flag is on.
//
// The engine colors text through its palette alone, and the one palette column
// with a dark ground is white on black. So every letter is white. A value that
// carries a meaning sits on a box in one of the debug window's badge colors,
// green for on and running, yellow for paused, and red for off, for a break,
// and for a failure count above zero.
//
// Nothing registers until the agent is enabled (mmapi.json debug_enabled).
// Then, once per session, the tick reads `bar_key` (a hotkey name, default
// "F7", or "off" for no toggle), registers the toggle under mod "mmapi", and
// registers the draw handler. The bar starts shown.
//
// draw_text and draw_set_alpha are called only by the game's debug code, and
// the engine has neither, with its debug flag on or off. They are never called
// here. Every read of game state is guarded, and a draw that throws is warned
// rate-limited.

#macro MMAPI_BAR_MOD "mmapi"
#macro MMAPI_BAR_DEFAULT_KEY "F7"
#macro MMAPI_BAR_PAD 2
#macro MMAPI_BAR_INSET 4
#macro MMAPI_BAR_BOX_PAD 2
#macro MMAPI_BAR_ALPHA 0.8
#macro MMAPI_BAR_IDLE_DRAWS 3

// -- State -------------------------------------------------------------

function __mmapi_bar_state() {
    if (global[$ "__mmapi_bar"] == undefined) {
        global.__mmapi_bar = {
            installed: false,      // the toggle and the draw handler are registered
            visible: true,         // shown from the start, since it is one line
            key_name: undefined,   // bar_key as configured, read once
            key_text: MMAPI_BAR_DEFAULT_KEY,   // the toggle's name, for the console
            seen_tick: -1,         // the agent's tick count at the last draw that saw it move
            idle_draws: 0,         // draws in a row since then with no tick
            flag: "unknown",       // DEBUG_TOOLS at install: "on", "off", or "unknown"
            pixel: undefined,      // the pixel sprite the backing and the boxes stretch
            colors: undefined,     // { back, text, on, warn, off }
            lut: undefined,        // the text palette binding
            align: undefined,      // { left, top }, the alignment the bar's text is drawn with
            inked: false,          // the bar's palette is bound, between its begin and its end
        };
    }
    return global.__mmapi_bar;
}

// -- Configuration -----------------------------------------------------

// The bar_key value of mmapi.json, read once. "off" (or false, or an empty
// string) registers no toggle, and the console's `mmapi bar` still works.
function __mmapi_bar_read_key(state) {
    if (state.key_name != undefined) { return state.key_name; }
    var raw = MMAPI_BAR_DEFAULT_KEY;
    try {
        var cfg = mmapi_config_load("mmapi");
        raw = mmapi_config_get(cfg, "bar_key", MMAPI_BAR_DEFAULT_KEY);
    } catch (err) {
        raw = MMAPI_BAR_DEFAULT_KEY;
    }
    if (raw == undefined || raw == false || raw == "" || raw == "off") {
        state.key_name = "off";
    } else {
        state.key_name = string(raw);
    }
    return state.key_name;
}

// The toggle binding for a configured name. An unknown name warns and falls
// back to the default, and the name the bar ends up on is kept for the console.
function __mmapi_bar_binding(state, name) {
    var binding = mmapi_hotkey_binding_from_name(name);
    if (binding == undefined && name != MMAPI_BAR_DEFAULT_KEY) {
        mmapi_log_warn(MMAPI_BAR_MOD, "mmapi.json bar_key: " + string(name)
            + " is not a hotkey name, using " + MMAPI_BAR_DEFAULT_KEY);
        binding = mmapi_hotkey_binding_from_name(MMAPI_BAR_DEFAULT_KEY);
        name = MMAPI_BAR_DEFAULT_KEY;
    }
    state.key_text = name;
    return binding;
}

// The engine's color constants, pixel sprite, and text palette, and the
// runner's DEBUG_TOOLS, resolved once at install and kept on the state, so the
// draw handler never reads a bare constant. The box colors are the debug
// window's badge colors. A missing sprite skips the backing and the boxes, and
// a missing palette leaves the text in whatever palette the engine bound last.
function __mmapi_bar_resolve_assets(state) {
    var colors = {
        back: 0,
        text: 16777215,
        on: __mmapi_window_rgb(18, 74, 40),
        warn: __mmapi_window_rgb(110, 84, 20),
        off: __mmapi_window_rgb(110, 30, 36),
    };
    try {
        var pal = __mmapi_window_pal();
        colors.on = pal.badge_green;
        colors.warn = pal.badge_yellow;
        colors.off = pal.badge_red;
    } catch (err) {
        // the values above stand
    }
    try {
        colors.back = c_black;
        colors.text = c_white;
    } catch (err) {
        mmapi_log_warn(MMAPI_BAR_MOD, "bar: color constants unresolved, using their values");
    }
    state.colors = colors;
    try {
        state.pixel = spr_pixel;
    } catch (err) {
        state.pixel = undefined;
        mmapi_log_warn(MMAPI_BAR_MOD, "bar: spr_pixel unresolved, drawing no backing");
    }
    // The anchor's generic text palette has a white-on-black column, the one
    // that reads on a dark ground.
    state.lut = undefined;
    try {
        state.lut = {
            sprite: spr_ui_generic_font_lut,
            uvs: sprite_get_uvs(spr_ui_generic_font_lut, 0),
            index: CommonLutIndex.WhitePureBlack,
            kind: DrawKind.AnchorText,
        };
    } catch (err) {
        state.lut = undefined;
        mmapi_log_warn(MMAPI_BAR_MOD, "bar: the text palette is unresolved, the text keeps the engine's current palette");
    }
    // The engine keeps the alignment of the last text it drew, and the game
    // sets one for each of its text nodes. The bar's text starts at its left
    // and its top, so the bar sets that before it draws.
    state.align = undefined;
    try {
        state.align = { left: HorizontalOffset.Left, top: VerticalOffset.Top };
    } catch (err) {
        state.align = undefined;
        mmapi_log_warn(MMAPI_BAR_MOD, "bar: the text alignment is unresolved, the text keeps the engine's current alignment");
    }
    state.flag = __mmapi_console_read_flag();
}

// The text palette. The draw pass inherits whatever palette the engine bound
// for the last text it drew, so the bar binds its own before its text and
// releases it after.
function __mmapi_bar_palette_begin(state) {
    var lut = state[$ "lut"];
    if (lut == undefined) { return; }
    shader_set_texture("u_LutTexture", lut.sprite, 0, "u_LutTexelSize");
    gpu_set_draw_kind(lut.kind, lut.uvs[0], lut.uvs[1], lut.index);
    state.inked = true;
}

function __mmapi_bar_palette_end(state) {
    if (state[$ "lut"] == undefined) { return; }
    gpu_reset_draw_kind();
    state.inked = false;
}

// What the bar hands back to the game after its draw, whether the draw
// finished or threw. The game draws more after the hook. The cursor it draws
// by hand and its final color pass are written for the camera its own UI
// render leaves, which is the full output size, so the bar puts that camera
// back. A palette that a throw left bound is released as well.
function __mmapi_bar_restore(state) {
    try {
        if (state.inked == true) { __mmapi_bar_palette_end(state); }
        var size = window_get_output_dimensions();
        draw_camera_override_camera(0, 0, size[0], size[1]);
    } catch (err) {
        mmapi_warn_rate_limited("bar:restore", MMAPI_BAR_MOD, "bar: handing the draw state back failed: " + string(err));
    }
}

// -- Visibility --------------------------------------------------------

// Show or hide the bar from mod code or the console. Returns the new state.
function mmapi_debug_bar_set_visible(on) {
    var state = __mmapi_bar_state();
    state.visible = (on == true);
    return state.visible;
}

function mmapi_debug_bar_visible() {
    return __mmapi_bar_state().visible;
}

function __mmapi_bar_hotkey_toggle() {
    var state = __mmapi_bar_state();
    mmapi_debug_bar_set_visible(state.visible == false);
}

// -- The line ----------------------------------------------------------
// The bar is one line of pieces. A piece is text, and a piece with a `box`
// color is drawn on a box of that color. Two pieces may be cut to the room
// that is left, the condition of a break and the kinds of failure. A piece
// may carry a shorter form in `brief`, which is tried before it is cut.

function __mmapi_bar_piece(pieces, text, box) {
    var piece = { text: string(text), box: box, cut: false, span: 0, brief: undefined };
    array_push(pieces, piece);
    return piece;
}

// How many times a mod's code has thrown this session inside a call the
// framework made, and which kinds of call. `total` is the number the bar shows.
// `detail` names the kinds and is empty when nothing has failed. One kind reads
// as its word, and several read as a count and a word each. A word is plural
// when its count is above one. `brief` is the words without their counts, for
// a bar with no room for the counts.
function __mmapi_bar_failures() {
    var out = { total: 0, detail: "", brief: "" };
    var counts = __mmapi_failure_counts();
    var kinds = __mmapi_failure_kinds();
    var words = [];
    var numbers = [];
    for (var i = 0; i < array_length(kinds); i++) {
        var count = counts[$ kinds[i]];
        if (is_real(count) == false || count <= 0) { continue; }
        out.total += count;
        var word = kinds[i];
        if (count > 1) { word += "s"; }
        array_push(words, word);
        array_push(numbers, count);
    }
    for (var w = 0; w < array_length(words); w++) {
        if (w > 0) {
            out.detail += ", ";
            out.brief += ", ";
        }
        out.detail += string(numbers[w]) + " " + words[w];
        out.brief += words[w];
    }
    if (array_length(words) == 1) { out.detail = out.brief; }
    return out;
}

// What the agent is stopped at, worded as the debug window words it. A
// breakpoint reads as its condition, and a break made from mod code as its
// label. A break on a hook reads as the hook's name, and a break on an error
// as the mod that threw and where.
function __mmapi_bar_break_text(active) {
    if (active[$ "kind"] == "error") { return __mmapi_debug_error_break_text(active); }
    if (active[$ "kind"] == "hook") { return "hook " + string(active[$ "hook"]); }
    if (active[$ "path"] == undefined) { return string(active[$ "label"]); }
    var value = "";
    try {
        value = __mmapi_window_value_text(active[$ "value"]);
    } catch (err) {
        value = string(active[$ "value"]);
    }
    return string(active[$ "path"]) + " " + string(active[$ "op"]) + " " + value;
}

function __mmapi_bar_build(state) {
    var debug = __mmapi_debug_state();
    var colors = state.colors;
    var pieces = [];
    __mmapi_bar_piece(pieces, __mmapi_window_version_text() + " | Emit=", undefined);
    if (__mmapi_debug_emit_on(debug)) {
        __mmapi_bar_piece(pieces, "On", colors.on);
    } else {
        __mmapi_bar_piece(pieces, "Off", colors.off);
    }
    __mmapi_bar_piece(pieces, " | State=", undefined);
    if (debug.paused != true) {
        __mmapi_bar_piece(pieces, "Running", colors.on);
    } else if (debug.active_break != undefined) {
        __mmapi_bar_piece(pieces, "BREAK", colors.off);
        var condition = __mmapi_bar_piece(pieces, " " + __mmapi_bar_break_text(debug.active_break), undefined);
        condition.cut = true;
    } else {
        __mmapi_bar_piece(pieces, "Paused", colors.warn);
    }
    __mmapi_bar_piece(pieces, " | Frame=" + string(debug.game_frame) + " | Errors=", undefined);
    var failures = __mmapi_bar_failures();
    if (failures.total > 0) {
        __mmapi_bar_piece(pieces, string(failures.total), colors.off);
        var kinds = __mmapi_bar_piece(pieces, " (" + failures.detail + ")", undefined);
        kinds.cut = true;
        kinds.brief = " (" + failures.brief + ")";
    } else {
        __mmapi_bar_piece(pieces, "0", undefined);
    }
    return pieces;
}

// -- Drawing -----------------------------------------------------------

// Under the launch flag the console's `anchor hide` sets BUGGER.hide_ui and
// the display skips the anchor's draw. The hook still fires, so the bar steps
// aside itself. The flag was read at install, and BUGGER may be absent.
function __mmapi_bar_ui_hidden(state) {
    if (state.flag != "on") { return false; }
    var hidden = false;
    try {
        var bugger = global[$ "__bugger"];
        hidden = (bugger != undefined) && (bugger[$ "hide_ui"] == true);
    } catch (err) {
        hidden = false;
    }
    return hidden;
}

// The debug window shows the agent's state itself, and its top edge can sit
// under the bar, so the bar is not drawn while it is open.
function __mmapi_bar_window_open() {
    var open = false;
    try {
        open = mmapi_debug_window_is_open();
    } catch (err) {
        open = false;
    }
    return open;
}

function __mmapi_bar_line_height() {
    var line = 10;
    try {
        var measured = string_height("Ay");
        if (is_real(measured) && measured > 0) { line = measured; }
    } catch (err) {
        line = 10;
    }
    return line;
}

function __mmapi_bar_width(text) {
    var width = string_length(text) * 6;
    try {
        width = string_width(text);
    } catch (err) {
        width = string_length(text) * 6;
    }
    return width;
}

// A text cut to a width with a two-dot ellipsis, measured in the font the
// draw set. A width with no room for a letter and the dots gives nothing.
function __mmapi_bar_clip(text, max_width) {
    if (__mmapi_bar_width(text) <= max_width) { return text; }
    var keep = string_length(text) - 1;
    while (keep >= 1) {
        var cut = string_copy(text, 1, keep) + "..";
        if (__mmapi_bar_width(cut) <= max_width) { return cut; }
        keep -= 1;
    }
    return "";
}

function __mmapi_bar_render(state, ctx) {
    var scale = 1;
    if (is_real(ctx) && ctx > 0) { scale = ctx; }
    var size = window_get_output_dimensions();
    var width = size[0] / scale;
    var height = size[1] / scale;
    draw_camera_override_camera(0, 0, width, height);

    var font = undefined;
    try {
        font = global.__anchor.get_text_font();
    } catch (err) {
        font = undefined;
    }
    if (font != undefined) { draw_set_font(font); }
    if (state.align != undefined) {
        draw_set_halign(state.align.left);
        draw_set_valign(state.align.top);
    }
    var line = __mmapi_bar_line_height();

    // Measure every piece, and give the ones that may be cut the room the
    // others leave. The last of them is fitted first, so the kinds of failure
    // keep their room and a break's condition takes what is left. A piece
    // that does not fit takes its shorter form when it has one, and is cut
    // only when that does not fit either.
    var pieces = __mmapi_bar_build(state);
    var count = array_length(pieces);
    var used = 2 * MMAPI_BAR_INSET;
    var cut_pieces = [];
    for (var i = 0; i < count; i++) {
        var piece = pieces[i];
        if (piece.cut) { array_push(cut_pieces, piece); continue; }
        piece.span = __mmapi_bar_width(piece.text);
        if (piece.box != undefined) { piece.span += 2 * MMAPI_BAR_BOX_PAD; }
        used += piece.span;
    }
    var room = width - used;
    for (var c = array_length(cut_pieces) - 1; c >= 0; c--) {
        var cut_piece = cut_pieces[c];
        if (cut_piece.brief != undefined && __mmapi_bar_width(cut_piece.text) > room) {
            cut_piece.text = cut_piece.brief;
        }
        cut_piece.text = __mmapi_bar_clip(cut_piece.text, room);
        cut_piece.span = __mmapi_bar_width(cut_piece.text);
        room -= cut_piece.span;
    }

    // The backing and the boxes go first, in the engine's plain draw.
    if (state.pixel != undefined) {
        draw_sprite_stretched_ext(state.pixel, 0, 0, 0, width, line + 2 * MMAPI_BAR_PAD, state.colors.back, MMAPI_BAR_ALPHA);
        var box_x = MMAPI_BAR_INSET;
        for (var b = 0; b < count; b++) {
            var boxed = pieces[b];
            if (boxed.box != undefined) {
                draw_sprite_stretched_ext(state.pixel, 0, box_x, MMAPI_BAR_PAD - 1, boxed.span, line + 2, boxed.box, 1.0);
            }
            box_x += boxed.span;
        }
    }

    // Then the text, under the white-on-black palette column.
    __mmapi_bar_palette_begin(state);
    var text_x = MMAPI_BAR_INSET;
    for (var t = 0; t < count; t++) {
        var shown = pieces[t];
        var at = text_x;
        if (shown.box != undefined) { at += MMAPI_BAR_BOX_PAD; }
        if (shown.text != "") {
            draw_text_with_color(at, MMAPI_BAR_PAD, shown.text, 1.0, 1.0, state.colors.text, 1.0);
        }
        text_x += shown.span;
    }
    __mmapi_bar_palette_end(state);
}

// Whether the agent has stopped ticking. Its tick count moves on every frame
// the install drain runs, paused or not. A few draws in a row that see the
// same count mean no drain is running, which is the title screen.
function __mmapi_bar_agent_idle(state) {
    var tick = __mmapi_debug_state().engine_frame;
    if (tick != state.seen_tick) {
        state.seen_tick = tick;
        state.idle_draws = 0;
        return false;
    }
    state.idle_draws += 1;
    return state.idle_draws > MMAPI_BAR_IDLE_DRAWS;
}

// The ui.draw_gui handler. Nothing is drawn while hidden, while the agent is
// off or not ticking, while the launch flag's hide-UI toggle is on, or while
// the debug window is open.
function __mmapi_bar_draw(ctx) {
    var state = __mmapi_bar_state();
    if (state.visible == false) { return; }
    if (__mmapi_debug_state().enabled == false) { return; }
    if (__mmapi_bar_agent_idle(state)) { return; }
    if (__mmapi_bar_ui_hidden(state)) { return; }
    if (__mmapi_bar_window_open()) { return; }
    try {
        __mmapi_bar_render(state, ctx);
    } catch (err) {
        mmapi_warn_rate_limited("bar:draw", MMAPI_BAR_MOD, "bar draw failed: " + string(err));
    }
    __mmapi_bar_restore(state);
}

// -- The per-frame tick ------------------------------------------------
// Runs from Game begin_step via the install drain. One install per session,
// once the agent is enabled.

function mmapi_bar_tick() {
    var debug = __mmapi_debug_state();
    if (__mmapi_debug_is_enabled(debug) == false) { return; }
    var state = __mmapi_bar_state();
    if (state.installed) { return; }
    state.installed = true;
    __mmapi_bar_resolve_assets(state);
    var name = __mmapi_bar_read_key(state);
    try {
        if (name == "off") {
            state.key_text = "off";
        } else {
            var binding = __mmapi_bar_binding(state, name);
            if (binding != undefined) {
                mmapi_hotkey_register_binding(binding, __mmapi_bar_hotkey_toggle, { mod_name: MMAPI_BAR_MOD });
            }
        }
    } catch (err) {
        mmapi_log_warn(MMAPI_BAR_MOD, "bar: the toggle is not registered: " + string(err));
    }
    mmapi_on("ui.draw_gui", __mmapi_bar_draw, { mod_name: MMAPI_BAR_MOD });
    mmapi_log_info(MMAPI_BAR_MOD, "bar: ready, toggle " + string(state.key_text) + ", `mmapi bar on|off` on the console");
}

__mmapi_register_as(mmapi_bar_tick, "mmapi");
