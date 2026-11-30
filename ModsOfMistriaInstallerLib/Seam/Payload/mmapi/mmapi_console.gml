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

// mmapi_console.gml. The bridge between the debug agent and the game's own
// debug console.
//
// The game ships a console, the Bugger (Debug/Bugger.gml, BuggerInitialize.gml,
// UI/Anchor/Menus/BuggerMenu.gml). F2 or Delete opens it, Enter runs a line,
// Tab completes, and Up and Down walk the history. Its registry is a fluent
// API: BUGGER.add_command(BuggerCommand(name).help(..).arg(BuggerArgument(..))
// .subcommand(..).process(fn)). The engine builds it only when the runner
// constant DEBUG_TOOLS is true, which the launch line `--debug-tools=true`
// sets. The bare `--debug-tools` is accepted and does nothing. Every console
// line is also written to the engine log through trace(), so a terminal launch
// shows it on stdout.
//
// This module does three things once the agent is enabled (mmapi.json
// debug_enabled, the same gate as mmapi_debug.gml):
//   * It installs an `mmapi` command tree into the game's console, for the
//     agent's switches and reports, which are status, pause, resume, step,
//     hooks, errors, mods, log, emit, agent, bar, and window. Reading and
//     writing state, calling functions, and the watch and breakpoint lists
//     belong to the debug window (mmapi_window.gml) and are not console
//     commands.
//   * It gives mods mmapi_console_register(name, fn, opts), which publishes a
//     function as a console command and as an entry in the agent's function
//     catalog from one descriptor. "<mod>.<command>" lands as top-level
//     `<mod>` with `<command>` as its subcommand, because console names are
//     single tokens.
//   * With mmapi.json's console key set to "host", it builds the console itself
//     when the launch flag is off, with the two lines Setup.gml runs under the
//     flag, and ticks it every frame, so a plain launch has the console too.
//
// The bridge is per console instance. The engine rebuilds the console in
// Game.gml's cleanup (a return to the title), so every instance is marked when
// it is bridged and a fresh one is bridged again. Two engine facts shape that:
//   * A text node that takes input calls the native start_text_input(), and
//     only set_takes_input(false) calls stop_text_input(). The anchor's shutdown
//     frees the node without that call, so a console open on the way to the
//     title leaves the runner in text-input mode and gameplay keys die. Every
//     fresh console gets one set_takes_input(false) on its input node here.
//   * Nothing resets global.__bugger after boot with the flag off. The reset in
//     create_anchor.gml is file-scope boot code, and the cleanup rebuilds the
//     console only under the flag. A hosted console therefore outlives the
//     cleanup as a struct whose menu is dead, so the host marks the anchor it
//     built against and builds again when that marker is gone, never off
//     BUGGER == undefined.
//
// The bridge also replaces one method on each bridged console, the menu's
// post, with a wrapper that splits a line at the console's width before the
// original draws it. It is the only place this module alters the game's own
// behavior instead of adding to it, and it is kept that way.
//
// The host leaves the save untouched. new Bugger() spawns its menu through
// ANCHOR.spawn_menu, which counts the open in GAME_STATS.menu_opens, a
// serialized stat, so the host reads the counter before the build and writes
// it back after. Without the flag there is no obj_cosmic_debug, so the game's
// commands that drive it fail inside the console's own catch, and the display
// ignores BUGGER.hide_ui. The console is built from the first world frame of a
// loaded save, because the install drain never runs on the title screen.
//
// Console values arrive as strings. One literal parser, which the debug
// window's value fields share, reads one as true, false, null, a number, @path
// for a live value, or else text.
//
// Three engine constraints are honored throughout (see mmapi.gml and
// mmapi_debug.gml). Every call into mod code or the console sits in a plain
// try/catch. `default` is a reserved word and is written through the string
// accessor. Nothing here calls a function that the game's scripts call only
// from their debug code, since a call there does not show the engine has it.

#macro MMAPI_CONSOLE_MOD "mmapi"

// -- State -------------------------------------------------------------

function __mmapi_console_state() {
    if (global[$ "__mmapi_console"] == undefined) {
        global.__mmapi_console = {
            registry: {},          // name -> { name, fn, mod_name, description, args, head, sub, rev, sign }
            order: [],             // registration order, which is the order commands are installed in
            generation: 0,         // bumps per registration, so a bridged console re-syncs when it lags
            mode: undefined,       // "auto", "host", or "off", read once from mmapi.json's "console" key
            flag: undefined,       // DEBUG_TOOLS on the first tick: "on", "off", or "unknown"
            announced: false,      // the one-line boot report was logged
            installs: 0,           // console instances bridged this session
            refused: {},           // names refused because the game or the framework owns them, warned once each
            hosted: false,         // the current console was built here, so this module ticks it
            hosts: 0,              // consoles built here this session
            host_failed: false,    // a build threw, so host mode is off for the session
        };
    }
    return global.__mmapi_console;
}

// The "console" key of mmapi.json: "auto" bridges into a console the engine
// built, "host" also builds one when the launch flag is off, "off" leaves the
// console alone. Read once, at gameplay time.
function __mmapi_console_mode(state) {
    if (state.mode == undefined) {
        var mode = "auto";
        try {
            var cfg = mmapi_config_load("mmapi");
            var raw = mmapi_config_get(cfg, "console", "auto");
            if (raw == "off" || raw == "auto" || raw == "host") {
                mode = raw;
            } else {
                mmapi_log_warn(MMAPI_CONSOLE_MOD, "mmapi.json console: unknown mode " + string(raw) + ", using auto");
            }
        } catch (err) {
            mode = "auto";
        }
        state.mode = mode;
    }
    return state.mode;
}

// The console the engine built. BUGGER is `global.__bugger` in create_anchor.gml,
// read through the accessor so an absent console is a plain undefined.
function __mmapi_console_bugger() {
    return global[$ "__bugger"];
}

// DEBUG_TOOLS is a runner constant, not GML. Read once and guarded, so an
// unbound name on a future build reads as "unknown" instead of throwing.
function __mmapi_console_read_flag() {
    var flag = "unknown";
    try {
        if (DEBUG_TOOLS == true) { flag = "on"; } else { flag = "off"; }
    } catch (err) {
        flag = "unknown";
    }
    return flag;
}

// -- Output ------------------------------------------------------------

// One line on the console, wrapped to its width. post() interprets no format
// placeholders and also writes each piece to the engine log. A bridged console
// wraps inside post as well, and a piece that already fits passes through
// that unchanged. Without a console the line goes to the mmapi log instead,
// unwrapped.
function __mmapi_console_say(text) {
    var bugger = __mmapi_console_bugger();
    if (bugger == undefined) {
        mmapi_log_info(MMAPI_CONSOLE_MOD, string(text));
        return;
    }
    var lines = __mmapi_console_wrap(bugger[$ "cli"], string(text));
    try {
        for (var i = 0; i < array_length(lines); i++) {
            bugger.cli.post(lines[i]);
        }
    } catch (err) {
        mmapi_log_warn(MMAPI_CONSOLE_MOD, "console post failed: " + string(err));
    }
}

// The console's log node draws every posted line as it is, so a line wider
// than the window is cut at the edge. Lines are wrapped at the character
// count the console's own window and font allow, with a fallback when either
// cannot be measured.
function __mmapi_console_line_cap(cli) {
    var cap = 110;
    try {
        var width = cli.window.get_width() - 16;
        var font = cli.cli_log.get_font();
        var sample = "abcdefghijklmnopqrstuvwxyz0123456789 ,.:=_";
        var per_char = string_width_font(sample, font) / string_length(sample);
        if (width > 0 && per_char > 0) { cap = floor(width / per_char); }
    } catch (err) {
        cap = 110;
    }
    if (cap < 20) { cap = 20; }
    return cap;
}

function __mmapi_console_words(text) {
    var words = [];
    var word = "";
    var len = string_length(text);
    for (var i = 1; i <= len; i++) {
        var ch = string_char_at(text, i);
        if (ch == " ") {
            if (word != "") {
                array_push(words, word);
                word = "";
            }
        } else {
            word += ch;
        }
    }
    if (word != "") { array_push(words, word); }
    return words;
}

function __mmapi_console_push_line(out, line, indent) {
    if (array_length(out) > 0) { line = indent + line; }
    array_push(out, line);
}

// Greedy word wrap. Continuation lines carry a two-space indent, and a word
// longer than a line (a JSON value has no spaces) is cut at the width.
function __mmapi_console_wrap(cli, text) {
    var cap = __mmapi_console_line_cap(cli);
    if (string_length(text) <= cap) { return [text]; }
    var indent = "  ";
    var out = [];
    var line = "";
    var words = __mmapi_console_words(text);
    for (var w = 0; w < array_length(words); w++) {
        var word = words[w];
        var budget = cap;
        if (array_length(out) > 0) { budget = cap - string_length(indent); }
        if (line != "" && string_length(line) + 1 + string_length(word) <= budget) {
            line += " " + word;
            continue;
        }
        if (line != "") {
            __mmapi_console_push_line(out, line, indent);
            line = "";
            budget = cap - string_length(indent);
        }
        while (string_length(word) > budget) {
            __mmapi_console_push_line(out, string_copy(word, 1, budget), indent);
            word = string_copy(word, budget + 1, string_length(word) - budget);
            budget = cap - string_length(indent);
        }
        line = word;
    }
    if (line != "") { __mmapi_console_push_line(out, line, indent); }
    return out;
}

// The console's log node draws each posted line as it is, so the game's own
// lines, such as the one its help command builds from every name, run past the
// window edge. Each bridged instance has its post replaced with this one. It
// wraps the text at the console's width and hands every piece to the original
// post, which draws it and writes it to the engine log. Setting the field on
// the menu struct overrides its constructor method, the same way the help
// formatter is installed. The original is stored on the struct and called as a
// method, which keeps self bound to the menu.
function __mmapi_console_post_wrapped(text) {
    var cli = self;
    var lines = [string(text)];
    try {
        lines = __mmapi_console_wrap(cli, string(text));
    } catch (err) {
        lines = [string(text)];
    }
    for (var i = 0; i < array_length(lines); i++) {
        cli.__mmapi_post_original(lines[i]);
    }
}

// Install the wrapper once per console instance. A console without a menu, or
// a menu without a post, keeps what it has.
function __mmapi_console_wrap_output(bugger) {
    try {
        var cli = bugger.cli;
        if (cli[$ "__mmapi_post_original"] != undefined) { return; }
        cli[$ "__mmapi_post_original"] = cli.post;
        cli[$ "post"] = __mmapi_console_post_wrapped;
    } catch (err) {
        mmapi_log_warn(MMAPI_CONSOLE_MOD, "console output wrap not installed: " + string(err));
    }
}

// The most characters of a value a console line shows.
#macro MMAPI_CONSOLE_SHOW_MAX 400

// A value for a console line, as compact JSON clipped to one line's worth. The
// bounded encoder stops one character past the clip, so a large value costs the
// line and not the value.
function __mmapi_console_show(value) {
    if (mmapi_debug_is_unresolved(value)) { return "<unresolved>"; }
    var text = __mmapi_debug_display_text(value, __mmapi_debug_json_preview(value, MMAPI_CONSOLE_SHOW_MAX + 1));
    if (string_length(text) > MMAPI_CONSOLE_SHOW_MAX) { text = string_copy(text, 1, MMAPI_CONSOLE_SHOW_MAX) + "..."; }
    return text;
}

// A thrown value for a line on the console or in the debug window, as the
// message without the VM backtrace that the engine appends to an error that
// crossed a native call, which neither has the room for. The full text still
// reaches the log.
function __mmapi_console_error_text(err) {
    var text = string(err);
    var cut = string_pos("VM backtrace", text);
    if (cut > 0) { text = string_copy(text, 1, cut - 1); }
    var len = string_length(text);
    while (len > 0) {
        var last = string_char_at(text, len);
        if (last == " " || last == "\n" || last == "\r") {
            text = string_copy(text, 1, len - 1);
            len -= 1;
            continue;
        }
        if (len >= 2 && string_copy(text, len - 1, 2) == "\\n") {
            text = string_copy(text, 1, len - 2);
            len -= 2;
            continue;
        }
        break;
    }
    return text;
}

// -- Literal parsing ---------------------------------------------------

// An optional sign, digits, and at most one fraction point, nothing else.
function __mmapi_console_is_number(text) {
    var len = string_length(text);
    if (len == 0) { return false; }
    var i = 1;
    var first = string_char_at(text, 1);
    if (first == "-" || first == "+") { i = 2; }
    var digits = 0;
    var points = 0;
    while (i <= len) {
        var ch = string_char_at(text, i);
        if (ch == ".") {
            points += 1;
            if (points > 1) { return false; }
        } else if (string_pos(ch, "0123456789") == 0) {
            return false;
        } else {
            digits += 1;
        }
        i += 1;
    }
    return digits > 0;
}

// The console hands every argument over as a string. This turns one into the
// value a mod or the agent expects, which is true, false, null (undefined), a number,
// `@path` as a {"$ref": path} live reference, and anything else as text.
function mmapi_console_parse_value(text) {
    if (is_string(text) == false) { return text; }
    if (text == "true") { return true; }
    if (text == "false") { return false; }
    if (text == "null" || text == "undefined") { return undefined; }
    if (__mmapi_console_is_number(text)) { return real(text); }
    if (string_length(text) > 1 && string_char_at(text, 1) == "@") {
        var ref = {};
        ref[$ "$ref"] = string_copy(text, 2, string_length(text) - 1);
        return ref;
    }
    return text;
}

// A registered command's argument, coerced by its descriptor type. A default
// the console filled in is already typed and passes through.
function __mmapi_console_coerce(raw, kind) {
    if (raw == undefined) { return undefined; }
    if (is_string(raw) == false) { return raw; }
    if (kind == "string") { return raw; }
    if (kind == "number" || kind == "int" || kind == "real" || kind == "float") {
        if (__mmapi_console_is_number(raw)) { return real(raw); }
        return raw;
    }
    if (kind == "bool") {
        if (raw == "true" || raw == "1") { return true; }
        if (raw == "false" || raw == "0") { return false; }
        return raw;
    }
    return mmapi_console_parse_value(raw);
}

// -- The mmapi command tree --------------------------------------------
// Every body runs under the console's own try/catch.

function __mmapi_console_cmd_usage(args) {
    __mmapi_console_say("Commands: status, pause, resume, step, hooks, errors, mods, log, emit, agent, bar, window. `mmapi help` describes each.");
}

// The agent's state on one line, with the break it is paused at on a second.
// `status console` reports this bridge instead.
function __mmapi_console_cmd_status(args) {
    var topic = args[$ "topic"];
    if (topic == "console") {
        var state = __mmapi_console_state();
        var builder = "built by the game";
        if (state.hosted) { builder = "hosted by mmapi"; }
        __mmapi_console_say("Console: " + builder + ", mode " + string(state.mode) + ", launch flag " + string(state.flag));
        // A registration that was refused is in no console.
        var bridged = array_length(state.order) - array_length(struct_get_names(state.refused));
        __mmapi_console_say("Bridged: " + __mmapi_console_counted(state.installs, "instance") + ", "
            + __mmapi_console_counted(bridged, "mod command"));
        return;
    }
    if (topic != undefined) {
        __mmapi_console_say("Usage: mmapi status [console]");
        return;
    }
    var debug = __mmapi_debug_state();
    if (debug.enabled != true) {
        __mmapi_console_say("Agent: disabled");
        return;
    }
    var running = "running";
    if (__mmapi_debug_sits_paused(debug)) { running = "paused"; }
    var emit = "off";
    if (__mmapi_debug_emit_on(debug)) { emit = "on"; }
    __mmapi_console_say("Agent: " + running + ", game_frame " + string(debug.game_frame) + ", emit " + emit);
    var active = debug.active_break;
    if (active == undefined || __mmapi_debug_sits_paused(debug) == false) { return; }
    if (active[$ "kind"] == "error") {
        __mmapi_console_say("Break: " + __mmapi_debug_error_break_text(active));
    } else if (active[$ "kind"] == "hook") {
        __mmapi_console_say("Break: hook " + string(active[$ "hook"]));
    } else if (active[$ "path"] != undefined) {
        __mmapi_console_say("Break: " + string(active[$ "path"]) + " " + string(active[$ "op"]) + " " + __mmapi_console_show(active[$ "value"]));
    } else {
        __mmapi_console_say("Break: " + string(active[$ "label"]));
    }
}

// Pause, resume, and step are made by the agent's pass, which does not run
// while the agent is switched off. Each says so then, and does nothing.
function __mmapi_console_agent_off() {
    if (__mmapi_debug_state().enabled == true) { return false; }
    __mmapi_console_say("The agent is off. `mmapi agent on` turns it on.");
    return true;
}

function __mmapi_console_cmd_pause(args) {
    if (__mmapi_console_agent_off()) { return; }
    var debug = __mmapi_debug_state();
    debug.paused = true;
    debug.step_request = false;
    debug.resume_request = false;
    __mmapi_console_say("Paused: game_frame " + string(debug.game_frame));
}

function __mmapi_console_cmd_resume(args) {
    if (__mmapi_console_agent_off()) { return; }
    var debug = __mmapi_debug_state();
    __mmapi_debug_request_resume(debug);
    __mmapi_console_say("Resumed");
}

function __mmapi_console_cmd_step(args) {
    if (__mmapi_console_agent_off()) { return; }
    var debug = __mmapi_debug_state();
    if (debug.paused == false) {
        __mmapi_console_say("Cannot step: not paused");
        return;
    }
    __mmapi_debug_request_step(debug);
    __mmapi_console_say("Stepped: game_frame " + string(debug.game_frame) + " -> " + string(debug.game_frame + 1));
}

// A list of names in the mmapi log under one label, eight to a line.
function __mmapi_console_log_names(label, names) {
    var count = array_length(names);
    var line = "";
    var held = 0;
    for (var i = 0; i < count; i++) {
        if (held > 0) { line += ", "; }
        line += string(names[i]);
        held += 1;
        if (held == 8 || i == count - 1) {
            mmapi_log_info(MMAPI_CONSOLE_MOD, "[liveness] " + label + ": " + line);
            line = "";
            held = 0;
        }
    }
}

// A count with its noun, plural unless the count is one.
// Example: (1, "mod") -> "1 mod", (3, "mod") -> "3 mods"
function __mmapi_console_counted(count, noun) {
    if (count == 1) { return "1 " + noun; }
    return string(count) + " " + noun + "s";
}

// The names of a struct of counts, the highest count first and by name within
// a tie.
function __mmapi_console_names_by_count(counts) {
    var names = struct_get_names(counts);
    array_sort(names, true);
    for (var i = 1; i < array_length(names); i++) {
        var moved = names[i];
        var at = i - 1;
        while (at >= 0 && counts[$ names[at]] < counts[$ moved]) {
            names[at + 1] = names[at];
            at -= 1;
        }
        names[at + 1] = moved;
    }
    return names;
}

// The handler failures as a section of the hooks report. A heading says how
// many mods have a handler that threw and over how many hooks. One row a mod
// follows with its count, the most first, and under each mod one row for each
// hook its failures were on, the most first. A mod shows five hooks at the
// most, and a line says how many more there are. Nothing is printed when no
// handler has thrown.
function __mmapi_console_say_hook_errors(errors) {
    var mods = __mmapi_console_names_by_count(errors);
    var mod_count = array_length(mods);
    if (mod_count == 0) { return; }
    var hooks = {};
    var sites = __mmapi_hook_error_sites();
    for (var m = 0; m < mod_count; m++) {
        var seen = sites[$ mods[m]];
        if (seen == undefined) { continue; }
        var failed = struct_get_names(seen);
        for (var h = 0; h < array_length(failed); h++) { hooks[$ failed[h]] = true; }
    }
    __mmapi_console_say("Errors: " + __mmapi_console_counted(mod_count, "mod") + ", "
        + __mmapi_console_counted(array_length(struct_get_names(hooks)), "hook"));
    for (var r = 0; r < mod_count; r++) {
        __mmapi_console_say("  " + mods[r] + ": " + string(errors[$ mods[r]]));
        var by_hook = sites[$ mods[r]];
        if (by_hook == undefined) { continue; }
        var names = __mmapi_console_names_by_count(by_hook);
        var count = array_length(names);
        var shown = count;
        if (shown > 5) { shown = 5; }
        for (var n = 0; n < shown; n++) {
            __mmapi_console_say("    " + names[n] + ": " + string(by_hook[$ names[n]]));
        }
        if (count > shown) { __mmapi_console_say("    " + string(count - shown) + " more not shown"); }
    }
}

function __mmapi_console_cmd_hooks(args) {
    var report = args[$ "report"];
    if (report == undefined) { report = "stats"; }
    if (report == "stats") {
        var stats = mmapi_hook_stats();
        var names = struct_get_names(stats.hooks);
        array_sort(names, true);
        var count = array_length(names);
        __mmapi_console_say("Hooks: " + string(count) + " with handlers");
        var shown = count;
        if (shown > 60) { shown = 60; }
        for (var i = 0; i < shown; i++) {
            __mmapi_console_say("  " + names[i] + ": " + string(stats.hooks[$ names[i]]));
        }
        if (count > shown) { __mmapi_console_say("  " + string(count - shown) + " more not shown"); }
        __mmapi_console_say_hook_errors(stats.errors);
        return;
    }
    if (report == "wiring") {
        var hook = args[$ "hook"];
        if (is_string(hook) == false || hook == "") {
            __mmapi_console_say("Usage: mmapi hooks wiring <hook>");
            return;
        }
        var wiring = mmapi_hook_stats().wiring[$ __mmapi_hook_stats_key(hook)];
        if (is_array(wiring) == false || array_length(wiring) == 0) {
            __mmapi_console_say("No handlers: " + hook);
            return;
        }
        __mmapi_console_say("Handlers: " + hook + ", " + string(array_length(wiring)) + " in dispatch order");
        for (var w = 0; w < array_length(wiring); w++) {
            var entry = wiring[w];
            __mmapi_console_say("  " + string(w) + ": " + string(entry.mod_name) + " " + string(entry.kind) + " priority " + string(entry.priority));
        }
        return;
    }
    if (report == "liveness") {
        var live = mmapi_hook_liveness();
        var counted = struct_get_names(live.counts);
        var summary = string(array_length(counted)) + " fired, "
            + string(array_length(live.silent)) + " silent, "
            + string(array_length(live.undeclared)) + " undeclared";
        __mmapi_console_say("Liveness: " + summary);
        // Most hooks are silent in most sessions, so the names run to far more
        // lines than the console holds. They go to the log in full, and the
        // console says where.
        if (array_length(live.silent) + array_length(live.undeclared) == 0) { return; }
        if (mmapi_log_file_on() == false || mmapi_log_get_level() > MmapiLogLevel.Info) {
            __mmapi_console_say("Full list: not written, the log is off or its level is above info");
            return;
        }
        mmapi_log_info(MMAPI_CONSOLE_MOD, "[liveness] " + summary);
        __mmapi_console_log_names("silent", live.silent);
        __mmapi_console_log_names("undeclared", live.undeclared);
        if (__mmapi_log_buffer(MMAPI_CONSOLE_MOD).pending > 0) { mmapi_log_flush(MMAPI_CONSOLE_MOD); }
        __mmapi_console_say("Full list: mmapi.log");
        return;
    }
    __mmapi_console_say("Usage: mmapi hooks [stats|wiring <hook>|liveness]");
}

// One row for each kind a set of counts holds, in the order the bar names
// them. A kind's word is plural when its count is above one.
function __mmapi_console_say_error_kinds(counts) {
    var kinds = __mmapi_failure_kinds();
    for (var i = 0; i < array_length(kinds); i++) {
        var count = counts[$ kinds[i]];
        if (is_real(count) == false || count <= 0) { continue; }
        var word = kinds[i];
        if (count > 1) { word += "s"; }
        __mmapi_console_say("    " + word + ": " + string(count));
    }
}

// `mmapi errors`. Every time a mod's code has thrown this session inside a
// call the framework made, by the mod whose code threw and then by kind. The
// mods come with the most failures first, twenty at the most. A call the agent
// made by path has no owner, so it has a row of its own after the mods and is
// not counted as one.
function __mmapi_console_cmd_errors(args) {
    var tally = __mmapi_errors();
    if (tally.total <= 0) {
        __mmapi_console_say("Errors: none");
        return;
    }
    var totals = {};
    var owners = struct_get_names(tally.mods);
    for (var i = 0; i < array_length(owners); i++) {
        totals[$ owners[i]] = tally.mods[$ owners[i]].total;
    }
    var mods = __mmapi_console_names_by_count(totals);
    var mod_count = array_length(mods);
    __mmapi_console_say("Errors: " + __mmapi_console_counted(mod_count, "mod") + ", "
        + __mmapi_console_counted(tally.total, "error"));
    var shown = mod_count;
    if (shown > 20) { shown = 20; }
    for (var m = 0; m < shown; m++) {
        __mmapi_console_say("  " + mods[m] + ": " + string(totals[$ mods[m]]));
        __mmapi_console_say_error_kinds(tally.mods[$ mods[m]]);
    }
    if (mod_count > shown) { __mmapi_console_say("  " + string(mod_count - shown) + " more not shown"); }
    if (tally.path_calls > 0) {
        __mmapi_console_say("  (path call): " + string(tally.path_calls));
        __mmapi_console_say_error_kinds({ call: tally.path_calls });
    }
}

function __mmapi_console_cmd_mods(args) {
    var mods = global[$ "__mmapi_mods"];
    if (mods == undefined) {
        __mmapi_console_say("Mods: none declared");
        return;
    }
    var names = struct_get_names(mods);
    array_sort(names, true);
    __mmapi_console_say("Mods: " + string(array_length(names)) + " declared");
    for (var i = 0; i < array_length(names); i++) {
        var record = mods[$ names[i]];
        __mmapi_console_say("  " + names[i] + " " + string(record[$ "version"]));
    }
}

// mmapi_log_level_from_string reads any unknown text as Info, so the names are
// checked here first and a typo is refused instead of silently going quiet.
function __mmapi_console_cmd_log(args) {
    var text = args[$ "level"];
    var known = false;
    if (is_string(text)) {
        var lower = string_lower(text);
        known = (lower == "trace" || lower == "debug" || lower == "info" || lower == "warn" || lower == "warning" || lower == "error");
    }
    if (known == false) {
        __mmapi_console_say("Usage: mmapi log <trace|debug|info|warn|error>");
        return;
    }
    mmapi_log_set_level(mmapi_log_level_from_string(text));
    __mmapi_console_say("Log level: " + text);
}

function __mmapi_console_cmd_emit(args) {
    var debug = __mmapi_debug_state();
    var text = args[$ "state"];
    if (text != "on" && text != "off") {
        __mmapi_console_say("Usage: mmapi emit <on|off>");
        return;
    }
    debug.emit = (text == "on");
    // The switch is one of two things that turn emit on. With it off and a
    // client's control file still asking, emit stays on.
    if (debug.emit == false && __mmapi_debug_emit_on(debug)) {
        __mmapi_console_say("Emit: on, a client is asking for it");
        return;
    }
    __mmapi_console_say("Emit: " + text);
}

function __mmapi_console_cmd_agent(args) {
    var text = args[$ "state"];
    if (text != "on" && text != "off") {
        __mmapi_console_say("Usage: mmapi agent <on|off>");
        return;
    }
    mmapi_debug_set_enabled(text == "on");
    if (text == "on") {
        __mmapi_console_say("Agent: enabled from the next frame");
    } else {
        __mmapi_console_say("Agent: disabled. A paused game runs on. The console keeps its commands until the game rebuilds it.");
    }
}

// The status bar (mmapi_bar.gml), the same toggle as its hotkey.
function __mmapi_console_cmd_bar(args) {
    var text = args[$ "state"];
    if (text == undefined) {
        var shown = "hidden";
        if (mmapi_debug_bar_visible()) { shown = "shown"; }
        __mmapi_console_say("Bar: " + shown + ", " + __mmapi_console_toggle_text(__mmapi_bar_state().key_text, "mmapi bar on|off"));
        return;
    }
    if (text != "on" && text != "off") {
        __mmapi_console_say("Usage: mmapi bar [on|off]");
        return;
    }
    mmapi_debug_bar_set_visible(text == "on");
    if (text == "on") {
        __mmapi_console_say("Bar: shown");
    } else {
        __mmapi_console_say("Bar: hidden");
    }
}

// The debug window (mmapi_window.gml), the same toggle as its hotkey.
function __mmapi_console_cmd_window(args) {
    var text = args[$ "state"];
    if (text == undefined) {
        var shown = "closed";
        if (mmapi_debug_window_is_open()) { shown = "open"; }
        __mmapi_console_say("Window: " + shown + ", " + __mmapi_console_toggle_text(__mmapi_window_state().key_text, "mmapi window on|off"));
        return;
    }
    if (text != "on" && text != "off") {
        __mmapi_console_say("Usage: mmapi window [on|off]");
        return;
    }
    if (text == "off") {
        if (mmapi_debug_window_close() == "not_open") {
            __mmapi_console_say("Window: already closed");
        } else {
            __mmapi_console_say("Window: closed");
        }
        return;
    }
    var result = mmapi_debug_window_open();
    if (result == "opened") {
        __mmapi_console_say("Window: opened");
    } else if (result == "already_open") {
        __mmapi_console_say("Window: already open");
    } else if (result == "disabled") {
        __mmapi_console_say("Cannot open: the debug agent is off");
    } else if (result == "no_world") {
        __mmapi_console_say("Cannot open: no world room is loaded");
    } else {
        __mmapi_console_say("Cannot open: the build failed, see mmapi.log");
    }
}

// -- Help --------------------------------------------------------------
// The console prints a command's help with every argument on one line, which
// the window cuts. A mod's command gets this formatter instead, one wrapped
// line per argument and per subcommand. The `mmapi` command has a shorter
// help of its own, further down. The console calls
// display_help_message as a method on the command struct, so `self` is the
// command, and setting the field on the struct replaces the method.

// An optional argument, marked so the formatter can tell. The console's own
// optional flag shares its name with the optional() method, so it is not read
// unless it is a plain Boolean.
function __mmapi_console_optional_arg(name, default_value) {
    var arg = BuggerArgument(name).optional(default_value);
    arg[$ "__mmapi_optional"] = true;
    return arg;
}

function __mmapi_console_arg_is_optional(arg) {
    if (arg[$ "__mmapi_optional"] == true) { return true; }
    var flag = arg[$ "optional"];
    return (typeof(flag) == "bool" && flag == true);
}

// " <PATH> [VALUE]" from a command's argument list.
function __mmapi_console_signature(cmd) {
    var text = "";
    try {
        for (var i = 0; i < cmd.args.count(); i++) {
            var arg = cmd.args.get(i);
            var token = string_upper(string(arg.name));
            if (__mmapi_console_arg_is_optional(arg)) {
                text += " [" + token + "]";
            } else {
                text += " <" + token + ">";
            }
        }
    } catch (err) {
        text = "";
    }
    return text;
}

function __mmapi_console_values_text(values) {
    if (is_array(values) == false || array_length(values) == 0) { return ""; }
    var shown = array_length(values);
    if (shown > 8) { shown = 8; }
    var text = "";
    for (var i = 0; i < shown; i++) {
        if (i > 0) { text += ", "; }
        text += string(values[i]);
    }
    if (array_length(values) > shown) { text += ", ..."; }
    return text;
}

function __mmapi_console_print_help() {
    var cmd = self;
    try {
        __mmapi_console_say(string(cmd.name) + __mmapi_console_signature(cmd));
        if (cmd.help_text != undefined) { __mmapi_console_say("  " + string(cmd.help_text)); }
        var arg_count = cmd.args.count();
        if (arg_count > 0) {
            __mmapi_console_say("ARGUMENTS:");
            for (var i = 0; i < arg_count; i++) {
                var arg = cmd.args.get(i);
                var line = "  " + string(arg.name);
                if (__mmapi_console_arg_is_optional(arg)) {
                    line += " [optional";
                    if (arg.default_value != undefined) { line += ", default " + string(arg.default_value); }
                    line += "]";
                }
                var values = __mmapi_console_values_text(arg[$ "values"]);
                if (values != "") { line += " one of " + values; }
                if (arg.help_text != undefined) { line += "  " + string(arg.help_text); }
                __mmapi_console_say(line);
            }
        }
        var keys = cmd.subcommands.keys();
        if (array_length(keys) > 0) {
            __mmapi_console_say("SUBCOMMANDS:");
            for (var k = 0; k < array_length(keys); k++) {
                var sub = cmd.subcommands.get(keys[k]);
                var sub_line = "  " + string(sub.name) + __mmapi_console_signature(sub);
                if (sub.help_text != undefined) { sub_line += "  " + string(sub.help_text); }
                __mmapi_console_say(sub_line);
            }
        }
    } catch (err) {
        __mmapi_console_say("Help unavailable: " + string(err));
    }
}

// Install the formatter on a command and every subcommand it carries.
function __mmapi_console_adopt_help(cmd) {
    cmd[$ "display_help_message"] = __mmapi_console_print_help;
    try {
        var keys = cmd.subcommands.keys();
        for (var k = 0; k < array_length(keys); k++) {
            __mmapi_console_adopt_help(cmd.subcommands.get(keys[k]));
        }
    } catch (err) {
        // a command without a subcommand map keeps its own help
    }
    return cmd;
}

// A hotkey's name in brackets after a few words, or the words alone when the
// key is turned off.
function __mmapi_console_with_key(words, key_text) {
    if (is_string(key_text) == false || key_text == "" || key_text == "off") { return words; }
    return words + " (" + key_text + ")";
}

// How a surface is toggled, for its status line. The hotkey comes first when
// one is set, and the command stands alone when the key is turned off.
function __mmapi_console_toggle_text(key_text, command) {
    if (is_string(key_text) == false || key_text == "" || key_text == "off") { return "toggle with `" + command + "`"; }
    return "toggle with " + key_text + " or `" + command + "`";
}

// The subcommands in the order `mmapi help` lists them. `usage` is how one is
// typed, with its choices, and `summary` is the few words beside it. The list
// is built when it is printed, since the bar and the window settle their
// hotkeys after the tree is built.
function __mmapi_console_command_list() {
    var bar_key = undefined;
    var window_key = undefined;
    try { bar_key = __mmapi_bar_state().key_text; } catch (err) { bar_key = undefined; }
    try { window_key = __mmapi_window_state().key_text; } catch (err) { window_key = undefined; }
    return [
        { name: "status", usage: "status [console]", summary: "The agent's state, or the console's" },
        { name: "pause", usage: "pause", summary: "Pause the game (F9)" },
        { name: "resume", usage: "resume", summary: "Resume the game (F9)" },
        { name: "step", usage: "step", summary: "Advance one frame while paused (F10)" },
        { name: "hooks", usage: "hooks [stats|wiring <hook>|liveness]", summary: "Hook reports" },
        { name: "errors", usage: "errors", summary: "Errors by mod and kind" },
        { name: "mods", usage: "mods", summary: "Declared mods and their versions" },
        { name: "log", usage: "log <level>", summary: "Set the log level" },
        { name: "emit", usage: "emit <on|off>", summary: "The state.json snapshot" },
        { name: "agent", usage: "agent <on|off>", summary: "Enable or disable the agent" },
        { name: "bar", usage: "bar [on|off]", summary: __mmapi_console_with_key("The debug bar", bar_key) },
        { name: "window", usage: "window [on|off]", summary: __mmapi_console_with_key("The debug window", window_key) },
    ];
}

// `mmapi help`. One line per subcommand, short enough not to wrap.
function __mmapi_console_print_mmapi_help() {
    try {
        __mmapi_console_say("Commands:");
        var list = __mmapi_console_command_list();
        for (var i = 0; i < array_length(list); i++) {
            __mmapi_console_say("  " + list[i].usage + ": " + list[i].summary);
        }
        __mmapi_console_say("`mmapi <command> help` describes one.");
    } catch (err) {
        __mmapi_console_say("Help unavailable: " + string(err));
    }
}

// `mmapi <subcommand> help`. One line in the form `mmapi help` uses, how the
// subcommand is typed and then what it does in full. The console calls this as
// a method on the subcommand, so `self` is that command.
function __mmapi_console_print_mmapi_sub_help() {
    var cmd = self;
    try {
        var line = string(cmd[$ "__mmapi_usage"]);
        if (cmd.help_text != undefined) { line += ": " + string(cmd.help_text); }
        __mmapi_console_say(line);
    } catch (err) {
        __mmapi_console_say("Help unavailable: " + string(err));
    }
}

// The whole tree, built fresh for each console instance. Argument lists give
// the console its completion.
function __mmapi_console_build_tree() {
    var tree = BuggerCommand("mmapi")
        .help("The MMAPI debug agent. `mmapi help` lists the subcommands.")
        .author(MMAPI_CONSOLE_MOD)
        .process(__mmapi_console_cmd_usage);
    tree.subcommand(BuggerCommand("status")
        .help("The agent's state, and the break it is paused at. `status console` reports the console bridge.")
        .arg(__mmapi_console_optional_arg("topic", undefined).values(["console"]))
        .process(__mmapi_console_cmd_status));
    tree.subcommand(BuggerCommand("pause")
        .help("Pause the game. Same as F9.")
        .process(__mmapi_console_cmd_pause));
    tree.subcommand(BuggerCommand("resume")
        .help("Resume the game. Same as F9.")
        .process(__mmapi_console_cmd_resume));
    tree.subcommand(BuggerCommand("step")
        .help("Advance one frame while paused. Same as F10.")
        .process(__mmapi_console_cmd_step));
    tree.subcommand(BuggerCommand("hooks")
        .help("Hook reports. `stats` counts handlers and failures, `wiring <hook>` lists one hook's handlers in order, and `liveness` writes the silent hooks to the mmapi log.")
        .arg(__mmapi_console_optional_arg("report", "stats").values(["stats", "wiring", "liveness"]))
        .arg(__mmapi_console_optional_arg("hook", undefined))
        .process(__mmapi_console_cmd_hooks));
    tree.subcommand(BuggerCommand("errors")
        .help("This session's errors, by mod and kind.")
        .process(__mmapi_console_cmd_errors));
    tree.subcommand(BuggerCommand("mods")
        .help("The declared mods and their versions.")
        .process(__mmapi_console_cmd_mods));
    tree.subcommand(BuggerCommand("log")
        .help("Set the log level to trace, debug, info, warn, or error.")
        .arg(BuggerArgument("level").values(["trace", "debug", "info", "warn", "error"]))
        .process(__mmapi_console_cmd_log));
    tree.subcommand(BuggerCommand("emit")
        .help("Turn the state.json snapshot on or off.")
        .arg(BuggerArgument("state").values(["on", "off"]))
        .process(__mmapi_console_cmd_emit));
    tree.subcommand(BuggerCommand("agent")
        .help("Enable or disable the debug agent for this session.")
        .arg(BuggerArgument("state").values(["on", "off"]))
        .process(__mmapi_console_cmd_agent));
    tree.subcommand(BuggerCommand("bar")
        .help("Show or hide the debug bar. Same as its hotkey. Alone, it reports whether the bar is shown.")
        .arg(__mmapi_console_optional_arg("state", undefined).values(["on", "off"]))
        .process(__mmapi_console_cmd_bar));
    tree.subcommand(BuggerCommand("window")
        .help("Open or close the debug window. Same as its hotkey. Alone, it reports whether the window is open.")
        .arg(__mmapi_console_optional_arg("state", undefined).values(["on", "off"]))
        .process(__mmapi_console_cmd_window));
    // The tree's own help in place of the layout a mod command gets.
    tree[$ "display_help_message"] = __mmapi_console_print_mmapi_help;
    var list = __mmapi_console_command_list();
    for (var i = 0; i < array_length(list); i++) {
        var sub = tree.subcommands.get(list[i].name);
        sub[$ "__mmapi_usage"] = list[i].usage;
        sub[$ "display_help_message"] = __mmapi_console_print_mmapi_sub_help;
    }
    return tree;
}

// -- Mod-registered commands -------------------------------------------

// Publish a function as a console command and as an entry in the agent's
// function catalog from one descriptor. The name follows the catalog
// convention, "<mod>.<command>", which the console exposes as top-level
// `<mod>` with `<command>` as its subcommand. A name without a dot becomes a
// top-level command of its own.
// opts is optional: { mod_name, description, args }, where args is an array of
// { name, type, default, values, help } descriptors. `default` is a reserved
// word, so a descriptor sets it through the string accessor. An argument with
// a default, or with optional true, is optional on the console. A later
// registration under the same name replaces the function. One that also
// changes what the description or the arguments show is built again on the
// next sync by a console that carries the command, which runs it as it was
// built until then.
// A name the game's own console owns is refused with a warning, never
// replaced. Registration works while the agent is disabled, and the command
// reaches a console only once the agent is enabled.
function mmapi_console_register(name, fn, opts) {
    var state = __mmapi_console_state();
    var caller = mmapi_current_mod();
    if (is_string(name) == false || name == "") {
        mmapi_log_warn(caller, "mmapi_console_register: the name must be a non-empty string");
        return false;
    }
    if (typeof(fn) != "method") {
        mmapi_log_warn(caller, "mmapi_console_register(" + name + "): fn is not a function");
        return false;
    }
    var mod_name = caller;
    var description = "";
    var args = [];
    if (opts != undefined) {
        if (opts[$ "mod_name"] != undefined) { mod_name = opts.mod_name; }
        if (opts[$ "description"] != undefined) { description = string(opts.description); }
        if (is_array(opts[$ "args"])) { args = opts.args; }
    }
    var head = name;
    var sub = undefined;
    var dot = string_pos(".", name);
    if (dot > 1 && dot < string_length(name)) {
        head = string_copy(name, 1, dot - 1);
        sub = string_copy(name, dot + 1, string_length(name) - dot);
    }
    var sign = __mmapi_debug_fn_sign(mod_name, description, args);
    var existing = state.registry[$ name];
    if (existing == undefined) {
        state.registry[$ name] = { name: name, fn: fn, mod_name: mod_name, description: description, args: args, head: head, sub: sub, rev: 1, sign: sign };
        array_push(state.order, name);
    } else if (existing.sign == sign) {
        // A mod that registers again with nothing new for a console to show,
        // as one with no latch does on every frame, keeps its record. The
        // function is replaced in place, so a console that already bound the
        // record runs the new one at once. So are the arguments, which show
        // the same and may hold a function that is another one now.
        existing.fn = fn;
        existing.args = args;
    } else {
        // A registration that shows something else is a record of its own. A
        // command built from the one before runs as it was built, that
        // function with those arguments, until the next sync builds it again
        // with the new help and the new arguments.
        state.registry[$ name] = { name: name, fn: fn, mod_name: mod_name, description: description, args: args, head: head, sub: sub,
            rev: existing.rev + 1, sign: sign };
    }
    state.generation += 1;
    mmapi_debug_register_fn(name, fn, { mod_name: mod_name, description: description, args: args });
    return true;
}

// Whether a console is present, built by the engine or hosted here.
function mmapi_console_available() {
    return __mmapi_console_bugger() != undefined;
}

// A line on the console when one exists, else an Info line in the caller's log.
function mmapi_console_echo(text) {
    var bugger = __mmapi_console_bugger();
    if (bugger == undefined) {
        mmapi_log_info(__mmapi_caller_mod(), string(text));
        return false;
    }
    __mmapi_console_say(text);
    return true;
}

// Run one console line through the console's own parser. The console catches
// and echoes its own errors. Returns false when no console exists.
function mmapi_console_execute(line) {
    var bugger = __mmapi_console_bugger();
    if (bugger == undefined) { return false; }
    try {
        bugger.execute_command(string(line));
    } catch (err) {
        mmapi_log_warn(__mmapi_caller_mod(), "mmapi_console_execute failed: " + string(err));
        return false;
    }
    return true;
}

// The process body every mod-registered command runs. The console calls it as
// a method on the command struct, so `self` is that struct and carries the
// registration record. Arguments arrive by name and leave by position, in the
// descriptor's order, coerced by its type.
function __mmapi_console_dispatch_registered(args) {
    var record = self[$ "__mmapi_record"];
    if (record == undefined) {
        __mmapi_console_say("Cannot run: this command lost its registration");
        return;
    }
    var call_args = [];
    for (var i = 0; i < array_length(record.args); i++) {
        var d = record.args[i];
        var raw = undefined;
        if (is_struct(args) && is_struct(d)) { raw = args[$ string(d[$ "name"])]; }
        // A value that is a function was not typed. It is the default this
        // command was built with, and the record holds the one to pass now.
        if (typeof(raw) == "method" && is_struct(d)) { raw = d[$ "default"]; }
        var kind = undefined;
        if (is_struct(d)) { kind = d[$ "type"]; }
        array_push(call_args, __mmapi_console_coerce(raw, kind));
    }
    var result = undefined;
    var threw = false;
    try {
        result = method_call(record.fn, call_args);
    } catch (err) {
        threw = true;
        __mmapi_console_say("Call error: " + record.name + ": " + __mmapi_debug_error_message(err));
        __mmapi_failure("command", "console:" + record.name, record.mod_name,
            "console command " + record.name + " failed: " + string(err));
        __mmapi_debug_error_hit("command", record.mod_name, undefined, err);
    }
    if (threw) { return; }
    __mmapi_console_say("Called: " + record.name + " -> " + __mmapi_console_show(result));
}

// The process body of a mod's top-level head, listing its subcommands.
function __mmapi_console_cmd_head_usage(args) {
    var head = self[$ "__mmapi_head"];
    if (head == undefined) { head = "?"; }
    var names = [];
    try {
        names = self.subcommands.keys();
    } catch (err) {
        names = [];
    }
    var line = "";
    for (var i = 0; i < array_length(names); i++) {
        if (i > 0) { line += ", "; }
        line += string(names[i]);
    }
    __mmapi_console_say("Commands: " + line + ". `" + string(head) + " help` describes each.");
}

// A list with each entry as text. The console's own code completes a value
// by working on it as text, and it does so inside the game's frame with no
// guard, so a number a mod listed is handed over as its text.
function __mmapi_console_texts(list) {
    var texts = [];
    for (var i = 0; i < array_length(list); i++) { array_push(texts, string(list[i])); }
    return texts;
}

// A console command built from one registration record.
function __mmapi_console_make_command(token, record) {
    var description = record.description;
    if (description == "") { description = "Registered by " + string(record.mod_name) + "."; }
    var cmd = BuggerCommand(token).help(description).author(record.mod_name);
    for (var i = 0; i < array_length(record.args); i++) {
        var d = record.args[i];
        if (is_struct(d) == false || d[$ "name"] == undefined) { continue; }
        var arg = BuggerArgument(string(d.name));
        if (d[$ "help"] != undefined) {
            arg.help(string(d.help));
        } else if (d[$ "type"] != undefined) {
            arg.help(string(d.type));
        }
        if (d[$ "default"] != undefined || d[$ "optional"] == true) {
            arg.optional(d[$ "default"]);
            arg[$ "__mmapi_optional"] = true;
        }
        if (is_array(d[$ "values"])) { arg.values(__mmapi_console_texts(d.values)); }
        cmd.arg(arg);
    }
    cmd[$ "__mmapi_record"] = record;
    cmd.process(__mmapi_console_dispatch_registered);
    return __mmapi_console_adopt_help(cmd);
}

// Whether a top-level name belongs to the game's console rather than to this
// bridge. The game's commands are never replaced.
function __mmapi_console_game_owns(bugger, name, heads) {
    if (heads[$ name] != undefined) { return false; }
    var existing = undefined;
    try {
        existing = bugger.commands.get(name);
    } catch (err) {
        existing = undefined;
    }
    return existing != undefined;
}

function __mmapi_console_refuse(state, record, why) {
    if (state.refused[$ record.name] != undefined) { return; }
    state.refused[$ record.name] = true;
    mmapi_log_warn(record.mod_name, "console command " + record.name + " not installed: " + why);
}

// Install one record into one console instance. Returns true when installed.
function __mmapi_console_install_record(bugger, record, state) {
    var heads = bugger[$ "__mmapi_console_heads"];
    if (record.sub == undefined) {
        if (record.name == MMAPI_CONSOLE_MOD) {
            __mmapi_console_refuse(state, record, "the mmapi command belongs to the framework");
            return false;
        }
        if (__mmapi_console_game_owns(bugger, record.name, heads)) {
            __mmapi_console_refuse(state, record, "the game's console already has a command of that name");
            return false;
        }
        var cmd = __mmapi_console_make_command(record.name, record);
        // The name may already be a command here, with other registrations as
        // its subcommands. The new command takes its place, and takes those
        // subcommands with it.
        var before = heads[$ record.name];
        if (before != undefined) {
            try {
                var kept = before.subcommands.keys();
                for (var k = 0; k < array_length(kept); k++) { cmd.subcommand(before.subcommands.get(kept[k])); }
            } catch (err) {
                // a command with no subcommands to carry
            }
        }
        bugger.add_command(cmd);
        heads[$ record.name] = cmd;
        return true;
    }
    if (record.head == MMAPI_CONSOLE_MOD && record.mod_name != MMAPI_CONSOLE_MOD) {
        __mmapi_console_refuse(state, record, "the mmapi command belongs to the framework");
        return false;
    }
    var head_cmd = heads[$ record.head];
    if (head_cmd == undefined) {
        if (__mmapi_console_game_owns(bugger, record.head, heads)) {
            __mmapi_console_refuse(state, record, "the game's console already has a command named " + record.head);
            return false;
        }
        head_cmd = BuggerCommand(record.head)
            .help("Commands registered by " + string(record.mod_name) + ". `" + record.head + " help` lists them.")
            .author(record.mod_name)
            .process(__mmapi_console_cmd_head_usage);
        head_cmd[$ "__mmapi_head"] = record.head;
        __mmapi_console_adopt_help(head_cmd);
        bugger.add_command(head_cmd);
        heads[$ record.head] = head_cmd;
    }
    head_cmd.subcommand(__mmapi_console_make_command(record.sub, record));
    return true;
}

// set_takes_input(false) on the console's input node calls the native
// stop_text_input(), which releases a text-input mode a freed console left
// behind. A fresh console's input node is not taking input, so this is
// otherwise a no-op.
function __mmapi_console_release_text_input(bugger) {
    try {
        bugger.cli.cli_input.set_takes_input(false);
    } catch (err) {
        mmapi_log_warn(MMAPI_CONSOLE_MOD, "console text input release failed: " + string(err));
    }
}

// Bridges one console instance. It installs the mmapi tree once per instance,
// and then every registry record the instance does not carry yet, or carries
// as it was before it was registered again.
function __mmapi_console_sync(bugger, state) {
    var marker = bugger[$ "__mmapi_console"];
    var fresh = (marker == undefined);
    if (fresh) {
        marker = { generation: -1, installed: {} };
        bugger[$ "__mmapi_console"] = marker;
        var heads = {};
        var tree = __mmapi_console_build_tree();
        bugger.add_command(tree);
        heads[$ MMAPI_CONSOLE_MOD] = tree;
        bugger[$ "__mmapi_console_heads"] = heads;
        __mmapi_console_release_text_input(bugger);
        __mmapi_console_wrap_output(bugger);
        state.installs += 1;
    } else if (marker.generation == state.generation) {
        return;
    }
    var added = 0;
    for (var i = 0; i < array_length(state.order); i++) {
        var name = state.order[i];
        var record = state.registry[$ name];
        if (record == undefined) { continue; }
        // A record is installed once, and a registration that shows something
        // else is a new record. A name that was refused is marked as well, so
        // its warning stays one.
        if (marker.installed[$ name] == record.rev) { continue; }
        if (__mmapi_console_install_record(bugger, record, state)) { added += 1; }
        marker.installed[$ name] = record.rev;
    }
    marker.generation = state.generation;
    if (fresh) {
        var total = -1;
        try {
            total = array_length(bugger.commands.keys());
        } catch (err) {
            total = -1;
        }
        mmapi_log_info(MMAPI_CONSOLE_MOD, "console: bridged instance " + string(state.installs)
            + " (" + string(total) + " commands, " + string(added) + " from mods)");
    }
}

// -- Host mode ---------------------------------------------------------
// With mmapi.json's console key set to "host" and the launch flag off, the
// console is built here, from the first world frame of a loaded save, and
// ticked here, which is what gives F2 and Delete their meaning. The engine's
// cleanup on a return to the title frees the console's menu and rebuilds the
// anchor without touching global.__bugger, so the anchor carries the marker
// and the next world frame builds again when it is gone.

// A world room with the player in it. Both reads are guarded because the tick
// runs on transit frames too, and off-engine neither name exists.
function __mmapi_console_world_up() {
    var up = false;
    try {
        up = instance_exists(obj_ari) && is_world_room(room());
    } catch (err) {
        up = false;
    }
    return up;
}

function __mmapi_console_anchor_marked() {
    var marked = false;
    try {
        var anchor = global[$ "__anchor"];
        marked = (anchor != undefined) && (anchor[$ "__mmapi_console_host"] == true);
    } catch (err) {
        marked = false;
    }
    return marked;
}

function __mmapi_console_mark_anchor() {
    try {
        var anchor = global[$ "__anchor"];
        if (anchor != undefined) { anchor[$ "__mmapi_console_host"] = true; }
    } catch (err) {
        mmapi_log_warn(MMAPI_CONSOLE_MOD, "console: marking the anchor failed: " + string(err));
    }
}

// The two lines Setup.gml runs under the flag, with the serialized menu-open
// counter read before and written back after, because new Bugger() spawns its
// menu through ANCHOR.spawn_menu and that counts the open. A build that throws
// turns host mode off for the session and leaves no half-built console behind
// (a menu the spawn already placed stays on the anchor, hidden and unused).
// Returns true when a console was built.
function __mmapi_console_host_build(state) {
    var stats = global[$ "__game_stats"];
    var counted = (stats != undefined && stats[$ "menu_opens"] != undefined);
    var before = undefined;
    if (counted) { before = stats.menu_opens[$ "bugger"]; }
    var failure = undefined;
    try {
        global.__bugger = new Bugger();
        bugger_initialize();
    } catch (err) {
        failure = string(err);
    }
    if (counted && is_real(before)) { stats.menu_opens[$ "bugger"] = before; }
    if (failure != undefined) {
        global.__bugger = undefined;
        state.host_failed = true;
        mmapi_log_warn(MMAPI_CONSOLE_MOD, "console: building the game's console failed, host mode is off for this session: " + failure);
        return false;
    }
    __mmapi_console_mark_anchor();
    state.hosted = true;
    state.hosts += 1;
    var total = -1;
    try {
        total = array_length(global.__bugger.commands.keys());
    } catch (err) {
        total = -1;
    }
    mmapi_log_info(MMAPI_CONSOLE_MOD, "console: DEBUG_TOOLS " + string(state.flag)
        + ", mode host, built the game's console (" + string(total) + " commands, build " + string(state.hosts) + ")");
    return true;
}

// The engine's own per-frame call, which it makes only under the flag. It
// polls F2 and Delete and shows or hides the window.
function __mmapi_console_host_tick(bugger, state) {
    try {
        bugger.update();
    } catch (err) {
        mmapi_warn_rate_limited("console:update", MMAPI_CONSOLE_MOD, "console: the hosted console's update threw: " + string(err));
    }
}

// -- The per-frame tick ------------------------------------------------
// Runs from Game begin_step via the install drain, before the agent's own
// tick. A typed line runs later in the frame, from the console's own think, so
// a pause or step it asks for is driven on the next frame.

// A console that was built here is ticked here and nowhere else. So it goes on
// being ticked while the agent is switched off, where nothing else of this
// module runs. Its keys would be dead otherwise, and a console left open would
// stay open. A session that built none has no state made for it.
function __mmapi_console_host_keep() {
    var state = global[$ "__mmapi_console"];
    if (state == undefined || state.hosted != true) { return; }
    if (__mmapi_console_anchor_marked() == false) { return; }
    var bugger = __mmapi_console_bugger();
    if (bugger == undefined) { return; }
    __mmapi_console_host_tick(bugger, state);
}

function mmapi_console_tick() {
    var debug = __mmapi_debug_state();
    if (__mmapi_debug_is_enabled(debug) == false) {
        __mmapi_console_host_keep();
        return;
    }
    var state = __mmapi_console_state();
    var mode = __mmapi_console_mode(state);
    if (mode == "off") { return; }
    if (state.flag == undefined) { state.flag = __mmapi_console_read_flag(); }

    var bugger = __mmapi_console_bugger();
    var hosting = (mode == "host" && state.flag == "off" && state.host_failed == false);
    if (hosting) {
        if (state.hosted && __mmapi_console_anchor_marked() == false) {
            // The game rebuilt its UI on the way through the title, so the
            // console's menu is gone and the struct is stale. The new one is
            // built in a world room with the player in it, and the stale one
            // is kept as hosted until then, so that frame is come back to.
            if (__mmapi_console_world_up() == false) { return; }
            state.hosted = false;
            bugger = undefined;
            mmapi_log_info(MMAPI_CONSOLE_MOD, "console: the game rebuilt its UI, building the console again");
        }
        if (bugger == undefined) {
            // The build waits for a world room with the player in it. A console
            // that is built is ticked wherever the game is.
            if (__mmapi_console_world_up() == false) { return; }
            if (__mmapi_console_host_build(state) == false) { return; }
            bugger = __mmapi_console_bugger();
        }
    }
    if (bugger == undefined) {
        if (state.announced == false) {
            state.announced = true;
            var hint = "launch with --debug-tools=true, or set console to host in mmapi.json";
            if (mode == "host") { hint = "host mode builds one only when the flag reads off"; }
            if (state.host_failed == true) { hint = "the host build failed, and the warning above says why"; }
            mmapi_log_info(MMAPI_CONSOLE_MOD, "console: DEBUG_TOOLS " + state.flag
                + ", the game built no console, nothing to bridge (" + hint + ")");
        }
        return;
    }
    if (state.announced == false) {
        state.announced = true;
        if (state.hosted == false) {
            mmapi_log_info(MMAPI_CONSOLE_MOD, "console: DEBUG_TOOLS " + state.flag + ", bridging into the game's console");
        }
    }
    __mmapi_console_sync(bugger, state);
    if (state.hosted) { __mmapi_console_host_tick(bugger, state); }
}

__mmapi_register_as(mmapi_console_tick, "mmapi");
