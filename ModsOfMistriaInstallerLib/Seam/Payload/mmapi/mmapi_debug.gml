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

// mmapi_debug.gml. The MMAPI debug agent, which runs in the game. It stages
// probes and speaks a two-file JSON protocol with a client outside the game,
// under <CONFIG_DIRECTORY>/mod_data/mmapi/.
//
//   control.json (client to agent) is polled at most every `control_every`
//   frames (default 10) while running, and every frame while paused:
//     { "watch_paths":  ["global.__my_mod.state.x", ...],
//       "breakpoints":  [{path, op, value, enabled, mode: "level"|"edge"}],
//       "hook_breakpoints": [{hook, enabled, once}],
//       "break_on_error": true,   optional, pauses on an error in a mod's code
//       "emit":         true,   optional, asks for the snapshot below
//       "rev":          <int>,
//       "commands":     [{"op": "pause"|"resume"|"step"
//                              |"set"  (path, value)
//                              |"call" (fn | path, args, bind)
//                              |"keys" (path)}, ...] }
//   Commands run once, only when rev > applied_rev, and the client bumps rev
//   per batch. watch_paths, breakpoints, hook_breakpoints, and break_on_error
//   are not rev-gated. Every poll adopts each one the file carries, and keeps
//   the agent's own for one the file leaves out. Command values arrive already
//   typed, since the client parses int/float/bool/null/string before writing
//   the JSON, and the agent writes them through as-is. A call by path runs the
//   method with the struct in the path as its self. The optional "bind": false
//   runs the function as it is.
//
//   state.json (agent to client) is the snapshot. It is written only while
//   something asks for it. That is mmapi.json's debug_emit, the console's mmapi
//   emit, or a control.json that carries "emit": true, for as long as that file
//   exists.
//   A session with none of those writes no snapshot, since nothing in the game
//   reads the file. While asked for, it is written every `emit_every` frames
//   (default 6, about 10Hz) while running. While paused it is built on every
//   frame and written when it changed, or on that same cadence otherwise:
//     { applied_rev, paused, game_frame, engine_frame, pause_status,
//       watches: {path: value}, caps: {...}, last_break, active_break,
//       last_call, last_keys, breakpoints, hook_breakpoints,
//       break_on_error, functions, step_request,
//       rev (engine-frame heartbeat) }
//   active_break is the breakpoint the agent is currently paused at, carrying
//   the same payload as last_break. It is cleared on resume or step, and null
//   for a manual pause. functions is the published catalog of
//   debugger-callable functions ({name, mod_name, description, args})
//   registered via mmapi_debug_register_fn, which is the surface a client
//   calls into. The `fn` method itself is never serialized.
//
// Pause mechanism: pausing sets the PauseStatus.WINDOW bit on PAUSE_STATUS, the
// engine's own cooperative pause flag, the one the window focus-loss handler
// uses. It satisfies both game_paused() and non_cutscene_pause(), so every
// pause-gated system freezes: player FSM, monsters, clock, and so on. The agent
// runs from the Game begin_step install drain, which the engine executes before
// the frame's pause-gated logic, so the flag set here freezes that same frame,
// giving a clean logic freeze, an exact 1-frame step, and no flicker. The flag
// is re-asserted every paused frame, so the focus handler cannot strand it.
// "step" removes it for exactly one frame; "resume" removes it outright.
//
// Three limits come with that mechanism:
//   * It is cooperative. begin_step itself still runs, which is what keeps this
//     agent, and every other mod's installer or tick, alive and able to
//     un-pause. draw events still run, audio keeps playing, and any engine
//     system that ignores PAUSE_STATUS keeps running.
//   * It shares the WINDOW bit with the focus-loss handler, so a debug pause is
//     indistinguishable from an unfocused window, and "resume" unpauses a
//     genuinely unfocused window until its next focus event re-asserts it.
//   * game_frame counts only frames whose logic actually ran, which is the step
//     proof. engine_frame ticks always.
//
// The agent is off by default. To enable it, set {"debug_enabled": true} by
// hand in the mmapi config file (<CONFIG_DIRECTORY>/mod_data/mmapi/mmapi.json).
// The flag is checked lazily on the first tick, never at top-level boot, where
// file IO throws in-engine, and the verdict is cached for the session. After
// that the console's mmapi agent command and mmapi_debug_set_enabled() switch
// the agent for the session. While disabled the per-frame cost is one struct
// lookup and a bool test, and nothing is ever read or written.
//
// Hotkeys (registered through the registry only once enabled):
//   F9 pause/resume, F10 step one frame (while paused).
//
// Two rules shape the code throughout:
//   * Every dynamic call into watch, set or call targets is wrapped in a plain
//     try/catch: the agent reads arbitrary paths and invokes arbitrary
//     callables, so a throw is routine and must never reach the game. Functions
//     suffixed _raw are the throwing halves, each wrapped by a guarded caller.
//   * Serialization is hand-rolled, so that one value never costs a whole
//     snapshot. The engine's own stringify throws at the first function or
//     pointer in the data. The encoder here writes a word in angle brackets
//     for a value it cannot encode, and goes on.
//
// One more global is worth a watch. global.__mmapi_debug_stats carries an
// mmapi_hook_stats() snapshot. A control poll republishes it when a
// registration or a handler failure has changed the statistics. Watch
// "global.__mmapi_debug_stats" (or ".hooks", ".errors", ".wiring") to observe
// hook wiring live. Hook names contain dots, so `hooks` entries cannot be
// addressed as their own path segment; the `wiring` table swaps dots for
// underscores so one hook's handler list is addressable.
// Example: ".wiring.spells_cost" -> every handler on spells.cost, in dispatch
// order, with its mod, kind and priority.

// Names the mod_data subdir for control.json and state.json, plus the agent's
// log file (logs/mmapi.log). "mmapi" co-locates them with mmapi.json under one
// root.
#macro MMAPI_DEBUG_MOD "mmapi"

// -- State -------------------------------------------------------------
// Lazy: nothing lives at file scope but the install registration.

function __mmapi_debug_state() {
    if (global[$ "__mmapi_debug"] == undefined) {
        global.__mmapi_debug = {
            enabled_checked: false,
            enabled: false,
            paused: false,
            step_request: false,
            entry_paused: false,   // pause state at the start of the pass, so a resume made in it owes the game one frame
            resume_request: false, // a resume asked for from inside the game, which the next pass makes
            frame_held: false,     // the last pass held its frame, so the game's logic is frozen in it
            engine_frame: 0,       // ticks always. drives the heartbeat and snapshot freshness
            game_frame: 0,         // ticks only when game logic ran. this is the step proof
            emit: false,           // the session's snapshot switch, which starts from mmapi.json's debug_emit and is then set by the console's mmapi emit
            client_emit: false,    // the control file asks for the snapshot, for as long as that file exists
            emit_every: 6,         // about 10Hz while running. while paused, every frame the snapshot changed
            emit_count: 0,
            force_emit: false,     // one-shot flag that flushes state.json the frame a command batch applies, so applied_rev is durable across restarts
            control_every: 10,     // poll control.json every 10th frame, every frame while paused
            control_count: 0,
            applied_rev: 0,        // highest control.json rev whose commands already ran
            watch_paths: ["global.__mmapi_debug.game_frame", "global.__mmapi_debug.paused"],
            breakpoints: [],       // adopted wholesale from control.json
            hook_breakpoints: [],  // a break on a named hook, adopted the same way
            once_spent: undefined, // the hook whose `once` entry fired and is not yet removed
            once_done: {},         // the hooks whose spent `once` entry a client's file still carries
            hooks_from_file: false, // the last poll took the hook list from a client's file
            each_seen: {},         // the mmapi_debug_break_each labels reached during this pause
            break_on_error: false, // pause when a mod's code throws inside a call the framework made
            last_break: undefined,
            active_break: undefined,   // the breakpoint currently paused at, cleared on resume or step, null for a manual pause
            last_call: undefined,
            last_keys: undefined,      // {path, keys} from the `keys` op, used for path-autocomplete introspection
            fns: {},               // the mmapi_debug_register_fn registry, which maps a name to {fn, mod_name, description, args, sign}
            fns_rev: 0,            // goes up when the listed registry changes, so a list built from it knows it is stale
            hook_counts: {},       // liveness tallies: maps hook name to dispatches made while enabled
            probed: false,
            stats_rev: undefined,  // the hook statistics' change count when they were last published
            hotkeys_installed: false,
            caps: {},
            unresolved: { __mmapi_debug_unresolved: true },  // sentinel, kept distinct from a real undefined leaf
        };
    }
    return global.__mmapi_debug;
}

// Lazy config gate on mod "mmapi", key "debug_enabled". The first call reads the
// file at gameplay time, and the verdict is cached for the session.
function __mmapi_debug_is_enabled(state) {
    if (state.enabled_checked == false) {
        state.enabled_checked = true;
        var cfg = mmapi_config_load("mmapi");
        var flag = mmapi_config_get(cfg, "debug_enabled", false);
        state.enabled = (flag == true);
    }
    return state.enabled;
}

// Runtime override, callable from mod debug tools. It bypasses the config gate.
// Switched off, the agent lets go of the game. Its pass no longer runs, so a
// pause it held would have nothing left to end it, and the game is resumed.
function mmapi_debug_set_enabled(on) {
    var state = __mmapi_debug_state();
    state.enabled_checked = true;
    state.enabled = (on == true);
    if (state.enabled == false) { __mmapi_debug_let_go(state); }
}

// Leaves the game running with nothing asked of the agent. The pass that
// writes the snapshot no longer runs, so a snapshot that said paused is
// written once more here, while something still asks for it.
function __mmapi_debug_let_go(state) {
    state.resume_request = false;
    state.step_request = false;
    state.frame_held = false;
    if (state.paused != true) { return; }
    __mmapi_debug_resume(state);
    try {
        if (__mmapi_debug_emit_on(state)) { __mmapi_debug_emit_state(state, true, false); }
    } catch (err) {
        // The file stays as it was.
    }
}

// -- Paths -------------------------------------------------------------
// Everything derives from mmapi_mod_data_dir, so the agent and its clients
// agree on one directory, <config>/mod_data/mmapi.

function __mmapi_debug_dir() {
    var dir = mmapi_mod_data_dir(MMAPI_DEBUG_MOD);
    try {
        if (directory_exists(dir) == false) { directory_create(dir); }
    } catch (err) {}
    return dir;
}

function __mmapi_debug_control_path() { return __mmapi_debug_dir() + "/control.json"; }
function __mmapi_debug_state_path() { return __mmapi_debug_dir() + "/state.json"; }

// -- JSON encoding -----------------------------------------------------
// Hand-rolled, guarding against cycles by capping the recursion depth.

function __mmapi_debug_bool_json(value) {
    if (value) { return "true"; }
    return "false";
}

function __mmapi_debug_json_quote(text) {
    text = string_replace_all(text, "\\", "\\\\");   // escape the backslash first
    text = string_replace_all(text, "\"", "\\\"");
    text = string_replace_all(text, "\n", "\\n");
    text = string_replace_all(text, "\r", "\\r");
    text = string_replace_all(text, "\t", "\\t");
    // JSON allows no other control character inside a string, and a strict
    // parser refuses the whole file for one. Each is written as its code.
    // Nearly every text has none. A short text, as a key is, is read one
    // character at a time, which is the cheapest look there. The engine walks
    // to a character from the start of its text, so that look costs more the
    // longer the text is, and a longer text is searched for each of the
    // characters instead.
    var length = string_length(text);
    if (length <= 24) {
        var at = 1;
        while (at <= length && ord(string_char_at(text, at)) >= 32) { at += 1; }
        if (at > length) { return "\"" + text + "\""; }
    }
    return "\"" + __mmapi_debug_json_controls(text) + "\"";
}

// A text with each control character written as its JSON code. The engine
// makes no character from its code, so the characters are made once, each by
// a parse of its own JSON code. The line break, the return, and the tab are
// not among them, since the quote writes those by their letters.
function __mmapi_debug_json_controls(text) {
    var table = global[$ "__mmapi_debug_json_table"];
    if (table == undefined) {
        table = [];
        var digits = "0123456789abcdef";
        for (var code = 0; code < 32; code++) {
            if (code == 9 || code == 10 || code == 13) { continue; }
            var written = "\\u00" + string_char_at(digits, floor(code / 16) + 1) + string_char_at(digits, (code % 16) + 1);
            try {
                var ch = json_parse("\"" + written + "\"");
                if (is_string(ch) && string_length(ch) == 1 && ord(ch) == code) { array_push(table, { ch: ch, written: written }); }
            } catch (err) {
                // A character the parse does not make is left as it is.
            }
        }
        global.__mmapi_debug_json_table = table;
    }
    for (var i = 0; i < array_length(table); i++) {
        if (string_pos(table[i].ch, text) > 0) { text = string_replace_all(text, table[i].ch, table[i].written); }
    }
    return text;
}

function __mmapi_debug_json_value(value, depth) {
    if (depth > 6) { return "\"<max-depth>\""; }

    if (value == undefined) { return "null"; }

    if (typeof(value) == "bool") {
        if (value) { return "true"; }
        return "false";
    }

    if (is_real(value)) {
        if (value != value) { return "\"NaN\""; }
        if (value == infinity) { return "\"Infinity\""; }
        if (value == -infinity) { return "\"-Infinity\""; }
        return string(value);
    }

    if (is_string(value)) { return __mmapi_debug_json_quote(value); }

    if (is_array(value)) {
        var length = array_length(value);
        var out = "[";
        for (var i = 0; i < length; i++) {
            if (i > 0) { out += ","; }
            out += __mmapi_debug_json_value(value[i], depth + 1);
        }
        return out + "]";
    }

    if (is_struct(value)) {
        var keys = struct_get_names(value);
        var key_count = array_length(keys);
        var out = "{";
        for (var j = 0; j < key_count; j++) {
            if (j > 0) { out += ","; }
            var key = keys[j];
            out += __mmapi_debug_json_quote(key) + ":" + __mmapi_debug_json_value(value[$ key], depth + 1);
        }
        return out + "}";
    }

    return "\"<unserializable>\"";   // a method, an instance id, a ptr, and so on
}

// The throwing half, wrapped by the guarded caller below.
function __mmapi_debug_json_raw(value) {
    return __mmapi_debug_json_value(value, 0);
}

// Guarded encode, so one bad value can never blank the whole snapshot.
function __mmapi_debug_safe_json(value) {
    try {
        return __mmapi_debug_json_raw(value);
    } catch (err) {
        return "\"<error>\"";
    }
}

// A bounded encode for a display surface. The walk is the full encoder's, but
// every piece lands in one sink and the walk stops as soon as the sink holds
// max_chars, so a value the size of the game's statistics costs the budget and
// not the value. A cut is marked with two dots. Never throws.
function __mmapi_debug_json_preview(value, max_chars) {
    var sink = { out: "", budget: max_chars, cut: false };
    try {
        __mmapi_debug_json_preview_walk(sink, value, 0);
    } catch (err) {
        return "\"<error>\"";
    }
    if (sink.cut) { return string_copy(sink.out, 1, sink.budget) + ".."; }
    return sink.out;
}

function __mmapi_debug_json_preview_put(sink, piece) {
    if (sink.cut) { return; }
    sink.out += piece;
    if (string_length(sink.out) >= sink.budget) { sink.cut = true; }
}

function __mmapi_debug_json_preview_walk(sink, value, depth) {
    if (sink.cut) { return; }
    if (is_array(value)) {
        if (depth > 6) { __mmapi_debug_json_preview_put(sink, "\"<max-depth>\""); return; }
        __mmapi_debug_json_preview_put(sink, "[");
        var length = array_length(value);
        for (var i = 0; i < length; i++) {
            if (sink.cut) { return; }
            if (i > 0) { __mmapi_debug_json_preview_put(sink, ","); }
            __mmapi_debug_json_preview_walk(sink, value[i], depth + 1);
        }
        __mmapi_debug_json_preview_put(sink, "]");
        return;
    }
    if (is_struct(value)) {
        if (depth > 6) { __mmapi_debug_json_preview_put(sink, "\"<max-depth>\""); return; }
        __mmapi_debug_json_preview_put(sink, "{");
        var keys = struct_get_names(value);
        var key_count = array_length(keys);
        for (var j = 0; j < key_count; j++) {
            if (sink.cut) { return; }
            if (j > 0) { __mmapi_debug_json_preview_put(sink, ","); }
            __mmapi_debug_json_preview_put(sink, __mmapi_debug_json_quote(keys[j]) + ":");
            __mmapi_debug_json_preview_walk(sink, value[$ keys[j]], depth + 1);
        }
        __mmapi_debug_json_preview_put(sink, "}");
        return;
    }
    __mmapi_debug_json_preview_put(sink, __mmapi_debug_json_value(value, depth));
}

// A value's encoding as a display shows it. The encoder writes what it cannot
// encode as a word in angle brackets inside a JSON string, so that the snapshot
// stays valid JSON, and it writes a number that is not finite the same way, as
// Infinity, -Infinity, or NaN. A display shows those words bare, as it shows
// <method> and <unresolved>. So quotes on a display always mean a text, and a
// text that holds one of these words keeps its quotes. A word inside a
// container's encoding stays as the encoder wrote it.
function __mmapi_debug_display_text(value, encoded) {
    if (is_string(value)) { return encoded; }
    if (encoded == "\"<unserializable>\"") { return "<unserializable>"; }
    if (encoded == "\"<error>\"") { return "<error>"; }
    if (encoded == "\"Infinity\"") { return "Infinity"; }
    if (encoded == "\"-Infinity\"") { return "-Infinity"; }
    if (encoded == "\"NaN\"") { return "NaN"; }
    return encoded;
}

// -- Dotted-path resolver ----------------------------------------------
// A path walks from global through struct fields via [$ ], with numeric
// segments indexing arrays. A path may also start at a live instance of a game
// object, which the section on live instances below describes.
// Example: "global.__my_mod.state.x"
// Returns the unresolved sentinel when any step fails, and never throws.

function mmapi_debug_is_unresolved(value) {
    if (is_struct(value) == false) { return false; }
    return struct_exists(value, "__mmapi_debug_unresolved");
}

function __mmapi_debug_is_uint(token) {
    if (token == "") { return false; }
    var i = 1;
    while (true) {
        var ch = string_char_at(token, i);
        if (ch == "") { break; }
        if (string_pos(ch, "0123456789") == 0) { return false; }
        i += 1;
    }
    return true;
}

// Reach an arbitrary top-level global by string, through the global-scope
// struct accessor. The accessor works for both read and write, which is what
// makes any mod state watchable with no registration.
function __mmapi_debug_global_root(name) {
    var value = global[$ name];
    if (value != undefined) { return value; }
    return __mmapi_debug_state().unresolved;
}

// -- Live instances ----------------------------------------------------
// A bare path head may name a game object, and the path then walks one of that
// object's live instances.
//
//   Game.last_serde_path            the one instance of an object
//   par_monster.1.hit_points        the second instance, by its position
//   par_monster#1679-5.hit_points   one instance, pinned by its id
//
// A whole number after the name picks an instance by position, counted from
// zero, and with no number the first is used. Positions shift as instances come
// and go, so a path by position can come to mean another instance. A pinned
// path names one instance for as long as it lives. Its label is the numbers in
// the engine's text for the instance's id, in order and joined by a dash, which
// are its slot and the generation of that slot. The engine hands a slot out
// again under a later generation, so the pair is not repeated. A path whose
// instance is gone resolves as unresolved, like any path that leads nowhere.
//
// A typed name finds its object through the engine's object(), which answers
// for a parent too and gives undefined for a name that is no object. A walk
// over the live instances cannot find a parent, since an instance names its own
// object and never the one above it, and the engine cannot list its objects.
// The installer reads the parents out of the archive it builds and leaves them
// in mmapi_object_parents.gml, for the listing of the objects that have a live
// instance.
//
// The engine cannot list an instance's variables either, and reads one by its
// name. The installer reads the names the game's own GML uses out of the
// archive it builds and leaves them in mmapi_instance_names.gml. Trying each of
// them on an instance finds the variables it holds. A variable whose name the
// game's GML never spells, such as one a mod alone gives an instance, is not
// found, and is still read by a path that names it.

#macro MMAPI_DEBUG_PIN_RETRY 60

// What the instance lookups keep between calls. It sits apart from the agent's
// state, so nothing that shows or encodes that state carries an engine handle.
function __mmapi_debug_instance_cache() {
    if (global[$ "__mmapi_debug_instances"] == undefined) {
        global.__mmapi_debug_instances = { pins: {}, counted: [], count: 0, names: undefined };
    }
    return global.__mmapi_debug_instances;
}

// The object a name belongs to, a parent included, or undefined for a name
// that is no object.
function __mmapi_debug_object(name) {
    try {
        return object(name);
    } catch (err) {
        return undefined;
    }
}

// The names of the objects that other objects sit under, as the installer left
// them, or none when no list is installed.
function __mmapi_debug_parent_names() {
    var names = global[$ "__mmapi_object_parents"];
    if (is_array(names)) { return names; }
    return [];
}

// The instance of an object at a position, or the unresolved sentinel.
function __mmapi_debug_instance_at(obj, position) {
    var unresolved = __mmapi_debug_state().unresolved;
    try {
        if (position >= instance_number(obj)) { return unresolved; }
        var inst = instance_find(obj, position);
        if (inst == undefined) { return unresolved; }
        return inst;
    } catch (err) {
        return unresolved;
    }
}

// The numbers in a text, in order, joined by a dash.
function __mmapi_debug_id_numbers(text) {
    var out = "";
    var run = "";
    var len = string_length(text);
    for (var i = 1; i <= len + 1; i++) {
        var ch = string_char_at(text, i);
        if (ch != "" && string_pos(ch, "0123456789") > 0) {
            run += ch;
        } else if (run != "") {
            if (out != "") { out += "-"; }
            out += run;
            run = "";
        }
    }
    return out;
}

// The throwing half, wrapped by the guarded caller below. An instance's label
// for a pinned path. An id whose text holds no number gets a count instead,
// given once and kept with the instance's handle.
function __mmapi_debug_instance_label_raw(inst) {
    var numbers = __mmapi_debug_id_numbers(string(inst.id));
    if (numbers != "") { return numbers; }
    var cache = __mmapi_debug_instance_cache();
    for (var i = 0; i < array_length(cache.counted); i++) {
        if (cache.counted[i].inst == inst) { return "p" + string(cache.counted[i].number); }
    }
    cache.count += 1;
    array_push(cache.counted, { inst: inst, number: cache.count });
    return "p" + string(cache.count);
}

function __mmapi_debug_instance_label(inst) {
    try {
        return __mmapi_debug_instance_label_raw(inst);
    } catch (err) {
        return "";
    }
}

// The throwing half, wrapped by the guarded caller below. The live instance a
// label names, or undefined.
function __mmapi_debug_find_labelled_raw(label) {
    var cache = __mmapi_debug_instance_cache();
    for (var c = 0; c < array_length(cache.counted); c++) {
        if ("p" + string(cache.counted[c].number) == label) { return cache.counted[c].inst; }
    }
    var every = instance_get_all();
    for (var i = 0; i < array_length(every); i++) {
        if (__mmapi_debug_id_numbers(string(every[i].id)) == label) { return every[i]; }
    }
    return undefined;
}

// The throwing half, wrapped by the guarded caller below. Resolves a pinned
// head, which is an object's name, a hash, and a label. The name is for the
// reader, and the label alone finds the instance. The handle is kept once
// found. A handle that has died is never looked for again, since its slot and
// generation do not come back. A label not yet seen alive is looked for again
// only after a wait, so a stale path does not walk the instances on every read.
function __mmapi_debug_pinned_raw(head) {
    var state = __mmapi_debug_state();
    var label = string_copy(head, string_pos("#", head) + 1, string_length(head));
    if (label == "") { return state.unresolved; }
    var cache = __mmapi_debug_instance_cache();
    var pin = cache.pins[$ label];
    if (pin == undefined) {
        pin = { inst: undefined, gone: false, looked: -MMAPI_DEBUG_PIN_RETRY };
        cache.pins[$ label] = pin;
    }
    if (pin.inst != undefined) {
        if (instance_is_alive(pin.inst)) { return pin.inst; }
        pin.inst = undefined;
        pin.gone = true;
    }
    if (pin.gone) { return state.unresolved; }
    if (state.engine_frame - pin.looked < MMAPI_DEBUG_PIN_RETRY) { return state.unresolved; }
    pin.looked = state.engine_frame;
    var found = __mmapi_debug_find_labelled_raw(label);
    if (found == undefined || instance_is_alive(found) == false) { return state.unresolved; }
    pin.inst = found;
    return found;
}

function __mmapi_debug_pinned(head) {
    try {
        return __mmapi_debug_pinned_raw(head);
    } catch (err) {
        return __mmapi_debug_state().unresolved;
    }
}

// The objects that have a live instance, as { name, obj, count } in name
// order, with each parent that has one through the objects under it. The
// window's Browse tab lists these.
function __mmapi_debug_live_objects() {
    var out = [];
    try {
        var counts = {};
        var objects = {};
        var every = instance_get_all();
        for (var i = 0; i < array_length(every); i++) {
            var obj = every[i].object_index;
            var name = string(object_get_name(obj));
            if (counts[$ name] == undefined) {
                counts[$ name] = 0;
                objects[$ name] = obj;
            }
            counts[$ name] += 1;
        }
        var parents = __mmapi_debug_parent_names();
        for (var p = 0; p < array_length(parents); p++) {
            var parent = __mmapi_debug_object(parents[p]);
            if (parent == undefined) { continue; }
            var living = instance_number(parent);
            if (living > 0) {
                counts[$ parents[p]] = living;
                objects[$ parents[p]] = parent;
            }
        }
        var names = struct_get_names(counts);
        array_sort(names, true);
        for (var k = 0; k < array_length(names); k++) {
            array_push(out, { name: names[k], obj: objects[$ names[k]], count: counts[$ names[k]] });
        }
    } catch (err) {
        out = [];
    }
    return out;
}

// The live instances of an object, in the order positions count them.
function __mmapi_debug_instances_of(obj) {
    var out = [];
    try {
        var living = instance_number(obj);
        for (var i = 0; i < living; i++) {
            var inst = instance_find(obj, i);
            if (inst != undefined) { array_push(out, inst); }
        }
    } catch (err) {
        out = [];
    }
    return out;
}

// The names an instance variable could have. The installer leaves them in a
// global as a few comma-joined strings, and they are split once, the first time
// they are wanted. With no list installed the result is empty, and an instance
// then lists no variables.
function __mmapi_debug_instance_names() {
    var cache = __mmapi_debug_instance_cache();
    if (cache.names != undefined) { return cache.names; }
    var names = [];
    try {
        var parts = global[$ "__mmapi_instance_names"];
        if (is_array(parts)) {
            for (var p = 0; p < array_length(parts); p++) {
                var listed = string_split(parts[p], ",");
                for (var n = 0; n < array_length(listed); n++) {
                    if (listed[n] != "") { array_push(names, listed[n]); }
                }
            }
        }
    } catch (err) {
        names = [];
    }
    cache.names = names;
    return names;
}

// Whether a value is a live instance. An instance is an engine handle, and its
// id is that same handle.
function __mmapi_debug_is_instance(value) {
    try {
        if (typeof(value) != "ptr") { return false; }
        return instance_is_alive(value) == true && value.id == value;
    } catch (err) {
        return false;
    }
}

// Tries names on an instance from a position on, and sorts the ones that hold
// a value into variables and methods. It stops at the first read that throws
// and gives that position, so the caller can go on past it.
function __mmapi_debug_instance_scan(inst, names, from, variables, methods) {
    var i = from;
    try {
        var count = array_length(names);
        while (i < count) {
            var value = inst[$ names[i]];
            if (value != undefined) {
                if (typeof(value) == "method") { array_push(methods, names[i]); } else { array_push(variables, names[i]); }
            }
            i += 1;
        }
        return -1;
    } catch (err) {
        return i;
    }
}

// The names of an instance's variables, found by trying each known name on it.
// The variables come first and the methods after them, each in name order. An
// instance that is gone has none.
function __mmapi_debug_instance_keys(inst) {
    var variables = [];
    if (__mmapi_debug_instance_alive(inst) == false) { return variables; }
    var names = __mmapi_debug_instance_names();
    var methods = [];
    var count = array_length(names);
    var at = 0;
    while (at >= 0 && at < count) {
        at = __mmapi_debug_instance_scan(inst, names, at, variables, methods);
        if (at >= 0) { at += 1; }
    }
    for (var m = 0; m < array_length(methods); m++) { array_push(variables, methods[m]); }
    return variables;
}

// How many instances are live in all, how many an object has, whether an
// instance is still alive, and the name of its object. Each is guarded, for the
// window to call.
function __mmapi_debug_live_count() {
    try {
        return array_length(instance_get_all());
    } catch (err) {
        return 0;
    }
}

function __mmapi_debug_instance_count(obj) {
    try {
        return instance_number(obj);
    } catch (err) {
        return 0;
    }
}

function __mmapi_debug_instance_alive(inst) {
    try {
        return instance_is_alive(inst) == true;
    } catch (err) {
        return false;
    }
}

function __mmapi_debug_instance_name(inst) {
    try {
        return string(object_get_name(inst.object_index));
    } catch (err) {
        return "";
    }
}

// Whether the head of a bare path is read as an object's name, which it is
// when it is no pinned instance and no global has the name.
function __mmapi_debug_names_object(head) {
    if (head == "global" || string_pos("#", head) > 0) { return false; }
    if (global[$ head] != undefined) { return false; }
    return __mmapi_debug_object(head) != undefined;
}

// Resolves the head of a bare path, and says how many leading parts it took.
// A pinned instance comes first, then a top-level global of that name, so
// "__my_mod.x" works without the "global." prefix, and last the object of that
// name.
function __mmapi_debug_head(parts, part_count) {
    var state = __mmapi_debug_state();
    var head = parts[0];
    if (string_pos("#", head) > 0) { return { value: __mmapi_debug_pinned(head), next: 1 }; }
    var value = global[$ head];
    if (value != undefined) { return { value: value, next: 1 }; }
    var obj = __mmapi_debug_object(head);
    if (obj == undefined) { return { value: state.unresolved, next: 1 }; }
    var position = 0;
    var next = 1;
    if (part_count > 1 && __mmapi_debug_is_uint(parts[1])) {
        position = real(parts[1]);
        next = 2;
    }
    return { value: __mmapi_debug_instance_at(obj, position), next: next };
}

// The throwing half, wrapped by the guarded caller below. Resolves one
// dotted-path step: arrays index by numeric segment, structs require the field
// to exist, and anything else gets the raw [$ ] accessor, which handles
// instances in-engine. A primitive receiver throws, and the guarded caller
// reports it.
function __mmapi_debug_member_raw(container, key) {
    if (is_array(container)) {
        if (__mmapi_debug_is_uint(key) == false) { return __mmapi_debug_state().unresolved; }
        var index = real(key);
        if (index < 0 || index >= array_length(container)) { return __mmapi_debug_state().unresolved; }
        return container[index];
    }
    if (is_struct(container)) {
        if (struct_exists(container, key)) { return container[$ key]; }
        return __mmapi_debug_state().unresolved;
    }
    return container[$ key];
}

function __mmapi_debug_member(container, key) {
    try {
        return __mmapi_debug_member_raw(container, key);
    } catch (err) {
        return __mmapi_debug_state().unresolved;
    }
}

function mmapi_debug_resolve(path) {
    var state = __mmapi_debug_state();
    if (is_string(path) == false || path == "") { return state.unresolved; }

    var parts = string_split(path, ".");
    var part_count = array_length(parts);
    for (var i = 0; i < part_count; i++) {
        if (parts[i] == "") { return state.unresolved; }
    }

    var current;
    var start_index;
    var head = parts[0];
    if (head == "global") {
        if (part_count < 2) { return state.unresolved; }
        current = __mmapi_debug_global_root(parts[1]);
        start_index = 2;
    } else {
        var root = __mmapi_debug_head(parts, part_count);
        current = root.value;
        start_index = root.next;
    }
    if (mmapi_debug_is_unresolved(current)) { return state.unresolved; }

    for (var i = start_index; i < part_count; i++) {
        current = __mmapi_debug_member(current, parts[i]);
        if (mmapi_debug_is_unresolved(current)) { return state.unresolved; }
    }
    return current;
}

// -- set ---------------------------------------------------------------
// Write a client-typed value into the location named by a dotted path: resolve
// the parent container, then write the last token through the guarded caller. A
// struct or instance is written via [$ ], an array by index.
//
// A set answers with { wrote, why, detail }. `why` is "" when the value was
// written. Otherwise it is "path" for no path at all, "parent" for a path of
// one part, which names no container to write in, "key" for a path that ends
// in a dot, "unresolved" for a parent that is not found, "index" for an array
// index that is not there, "instance" for an object's name and a position,
// which name an instance and no variable, and "threw" for a write that raised
// an error.
// `detail` is the parent's path for "unresolved" and the error's message for
// "threw". Each refusal is logged as a warning too, which is where a client of
// the file protocol finds it.

function __mmapi_debug_set_result(why, detail) {
    return { wrote: why == "", why: why, detail: detail };
}

// The throwing half, wrapped by the guarded caller below.
// request = {container, key, value}
function __mmapi_debug_write_raw(request) {
    var container = request.container;
    var key = request.key;
    if (is_array(container)) {
        if (__mmapi_debug_is_uint(key) == false) { return false; }
        var index = real(key);
        if (index < 0 || index >= array_length(container)) { return false; }
        container[index] = request.value;
        return true;
    }
    container[$ key] = request.value;
    return true;
}

function __mmapi_debug_apply_set(path, value) {
    if (is_string(path) == false || path == "") {
        mmapi_log_warn(MMAPI_DEBUG_MOD, "[set] bad path");
        return __mmapi_debug_set_result("path", "");
    }
    var parts = string_split(path, ".");
    var part_count = array_length(parts);
    if (part_count < 2) {
        mmapi_log_warn(MMAPI_DEBUG_MOD, "[set] need parent.key form: " + path);
        return __mmapi_debug_set_result("parent", "");
    }
    var last_key = parts[part_count - 1];
    if (last_key == "") {
        mmapi_log_warn(MMAPI_DEBUG_MOD, "[set] empty key: " + path);
        return __mmapi_debug_set_result("key", "");
    }

    // An object's name and a position name an instance, as `par_monster.1`
    // does. It is refused here, ahead of the parent and key reading below.
    if (part_count == 2 && __mmapi_debug_is_uint(last_key) && __mmapi_debug_names_object(parts[0])) {
        mmapi_log_warn(MMAPI_DEBUG_MOD, "[set] the path names an instance: " + path);
        return __mmapi_debug_set_result("instance", "");
    }

    // "global.foo" -> the parent is the global scope, written via the accessor.
    if (part_count == 2 && parts[0] == "global") {
        global[$ last_key] = value;
        mmapi_log_info(MMAPI_DEBUG_MOD, "[set] " + path + " = " + __mmapi_debug_safe_json(value));
        return __mmapi_debug_set_result("", "");
    }

    var parent_path = parts[0];
    for (var i = 1; i < part_count - 1; i++) { parent_path += "." + parts[i]; }
    var parent = mmapi_debug_resolve(parent_path);
    if (mmapi_debug_is_unresolved(parent)) {
        mmapi_log_warn(MMAPI_DEBUG_MOD, "[set] parent unresolved: " + parent_path);
        return __mmapi_debug_set_result("unresolved", parent_path);
    }

    var wrote = undefined;
    var threw = false;
    var message = "";
    try {
        wrote = __mmapi_debug_write_raw({ container: parent, key: last_key, value: value });
    } catch (err) {
        mmapi_log_warn(MMAPI_DEBUG_MOD, "[set] write threw: " + path + ": " + string(err));
        threw = true;
        message = __mmapi_debug_error_message(err);
    }
    if (threw) { return __mmapi_debug_set_result("threw", message); }
    if (wrote == false) {
        mmapi_log_warn(MMAPI_DEBUG_MOD, "[set] bad array index: " + path);
        return __mmapi_debug_set_result("index", "");
    }
    mmapi_log_info(MMAPI_DEBUG_MOD, "[set] " + path + " = " + __mmapi_debug_safe_json(value));
    return __mmapi_debug_set_result("", "");
}

// -- call --------------------------------------------------------------
// Invoke a registered function ({"fn": name}) or a method on a resolvable
// receiver ({"path": "recv.method"}). The result is echoed in
// state.json.last_call as {target, args, result | error, game_frame, rev}.
// `rev` is the revision of the control file batch that made the call, so a
// client can tell its own answer from an earlier one left standing. A call
// made in the game has no batch, and its `rev` is undefined. A command that
// reaches no function is recorded with an `error` as well, so every call
// command gets an answer.

// A mod registers a standalone global function so the debugger can call it by
// name. Standalone functions are not reachable via global[$ ], so this is how
// they become callable.
// Example: mmapi_debug_register_fn("warp_to_room", my_mod_debug_warp_to_room);
//
// opts is optional:
//   { mod_name }    attribution, defaulting to the current mod.
//   { description } one-line summary surfaced in the published catalog.
//   { args }        array of { name, type, default, optional } arg
//                   descriptors, so the client can render a typed argument
//                   form. `default` is a reserved word in the parser, so a mod
//                   sets it through _arg[$ "default"] rather than as a bare
//                   struct key.
// description and args are published in state.json.functions, the catalog. The
// `fn` method itself is never serialized.
function mmapi_debug_register_fn(name, fn, opts) {
    var state = __mmapi_debug_state();
    var mod_name = mmapi_current_mod();
    var description = "";
    var args = [];
    if (opts != undefined) {
        if (opts[$ "mod_name"] != undefined) { mod_name = opts.mod_name; }
        if (opts[$ "description"] != undefined) { description = opts.description; }
        if (is_array(opts[$ "args"])) { args = opts.args; }
    }
    // One name is one function, so a registration takes the name from whichever
    // registry held it before.
    var hidden = __mmapi_debug_hidden();
    var registry = state.fns;
    var other_registry = hidden.fns;
    var listed = true;
    if (__mmapi_debug_mod_excluded(mod_name)) {
        registry = hidden.fns;
        other_registry = state.fns;
        listed = false;
    }
    // A registration made again with nothing new to show, as a mod with no
    // latch makes on every frame, keeps its record and takes the new function.
    // It takes the new arguments too, which show the same and may hold a
    // function of their own that is another one now. Nothing that lists the
    // functions has anything to build again.
    var sign = __mmapi_debug_fn_sign(mod_name, description, args);
    var before = registry[$ name];
    if (is_struct(before) && before[$ "sign"] == sign) {
        before.fn = fn;
        before.args = args;
        return;
    }
    // The count is the listed registry's. A function of an excluded mod moves
    // it only when it takes its name out of that registry.
    if (struct_exists(other_registry, name)) {
        struct_remove(other_registry, name);
        listed = true;
    }
    registry[$ name] = { fn: fn, mod_name: mod_name, description: description, args: args, sign: sign };
    if (listed) { state.fns_rev += 1; }
    __mmapi_debug_emit_cache().catalog_dirty = true;
}

// What a registration shows, as one text, which is who registered it, its
// description, and what each argument declares. Every key a descriptor holds
// goes in, in name order, since the catalog publishes a descriptor whole. Each
// part goes in with its type and its length, so no text inside one part can
// pass for another, and a number is not the text of that number.
function __mmapi_debug_fn_sign(mod_name, description, args) {
    var text = __mmapi_debug_sign_part(mod_name) + __mmapi_debug_sign_part(description);
    if (is_array(args) == false) { return text; }
    text += string(array_length(args)) + "[";
    for (var i = 0; i < array_length(args); i++) {
        var d = args[i];
        if (is_struct(d) == false) {
            text += "?" + __mmapi_debug_sign_part(d);
            continue;
        }
        var keys = struct_get_names(d);
        array_sort(keys, true);
        text += string(array_length(keys)) + "{";
        for (var k = 0; k < array_length(keys); k++) {
            text += __mmapi_debug_sign_part(keys[k]) + __mmapi_debug_sign_part(d[$ keys[k]]);
        }
    }
    return text;
}

// One part of a sign. A function goes in as its kind alone, since its text
// is an address that is new each time a function is made.
function __mmapi_debug_sign_part(value) {
    if (typeof(value) == "method") { return "method"; }
    var shown = string(value);
    return typeof(value) + string(string_length(shown)) + ":" + shown;
}

// -- Excluding A Mod ---------------------------------------------------
// A mod may keep itself out of the debugger's in-game listings. Its registered
// functions then live in a registry of their own, apart from the agent's state,
// so nothing that lists or shows that state can show them. That covers the
// window's Call and Browse tabs. No surface in the game calls a registered
// function by a typed name, so the one way left to an excluded mod's function
// there is a console command the mod published for it. The file protocol
// publishes them and calls them by name like any other function, since a
// client outside the game is a developer's tool. The names of the excluded
// mods sit in the same place, out of the window's reach. The window lists the
// global scope by name, and it leaves out that registry and every global whose
// name carries an excluded mod's name.
//
// A path typed in the window is held to the same rule. It reads as a path that
// is not found when it starts at an excluded mod's global, or at one of the
// framework's own globals other than the three a path may read. The rest hold
// what every mod registered and logged, an excluded mod's among them. The
// agent's own reads are not held to that rule, so the file protocol reads,
// writes, and lists every path.
//
// The agent keeps its answers to a client in its state, which the window may
// browse. An answer that carries what the window does not read is kept in the
// registry instead. That is the value a breakpoint read at such a path, a list
// of the keys there, and the record of a call to an excluded mod's function,
// to such a path, or with an argument read from one. Whether each
// breakpoint's condition held on the last frame is kept there for every
// breakpoint, and so is whether each break made from mod code last held, since
// nothing in the game reads either. The snapshot is written from both places,
// so the file protocol publishes every answer in full.

function __mmapi_debug_hidden() {
    if (global[$ "__mmapi_debug_hidden"] == undefined) {
        global.__mmapi_debug_hidden = {
            mods: {}, fns: {}, folders: {}, stack_off: false,
            // bp_state maps a breakpoint's signature to {was}, and label_state
            // maps a mmapi_debug_break label to whether its condition last held,
            // each for an edge. The rest is an answer about what the window
            // does not read, kept from the state.
            answers: { bp_state: {}, label_state: {}, got: undefined, got_of: undefined, last_keys: undefined, last_call: undefined },
        };
    }
    return global.__mmapi_debug_hidden;
}

function __mmapi_debug_answers() {
    return __mmapi_debug_hidden().answers;
}

// The last call and the last list of keys, wherever each is kept. The snapshot
// is written from these.
function __mmapi_debug_last_call(state) {
    var kept = __mmapi_debug_answers().last_call;
    if (kept != undefined) { return kept; }
    return state.last_call;
}

function __mmapi_debug_last_keys(state) {
    var kept = __mmapi_debug_answers().last_keys;
    if (kept != undefined) { return kept; }
    return state.last_keys;
}

// Keeps the record of a call. The newest record is the only one, so the other
// place is emptied.
function __mmapi_debug_keep_call(state, record, sealed) {
    var answers = __mmapi_debug_answers();
    if (sealed) {
        answers.last_call = record;
        state.last_call = undefined;
    } else {
        state.last_call = record;
        answers.last_call = undefined;
    }
}

// A break record as the snapshot writes it. The value a breakpoint read from an
// excluded mod's global is kept apart from the record, and goes back into its
// place here, so the record is written as any other condition's is.
function __mmapi_debug_break_json(record) {
    var answers = __mmapi_debug_answers();
    if (is_struct(record) && answers.got_of == record) {
        record = {
            kind: record[$ "kind"],
            path: record[$ "path"], op: record[$ "op"], value: record[$ "value"],
            got: answers.got,
            game_frame: record[$ "game_frame"],
        };
    }
    return __mmapi_debug_record_json(record, ["got"]);
}

function __mmapi_debug_mod_excluded(mod_name) {
    var hidden = global[$ "__mmapi_debug_hidden"];
    if (hidden == undefined) { return false; }
    return hidden.mods[$ string(mod_name)] == true;
}

// Whether a name on the global scope belongs to an excluded mod. An excluded
// mod's globals are the names that carry the mod's name as whole words between
// underscores. That covers `__<mod>`, `__<mod>_<more>`, and a name where a
// build step put words before or after the mod's name. A name where the mod's
// name runs on into more letters does not match. An excluded mod always keeps
// a name it matches, so a second mod with a longer name cannot bring that name
// back.
function __mmapi_debug_global_excluded(name) {
    var hidden = global[$ "__mmapi_debug_hidden"];
    if (hidden == undefined) { return false; }
    var words = "_" + string(name) + "_";
    var mods = struct_get_names(hidden.mods);
    for (var i = 0; i < array_length(mods); i++) {
        var mod_name = string(mods[i]);
        if (mod_name == "") { continue; }
        if (string_pos("_" + mod_name + "_", words) > 0) { return true; }
    }
    return false;
}

// Whether a name on the global scope is kept out of the in-game listings. The
// agent's state is the one MMAPI global a listing shows. The rest of MMAPI's
// globals are its bookkeeping, which holds what the excluded mods registered.
// An excluded mod's globals are left out with them.
function __mmapi_debug_global_hidden(name) {
    name = string(name);
    if (name == "__mmapi_debug") { return false; }
    if (__mmapi_debug_global_own(name)) { return true; }
    return __mmapi_debug_global_excluded(name);
}

// Whether a name on the global scope is one of MMAPI's own.
function __mmapi_debug_global_own(name) {
    name = string(name);
    return name == "__mmapi" || string_copy(name, 1, 8) == "__mmapi_";
}

// The name of the global a path starts at, or undefined for a path that starts
// elsewhere. A path names its global after the word global, or as a bare head,
// which is a global when one of that name exists and an object otherwise.
function __mmapi_debug_path_global(path) {
    if (is_string(path) == false || path == "") { return undefined; }
    var parts = string_split(path, ".");
    var name = parts[0];
    if (name == "global") {
        if (array_length(parts) < 2) { return undefined; }
        return parts[1];
    }
    if (string_pos("#", name) > 0 || global[$ name] == undefined) { return undefined; }
    return name;
}

// Whether a typed path starts at a global the game's own surfaces do not read.
// That is every global a listing leaves out, except the error counts and the
// hook statistics, which are watched by path. So a path reads three of MMAPI's
// globals, with the agent's state as the third. The rest hold what every mod
// registered and logged, an excluded mod's among them.
function __mmapi_debug_path_hidden(path) {
    var name = __mmapi_debug_path_global(path);
    if (name == undefined) { return false; }
    if (name == "__mmapi_errors" || name == "__mmapi_debug_stats") { return false; }
    return __mmapi_debug_global_hidden(name);
}

// Whether a registered name belongs to an excluded mod.
function __mmapi_debug_fn_hidden(name) {
    if (__mmapi_debug_state().fns[$ name] != undefined) { return false; }
    var hidden = global[$ "__mmapi_debug_hidden"];
    if (hidden == undefined) { return false; }
    return hidden.fns[$ name] != undefined;
}

// Whether an argument of a call is a live reference into what the game's own
// surfaces do not read.
function __mmapi_debug_refs_hidden(raw_args) {
    if (is_array(raw_args) == false) { return false; }
    for (var i = 0; i < array_length(raw_args); i++) {
        var value = raw_args[i];
        if (is_struct(value) && struct_exists(value, "$ref") && __mmapi_debug_path_hidden(value[$ "$ref"])) { return true; }
    }
    return false;
}

// A registered function's record by name, listed or not.
function __mmapi_debug_fn_record(name) {
    var record = __mmapi_debug_state().fns[$ name];
    if (record != undefined) { return record; }
    var hidden = global[$ "__mmapi_debug_hidden"];
    if (hidden == undefined) { return undefined; }
    return hidden.fns[$ name];
}

// Exclude the calling mod from the debugger's in-game listings. A mod calls it
// for itself, at top level on the line after mmapi_mod_declare. The mod it
// applies to is the one that declared last, which is the caller only there.
// The call is accepted until the first drain runs, which is with the first
// loaded save, and refused with a warning from then on, since no listing
// exists before that and none then holds a row that should have been left
// out. A call made from a hook on the title screen falls before the first
// drain as well and would apply to whichever mod declared last, so the call
// belongs at top level. Calling it again changes nothing. Returns whether the
// mod is excluded.
function mmapi_debug_exclude() {
    if (mmapi_io_is_ready() || mmapi_current_mod() == "unknown") {
        mmapi_warn_rate_limited("debug:exclude", MMAPI_DEBUG_MOD,
            "mmapi_debug_exclude: call it at top level, on the line after mmapi_mod_declare. Nothing was excluded.");
        return false;
    }
    var mod_name = mmapi_current_mod();
    var hidden = __mmapi_debug_hidden();
    hidden.mods[$ mod_name] = true;
    // The folder the mod's code sits in, so that its frames are blanked in a
    // captured call stack. With no folder to go by, its frames could not be
    // told from the rest, so no stack is captured this session.
    var folder = __mmapi_caller_folder();
    if (folder != undefined) {
        hidden.folders[$ folder] = true;
    } else if (hidden.stack_off != true) {
        hidden.stack_off = true;
        mmapi_log_warn(MMAPI_DEBUG_MOD,
            "mmapi_debug_exclude: the calling script's folder could not be read, so no call stack is captured this session.");
    }
    // The functions the mod registered before this call move over with it.
    var state = __mmapi_debug_state();
    var names = struct_get_names(state.fns);
    for (var i = 0; i < array_length(names); i++) {
        var record = state.fns[$ names[i]];
        if (is_struct(record) == false || record[$ "mod_name"] != mod_name) { continue; }
        hidden.fns[$ names[i]] = record;
        struct_remove(state.fns, names[i]);
        state.fns_rev += 1;
    }
    __mmapi_debug_emit_cache().catalog_dirty = true;
    return true;
}

// Call args pass through as JSON literals. A {"$ref": "path"} arg resolves to
// the live value first; an unresolved path becomes undefined.
function __mmapi_debug_resolve_args(raw_args) {
    if (is_array(raw_args) == false) { return []; }
    var out = [];
    for (var i = 0; i < array_length(raw_args); i++) {
        var value = raw_args[i];
        if (is_struct(value) && struct_exists(value, "$ref")) {
            var resolved = mmapi_debug_resolve(value[$ "$ref"]);
            if (mmapi_debug_is_unresolved(resolved)) {
                array_push(out, undefined);
            } else {
                array_push(out, resolved);
            }
        } else {
            array_push(out, value);
        }
    }
    return out;
}

// The throwing half, wrapped by the guarded caller below.
// request = {callable, args}, dispatched variadically through method_call.
function __mmapi_debug_invoke_raw(request) {
    return method_call(request.callable, request.args);
}

// A method reached by path is taken off its struct and run through the native.
// A call written as thing.method() gives an unbound function its struct as
// self, where an unbound function is a static or a plain function held in a
// field. The native gives it the caller's self, which here is the agent's. So
// the struct in the path is bound to the member first, and the method runs
// with the self it has when the game calls it. The engine has nothing that
// tells a bound function from an unbound one, so a function bound to some
// other struct is bound over as well, and a command that carries "bind": false
// asks for the function as it is. A receiver the engine will not bind, such as
// an array, leaves the member as it is.
function __mmapi_debug_bound(receiver, member) {
    var bound = member;
    try {
        if (typeof(member) == "method") { bound = method(receiver, member); }
    } catch (err) {
        bound = member;
    }
    return bound;
}

function __mmapi_debug_apply_call(command, rev) {
    var state = __mmapi_debug_state();
    var args = __mmapi_debug_resolve_args(command[$ "args"]);
    var fn_name = command[$ "fn"];
    var path = command[$ "path"];
    var callable = undefined;
    var label = "?";
    // The mod that registered the function, for the count of a failure. A
    // method reached by path was registered by nobody, so it has none.
    var owner = undefined;
    // Whether the call concerns an excluded mod. Its record is then kept apart
    // from the agent's state.
    var sealed = __mmapi_debug_refs_hidden(command[$ "args"]);

    if (fn_name != undefined && is_string(fn_name) == false) {
        // A registered function is found by its name, and a file from outside
        // can carry anything in that place.
        __mmapi_debug_keep_call(state, { target: label, args: args, error: "fn is not a name", game_frame: state.game_frame, rev: rev }, sealed);
        mmapi_log_warn(MMAPI_DEBUG_MOD, "[call] `fn` is not a name");
        return;
    }
    if (fn_name != undefined) {
        label = "fn:" + string(fn_name);
        if (__mmapi_debug_fn_hidden(fn_name)) { sealed = true; }
        var record = __mmapi_debug_fn_record(fn_name);
        if (record != undefined) {
            callable = record.fn;
            owner = record[$ "mod_name"];
            if (owner == undefined) { owner = "unknown"; }
        }
    } else if (is_string(path) && path != "") {
        label = path;
        if (__mmapi_debug_path_hidden(path)) { sealed = true; }
        var parts = string_split(path, ".");
        var part_count = array_length(parts);
        if (part_count < 2) {
            __mmapi_debug_keep_call(state, { target: label, args: args, error: "path needs a receiver and a method", game_frame: state.game_frame, rev: rev }, sealed);
            mmapi_log_warn(MMAPI_DEBUG_MOD, "[call] need receiver.method (or fn): " + path);
            return;
        }
        var method_name = parts[part_count - 1];
        var receiver_path = parts[0];
        for (var i = 1; i < part_count - 1; i++) { receiver_path += "." + parts[i]; }
        var receiver = mmapi_debug_resolve(receiver_path);
        if (mmapi_debug_is_unresolved(receiver)) {
            __mmapi_debug_keep_call(state, { target: label, args: args, error: "receiver unresolved", game_frame: state.game_frame, rev: rev }, sealed);
            mmapi_log_warn(MMAPI_DEBUG_MOD, "[call] receiver unresolved: " + receiver_path);
            return;
        }
        var member = __mmapi_debug_member(receiver, method_name);
        if (mmapi_debug_is_unresolved(member) == false) {
            // The member is bound unless the command says false.
            callable = member;
            if (command[$ "bind"] != false) { callable = __mmapi_debug_bound(receiver, member); }
        }
    } else {
        __mmapi_debug_keep_call(state, { target: label, args: args, error: "needs path or fn", game_frame: state.game_frame, rev: rev }, sealed);
        mmapi_log_warn(MMAPI_DEBUG_MOD, "[call] needs `path` or `fn`");
        return;
    }

    if (callable == undefined || typeof(callable) != "method") {
        __mmapi_debug_keep_call(state, { target: label, args: args, error: "not callable", game_frame: state.game_frame, rev: rev }, sealed);
        mmapi_log_warn(MMAPI_DEBUG_MOD, "[call] not callable: " + label);
        return;
    }

    var result = undefined;
    var threw = false;
    try {
        result = __mmapi_debug_invoke_raw({ callable: callable, args: args });
    } catch (err) {
        __mmapi_debug_keep_call(state, { target: label, args: args, error: string(err), game_frame: state.game_frame, rev: rev }, sealed);
        __mmapi_failure_count("call", owner);
        mmapi_log_error(MMAPI_DEBUG_MOD, "[call] " + label + " THREW: " + string(err));
        __mmapi_debug_error_hit("call", owner, undefined, err);
        threw = true;
    }
    if (threw) { return; }
    __mmapi_debug_keep_call(state, { target: label, args: args, result: result, game_frame: state.game_frame, rev: rev }, sealed);
    mmapi_log_info(MMAPI_DEBUG_MOD, "[call] " + label + " -> " + __mmapi_debug_json_preview(result, MMAPI_DEBUG_WATCH_MAX));
}

// Writes the agent's log file now when a line is waiting. A call made by hand
// is read back from the file, and its Info line would otherwise wait for the
// batch to fill, so the debug window calls this after a call. A call that
// arrives through the file protocol is left to the batch, since a client makes
// many of them and reads each result from the state snapshot.
function __mmapi_debug_flush_call_log() {
    if (mmapi_log_file_on() == false) { return; }
    if (__mmapi_log_buffer(MMAPI_DEBUG_MOD).pending > 0) { mmapi_log_flush(MMAPI_DEBUG_MOD); }
}

// -- control.json ------------------------------------------------------
// Adopts the watch list and breakpoints, and runs the rev-gated commands.

// The resume itself. It is made inside the agent's own pass, by a client's
// command or by a resume asked for from inside the game. The pass runs ahead
// of the game's clock, so the frame that follows runs whole, and the pass
// counts it once. The one resume made outside a pass is the agent letting go
// of the game when it is switched off.
function __mmapi_debug_resume(state) {
    __mmapi_debug_drop_spent_once(state);
    state.each_seen = {};
    state.paused = false;
    state.step_request = false;
    state.active_break = undefined;   // resumed, so no longer paused at a break
    PAUSE_STATUS = remove_flag(PAUSE_STATUS, PauseStatus.WINDOW);
}

// A resume asked for from inside the game, by the pause key, the debug window,
// or the console. Those run after the agent's pass, and the window and the
// console run after the game's clock as well, in the middle of a frame. A
// resume made there would let part of that frame run. So it is only asked for
// here, and the next pass makes it. Until then the agent stays paused.
function __mmapi_debug_request_resume(state) {
    if (state.paused == true) { state.resume_request = true; }
}

// Whether a break has to wait. While a resume is asked for and the frame is
// held, nothing breaks. No frame has run since the resume was asked for, and a
// hook that is dispatched in held frames would otherwise cancel every resume
// before the game moved. A frame that runs is another matter. A step taken in
// a pass lets its frame run, and a break reached in that frame stands, which
// drops the resume that was asked for.
function __mmapi_debug_break_waits(state) {
    return state.resume_request == true && state.frame_held == true;
}

// A step asked for from inside the game. It is the newer wish, so a resume
// that was asked for before it is dropped, and the game moves one frame.
function __mmapi_debug_request_step(state) {
    state.step_request = true;
    state.resume_request = false;
}

// Whether the agent sits paused, for a display. A resume that is asked for is
// as good as made, since the next pass makes it.
function __mmapi_debug_sits_paused(state) {
    return state.paused == true && state.resume_request != true;
}

// Makes a resume that was asked for since the last pass.
function __mmapi_debug_take_resume_request(state) {
    if (state.resume_request != true) { return; }
    state.resume_request = false;
    if (state.paused == true) { __mmapi_debug_resume(state); }
}

// -- keys --------------------------------------------------------------
// Enumerate a container's child names at a dotted path, powering the client's
// path autocomplete. The result is published in state.json.last_keys.

// The throwing half, wrapped by the guarded caller below. Returns the child
// names of the container at `path`.
function __mmapi_debug_keys_raw(path) {
    var value = mmapi_debug_resolve(path);
    if (mmapi_debug_is_unresolved(value)) { return []; }
    if (is_array(value)) {
        var out = [];
        var n = array_length(value);
        for (var i = 0; i < n && i < 500; i++) { array_push(out, string(i)); }
        return out;
    }
    if (is_struct(value)) { return struct_get_names(value); }
    // An instance has no enumerable keys, so its variables are found by name.
    if (__mmapi_debug_is_instance(value)) { return __mmapi_debug_instance_keys(value); }
    return [];   // a primitive has no keys
}

// The list is echoed in state.json.last_keys with the batch's `rev`, as a
// call's result is.
function __mmapi_debug_apply_keys(command, rev) {
    var state = __mmapi_debug_state();
    var path = command[$ "path"];
    if (is_string(path) == false || path == "") {
        // A command that names no path is answered as well, so a client that
        // waits for its own `rev` gets its answer.
        state.last_keys = { path: "?", keys: [], error: "needs a path", rev: rev };
        __mmapi_debug_answers().last_keys = undefined;
        mmapi_log_warn(MMAPI_DEBUG_MOD, "[keys] needs a `path`");
        return;
    }
    var keys = [];
    try {
        var raw_keys = __mmapi_debug_keys_raw(path);
        if (is_array(raw_keys)) { keys = raw_keys; }
    } catch (err) {
        // keys stays []: an unreadable path lists nothing
    }
    if (array_length(keys) > 300) {
        var capped = [];
        for (var i = 0; i < 300; i++) { array_push(capped, keys[i]); }
        keys = capped;
    }
    // The newest list is the only one, so the other place is emptied.
    var answers = __mmapi_debug_answers();
    var record = { path: path, keys: keys, rev: rev };
    if (__mmapi_debug_path_hidden(path)) {
        answers.last_keys = record;
        state.last_keys = undefined;
    } else {
        state.last_keys = record;
        answers.last_keys = undefined;
    }
}

function __mmapi_debug_apply_commands(state, data) {
    var rev = data[$ "rev"];
    if (rev == undefined) { return; }
    // A file from outside can carry anything, and a text does not compare with
    // a number. Its commands are not run, and the log says why.
    if (is_real(rev) == false) {
        mmapi_warn_rate_limited("debug:rev", MMAPI_DEBUG_MOD, "[cmd] the control file's `rev` is not a number, so its commands are not run");
        return;
    }
    if (rev <= state.applied_rev) { return; }   // already applied, or stale
    state.applied_rev = rev;
    state.force_emit = true;   // flush applied_rev this frame, so a command whose
                               // effect crashes a later frame does not replay on restart

    var commands = data[$ "commands"];
    if (is_array(commands) == false) { return; }
    for (var i = 0; i < array_length(commands); i++) {
        var command = commands[i];
        if (is_struct(command) == false) { continue; }
        var op = command[$ "op"];
        if (op == "pause") {
            state.paused = true;
            state.step_request = false;
            state.resume_request = false;
        } else if (op == "resume") {
            __mmapi_debug_resume(state);
        } else if (op == "step") {
            if (state.paused) { state.step_request = true; }
        } else if (op == "set") {
            __mmapi_debug_apply_set(command[$ "path"], command[$ "value"]);
        } else if (op == "call") {
            __mmapi_debug_apply_call(command, rev);
        } else if (op == "keys") {
            __mmapi_debug_apply_keys(command, rev);
        } else {
            mmapi_log_warn(MMAPI_DEBUG_MOD, "[cmd] unknown op: " + string(op));
            continue;
        }
        mmapi_log_info(MMAPI_DEBUG_MOD, "[cmd rev=" + string(rev) + "] applied " + string(op));
    }
}

function __mmapi_debug_poll_control(state) {
    var path = __mmapi_debug_control_path();
    // A client's request for the snapshot lasts as long as its file does. A
    // file that is there and does not parse is a write caught halfway, so the
    // request is left as it was.
    if (file_exists(path) == false) {
        state.client_emit = false;
        __mmapi_debug_forget_spent(state);
        return;
    }
    var data = try_read_json_file(path, undefined, false);
    if (is_struct(data) == false) { return; }
    state.client_emit = (data[$ "emit"] == true);
    // A list is adopted only when the file carries one. A client that writes
    // the request alone, with no lists, leaves each of them as it is, and so
    // does a client that knows nothing of a list added later.
    var watch_paths = data[$ "watch_paths"];
    if (is_array(watch_paths)) { state.watch_paths = watch_paths; }
    var breakpoints = data[$ "breakpoints"];
    if (is_array(breakpoints)) { state.breakpoints = breakpoints; }
    var hook_breakpoints = data[$ "hook_breakpoints"];
    if (is_array(hook_breakpoints)) {
        state.hook_breakpoints = __mmapi_debug_unspent_hooks(state, hook_breakpoints);
        state.hooks_from_file = true;
        __mmapi_debug_spent_taken_out(state);
    } else {
        __mmapi_debug_forget_spent(state);
    }
    // The switch for a break on an error is taken the same way, only from a
    // file that carries it.
    var break_on_error = data[$ "break_on_error"];
    if (break_on_error != undefined) { state.break_on_error = (break_on_error == true); }
    __mmapi_debug_apply_commands(state, data);
}

// -- Breakpoints -------------------------------------------------------
// Auto-pause on a condition. "edge", the client default, fires on the
// false->true transition only. A newly-added edge breakpoint primes to the
// current condition on first sight, so one already true at creation arms rather
// than firing, then fires when the value leaves the condition and re-enters it.
// "level" fires every frame the condition holds, the way a visual debugger
// does, where Resume advances one frame.

// The throwing half, wrapped by the guarded caller below.
// request = {current, op, target}. A mixed-type comparison can throw, and the
// guarded caller reports that as not-satisfied.
function __mmapi_debug_compare_raw(request) {
    var current = request.current;
    var op = request.op;
    var target = request.target;
    if (op == "==") { return current == target; }
    if (op == "!=") { return current != target; }
    if (op == "<")  { return current <  target; }
    if (op == "<=") { return current <= target; }
    if (op == ">")  { return current >  target; }
    if (op == ">=") { return current >= target; }
    return false;
}

// A path that is not found holds no condition, so a breakpoint on something
// that is not there yet stays quiet. The one exception is a condition that asks
// whether the path is found, by giving the text a missing path reads as for its
// value. `==` then holds while the path is not found and `!=` while it is.
#macro MMAPI_DEBUG_UNRESOLVED_TEXT "<unresolved>"

function __mmapi_debug_condition_holds(current, op, target) {
    var missing = mmapi_debug_is_unresolved(current);
    if (is_string(target) && target == MMAPI_DEBUG_UNRESOLVED_TEXT) {
        if (op == "==") { return missing; }
        if (op == "!=") { return missing == false; }
        return false;
    }
    if (missing) { return false; }
    try {
        return __mmapi_debug_compare_raw({ current: current, op: op, target: target }) == true;
    } catch (err) {
        return false;
    }
}

// The key a breakpoint's edge memory is kept under. It is the condition as
// text, since a client's file hands over new entries on every poll and the
// memory has to outlast them. The value goes in with its type, so a number and
// the text of that number are two conditions, and the mode goes in, so a level
// breakpoint does not write the memory an edge one reads. A struct or an array
// is live data and goes in as its kind alone, and a long text as its start and
// its length, which keeps the key cheap to build on every frame.
function __mmapi_debug_bp_signature(bp) {
    var value = bp[$ "value"];
    var sign = "";
    if (is_struct(value)) {
        sign = "struct";
    } else if (is_array(value)) {
        sign = "array";
    } else if (is_string(value) && string_length(value) > 160) {
        sign = "string:" + string_copy(value, 1, 160) + "+" + string(string_length(value));
    } else {
        sign = typeof(value) + ":" + string(value);
    }
    var mode = "level";
    if (bp[$ "mode"] == "edge") { mode = "edge"; }
    return string(bp[$ "path"]) + "|" + string(bp[$ "op"]) + "|" + sign + "|" + mode;
}

function __mmapi_debug_check_breakpoints(state) {
    // A step takes its frame, and a resume made in this pass lets its frame
    // run, before the conditions are looked at again. Otherwise a "level"
    // breakpoint would pause again before any frame ran, which strands the
    // user, and a step would be canceled.
    if (state.step_request) { return; }
    if (state.entry_paused == true && state.paused == false) { return; }

    // Whether the agent was already paused when this pass began. A break is
    // logged when it pauses the agent, and when its condition comes to hold
    // during a pause. A level breakpoint fires on every frame it holds, so a
    // line per firing would be a line per frame for as long as the agent sat
    // paused at it.
    var was_paused = (state.paused == true);

    var breakpoints = state.breakpoints;
    if (is_array(breakpoints) == false) { return; }
    var answers = __mmapi_debug_answers();
    var bp_state = answers.bp_state;
    // Whether the agent sits at a break on a hook, an error, or a label. A
    // condition's break always has a path, and those three never do.
    var active = state.active_break;
    var held = was_paused && is_struct(active) && active[$ "path"] == undefined;
    for (var i = 0; i < array_length(breakpoints); i++) {
        var bp = breakpoints[i];
        if (is_struct(bp) == false) { continue; }
        // A breakpoint is enabled unless it is explicitly false.
        if (bp[$ "enabled"] == false) { continue; }

        var path = bp[$ "path"];
        var op = bp[$ "op"];
        var target = bp[$ "value"];
        var current = mmapi_debug_resolve(path);
        var holds = __mmapi_debug_condition_holds(current, op, target);

        var signature = __mmapi_debug_bp_signature(bp);
        var bp_record = bp_state[$ signature];
        var first_sight = (is_struct(bp_record) == false);
        var previous = false;
        if (first_sight == false) { previous = bp_record.was; }

        var is_edge = (bp[$ "mode"] == "edge");
        var should_fire;
        if (is_edge) {
            // Fire only on a genuine false->true transition. On first sight of a
            // newly-added breakpoint, prime the baseline to the current
            // condition instead of firing: an already-true condition is not a
            // transition, so it arms and fires on re-entry.
            should_fire = (holds && previous != true && first_sight == false);
        } else {
            should_fire = holds;   // "level" fires every frame the condition holds
        }

        // Such a break keeps its place and its call stack. The condition is
        // skipped with its edge memory left as it was, so it is checked again
        // after the resume and fires then if it still holds.
        if (should_fire && held) { continue; }

        if (should_fire) {
            state.paused = true;
            state.step_request = false;
            var got;
            if (mmapi_debug_is_unresolved(current)) { got = "<unresolved>"; } else { got = current; }
            var kind;
            if (is_edge) { kind = "edge"; } else { kind = "level"; }
            if (__mmapi_debug_path_hidden(path)) {
                // What was read from an excluded mod's global stays out of the
                // record, which the window may browse.
                state.last_break = {
                    kind: kind,
                    path: path, op: op, value: target,
                    game_frame: state.game_frame,
                };
                answers.got = got;
                answers.got_of = state.last_break;
            } else {
                state.last_break = {
                    kind: kind,
                    path: path, op: op, value: target,
                    got: got,
                    game_frame: state.game_frame,
                };
                answers.got = undefined;
                answers.got_of = undefined;
            }
            state.active_break = state.last_break;   // paused here, and the client highlights it
            if (was_paused == false || previous != true) {
                mmapi_log_info(MMAPI_DEBUG_MOD,
                    "[break] " + string(path) + " " + string(op) + " " + __mmapi_debug_safe_json(target)
                    + " (got " + __mmapi_debug_json_preview(got, MMAPI_DEBUG_WATCH_MAX) + ") @ game_frame " + string(state.game_frame));
            }
        }
        bp_state[$ signature] = { was: holds };
    }

    // Prune edge-state for breakpoints that are no longer present, so a
    // deleted-then-recreated breakpoint primes fresh on first sight instead of
    // inheriting a stale baseline. A breakpoint that is disabled but still
    // present keeps its state: disable is a pause, not a reset.
    var live = {};
    for (var li = 0; li < array_length(breakpoints); li++) {
        var lbp = breakpoints[li];
        if (is_struct(lbp)) { live[$ __mmapi_debug_bp_signature(lbp)] = true; }
    }
    var known = struct_get_names(bp_state);
    for (var ki = 0; ki < array_length(known); ki++) {
        if (live[$ known[ki]] == undefined) { struct_remove(bp_state, known[ki]); }
    }
}

// -- Captured call stacks ----------------------------------------------
// The agent pauses the game between frames, so a paused game has no call stack
// of its own. A stack is captured where the framework's code runs inside the
// game's flow, and kept on the break it belongs to.
//
// A stack is kept as rows, the innermost call first. A row is { path, line,
// owner }, with the owner as __mmapi_stack_owner gives it. Four things are
// left out. The framework's own frames at the top are, since they are the
// capture itself. A native that called back into script is, since it carries
// only an address. A try shows as its body's frame, a callback, and the
// function's frame, which are one function, so they are one row. And the
// small function a traced call goes through is (see __mmapi_error_traced),
// since it is the framework's own way of calling a mod's code and not a step
// of the program.
//
// A frame in an excluded mod's folder is the row { hidden: true }, with no
// path and no line. It is blanked here and not where it is shown, since the
// stack is kept on the agent's state, which the debug window can browse.

// The text a try's callback reads as this session, learned once from a stack
// read inside a try. "" when it cannot be learned, and then nothing is folded.
function __mmapi_debug_try_marker() {
    var marker = global[$ "__mmapi_stack_try_marker"];
    if (marker != undefined) { return marker; }
    marker = "";
    try {
        var stack = debug_get_callstack(3);
        if (array_length(stack) >= 3 && string_pos("<callback", string(stack[2])) == 1) {
            marker = string(stack[2]);
        }
    } catch (err) {
        marker = "";
    }
    global.__mmapi_stack_try_marker = marker;
    return marker;
}

// The frames of the small functions a traced call goes through, as the engine
// writes them in a stack, learned once for the session. Each one is called
// here with a function that reads the stack and gives back its caller's
// entry. One whose frame cannot be learned is not in the set, and its frame
// keeps its row.
function __mmapi_debug_traced_frames() {
    var known = global[$ "__mmapi_stack_traced_frames"];
    if (known != undefined) { return known; }
    known = {};
    try {
        var probe = { fn: __mmapi_debug_caller_entry, callback: __mmapi_debug_caller_entry,
            save_fn: __mmapi_debug_caller_entry, load_fn: __mmapi_debug_caller_entry };
        var found = [__mmapi_traced_fn0(probe), __mmapi_traced_fn1(probe, undefined), __mmapi_traced_fn2(probe, undefined, undefined),
            __mmapi_traced_callback(probe), __mmapi_traced_save_fn(probe), __mmapi_traced_load_fn(probe, undefined)];
        for (var i = 0; i < array_length(found); i++) {
            if (is_string(found[i])) { known[$ found[i]] = true; }
        }
    } catch (err) {
        known = {};
    }
    global.__mmapi_stack_traced_frames = known;
    return known;
}

// The stack entry of the function that called this one, which is the second
// frame of the stack read here. undefined when the stack holds no second.
function __mmapi_debug_caller_entry() {
    var stack = debug_get_callstack(3);
    var frames = 0;
    for (var i = 0; i < array_length(stack); i++) {
        if (__mmapi_stack_frame(stack[i]) == undefined) { continue; }
        frames += 1;
        if (frames == 2) { return string(stack[i]); }
    }
    return undefined;
}

// The rows of a stack as the engine gave it.
function __mmapi_debug_stack_rows(raw, try_marker) {
    var rows = [];
    if (is_array(raw) == false) { return rows; }
    var traced = __mmapi_debug_traced_frames();
    var hidden_folders = undefined;
    var hidden = global[$ "__mmapi_debug_hidden"];
    if (hidden != undefined) { hidden_folders = hidden[$ "folders"]; }
    var leading = true;
    var last_path = undefined;
    var fold_path = undefined;
    for (var i = 0; i < array_length(raw); i++) {
        var text = string(raw[i]);
        var frame = __mmapi_stack_frame(text);
        if (frame == undefined) {
            fold_path = undefined;
            if (try_marker != "" && text == try_marker) { fold_path = last_path; }
            continue;
        }
        var folded = (fold_path != undefined && frame.path == fold_path);
        fold_path = undefined;
        last_path = frame.path;
        if (folded) { continue; }
        if (traced[$ text] == true) { continue; }
        var owner = __mmapi_stack_owner(frame);
        if (leading && owner == "mmapi") { continue; }
        leading = false;
        if (frame.area == "scripts" && hidden_folders != undefined && hidden_folders[$ frame.folder] == true) {
            array_push(rows, { hidden: true });
            continue;
        }
        array_push(rows, { path: frame.path, line: frame.line, owner: owner });
    }
    return rows;
}

// The call stack at this point as rows, or undefined when none can be had. No
// stack is captured in a session where an excluded mod's folder could not be
// read.
function __mmapi_debug_capture_stack() {
    var hidden = global[$ "__mmapi_debug_hidden"];
    if (hidden != undefined && hidden[$ "stack_off"] == true) { return undefined; }
    var rows = undefined;
    try {
        rows = __mmapi_debug_stack_rows(debug_get_callstack(), __mmapi_debug_try_marker());
    } catch (err) {
        rows = undefined;
    }
    return rows;
}

// Whether a value is true the way an `if` reads it, so a count or any other
// number that an `if` takes as true is taken as true here. An `if` reads a
// value of any kind and never throws.
function __mmapi_debug_truthy(value) {
    if (value) { return true; }
    return false;
}

// Drop this into mod code to instrument it: it pauses, edge-triggered per
// label, when reached with cond true.
// Example: mmapi_debug_break("level_start", my_mod_current_level() == 3);
// Inert until the agent is enabled, so it does no config IO from hot paths.
function mmapi_debug_break(label, cond) {
    var state = __mmapi_debug_state();
    if (state.enabled_checked == false || state.enabled == false) { return; }
    var labels = __mmapi_debug_answers().label_state;
    if (__mmapi_debug_truthy(cond) == false) {
        labels[$ label] = false;
        return;
    }
    var previous = labels[$ label];
    if (previous != true) {
        // A break that has to wait leaves the label's edge as it was, so the
        // label fires the next time it is reached with its condition true.
        if (__mmapi_debug_break_waits(state)) { return; }
        state.paused = true;
        state.step_request = false;
        state.resume_request = false;
        state.last_break = { kind: "mmapi_debug_break", label: label, game_frame: state.game_frame,
            stack: __mmapi_debug_capture_stack() };
        state.active_break = state.last_break;
        mmapi_log_info(MMAPI_DEBUG_MOD, "[break] mmapi_debug_break('" + string(label) + "') @ game_frame " + string(state.game_frame));
    }
    labels[$ label] = true;
}

// Like mmapi_debug_break, but it fires every time it is reached, with no edge
// and no condition, to stop each time an event happens. It is not for a line
// that runs on every frame, which would pause again on every frame after a
// resume.
//
// A call in code that runs while the game is paused is reached again on every
// paused frame. A label that was already reached during this pause changes
// nothing when it is reached again. The break keeps the stack it was first
// reached with, its line is written for the pause and not for each of those
// frames, and a step that was asked for is left to take its frame. The labels
// are forgotten when the game leaves the pause, on a resume or a step.
function mmapi_debug_break_each(label) {
    var state = __mmapi_debug_state();
    if (state.enabled_checked == false || state.enabled == false) { return; }
    // A break that has to wait is not taken. A call that is reached on every
    // frame is reached again in the frame that runs.
    if (__mmapi_debug_break_waits(state)) { return; }
    var key = string(label);
    if (state.paused != true) { state.each_seen = {}; }
    if (state.each_seen[$ key] == true) { return; }
    state.each_seen[$ key] = true;
    state.paused = true;
    state.step_request = false;
    state.resume_request = false;
    state.last_break = { kind: "mmapi_debug_break_each", label: label, game_frame: state.game_frame,
        stack: __mmapi_debug_capture_stack() };
    state.active_break = state.last_break;
    mmapi_log_info(MMAPI_DEBUG_MOD, "[break] mmapi_debug_break_each('" + string(label) + "') @ game_frame " + string(state.game_frame));
}

// -- Hook breakpoints --------------------------------------------------
// A break on a hook pauses the game when that hook is dispatched, and keeps
// the call stack of the dispatch, which says what in the game led to it. The
// entries are { hook, enabled, once } in a list of their own, apart from the
// conditions, which are checked between frames and have no stack to keep. An
// entry is enabled unless `enabled` is false. One with `once` true is spent
// when it fires, and is removed when the game leaves that break, on a resume
// or a step. Until then it stays in the list, so the debug window can show the
// entry the game is paused at. A client's file that still carries a spent
// entry does not bring it back.
//
// The dispatchers call this through __mmapi_hook_fired, and only while the
// list holds something. The pause takes hold on the next frame, so the frame
// that dispatched the hook runs to its end first.
//
// A hit changes nothing while the agent sits at a break. So the first hit in
// a frame keeps its stack, and a hook that goes on being dispatched while the
// game is paused, as a draw hook does, does not fire again and again. A frame
// let through by a step has no break to sit at, so a hit in it fires afresh.
// A hit that has to wait changes nothing either (see
// __mmapi_debug_break_waits), so such a hook pauses again in the frame that
// runs, one frame after each resume.
function __mmapi_debug_hook_hit(state, hook_name) {
    if (state.paused == true && is_struct(state.active_break)) { return; }
    if (__mmapi_debug_break_waits(state)) { return; }
    var list = state.hook_breakpoints;
    for (var i = 0; i < array_length(list); i++) {
        var entry = list[i];
        if (is_struct(entry) == false || entry[$ "hook"] != hook_name) { continue; }
        if (entry[$ "enabled"] == false) { continue; }
        if (entry[$ "once"] == true) { state.once_spent = hook_name; }
        state.paused = true;
        state.step_request = false;
        state.resume_request = false;
        state.last_break = { kind: "hook", hook: hook_name, game_frame: state.game_frame,
            stack: __mmapi_debug_capture_stack() };
        state.active_break = state.last_break;
        mmapi_log_info(MMAPI_DEBUG_MOD, "[break] hook " + string(hook_name) + " @ game_frame " + string(state.game_frame));
        return;
    }
}

// Removes the `once` entry that fired, when the game leaves the break it
// caused. The hook is remembered by name and not read from the active break,
// since a label break reached during the pause takes the active break over.
// A list a client's control file carries is taken from that file again on the
// next poll, and the file may still carry the entry. So the hook's name is
// kept as spent for such a list, and the poll leaves the entry out. It is kept
// only when the list still held the entry. A client that took the entry out
// of its file has nothing there to bring back, and may put it in again at once.
function __mmapi_debug_drop_spent_once(state) {
    var hook_name = state.once_spent;
    if (hook_name == undefined) { return; }
    state.once_spent = undefined;
    var list = state.hook_breakpoints;
    if (is_array(list) == false) { return; }
    for (var i = 0; i < array_length(list); i++) {
        var entry = list[i];
        if (is_struct(entry) && entry[$ "hook"] == hook_name && entry[$ "once"] == true) {
            array_delete(list, i, 1);
            if (state.hooks_from_file == true) { state.once_done[$ string(hook_name)] = true; }
            return;
        }
    }
}

// A client that took the spent entry out of its file has dropped that entry
// itself. Nothing is left for the leave to remove, so the hook is no longer
// held as spent. An entry the client writes for it after that is a new one,
// even while the game still sits at the break, and it is not removed when the
// game leaves.
function __mmapi_debug_spent_taken_out(state) {
    var hook_name = state.once_spent;
    if (hook_name == undefined) { return; }
    var list = state.hook_breakpoints;
    for (var i = 0; i < array_length(list); i++) {
        var entry = list[i];
        if (is_struct(entry) && entry[$ "hook"] == hook_name && entry[$ "once"] == true) { return; }
    }
    state.once_spent = undefined;
}

// The hook list a client's file carries, less its `once` entries that are
// spent. A spent entry would come back unspent on every poll for as long as
// the file carries it, so it is left out of the list the agent takes. A hook is
// forgotten when the file's list holds no `once` entry for it, which is how a
// client arms it again. A list with nothing spent in it is taken as it is.
function __mmapi_debug_unspent_hooks(state, list) {
    var done = state.once_done;
    var names = struct_get_names(done);
    if (array_length(names) == 0) { return list; }
    var carried = {};
    var kept = [];
    for (var i = 0; i < array_length(list); i++) {
        var entry = list[i];
        if (is_struct(entry) && entry[$ "once"] == true && done[$ string(entry[$ "hook"])] == true) {
            carried[$ string(entry[$ "hook"])] = true;
            continue;
        }
        array_push(kept, entry);
    }
    for (var n = 0; n < array_length(names); n++) {
        if (carried[$ names[n]] != true) { struct_remove(done, names[n]); }
    }
    return kept;
}

// Forgets every spent hook. No file, or a file that carries no hook list, can
// bring a spent entry back, so there is nothing left to hold out.
function __mmapi_debug_forget_spent(state) {
    state.hooks_from_file = false;
    if (array_length(struct_get_names(state.once_done)) > 0) { state.once_done = {}; }
}

// -- A break on an error -----------------------------------------------
// With its switch on, the agent pauses the game when a mod's code throws
// inside a call the framework made, and keeps the call stack of the throw.
// That covers the six kinds of call the error count covers, which are a hook
// handler, an installer, a hotkey callback, a modsave function, a console
// command, and a function the agent ran.
//
// The stack is the engine's. It records one when an error is raised, and it
// puts it in the error's text only when the error crosses a native call on its
// way to the catch. So while the switch is on the framework calls mod code
// through method_call (see __mmapi_error_traced), and the rows here are read
// from that text. The first row is the line that threw.
//
// Only an error that leaves the mod's code reaches the framework. One that the
// mod catches itself is never seen. One that the mod catches and throws again
// shows the line of the second throw, since the mod's own catch got the
// message alone.
//
// The break is { kind: "error", error_kind, mod_name, hook, message,
// game_frame, stack }. `hook` is set for a hook handler alone, and `mod_name`
// is undefined for a function the agent ran by path. The pause follows the
// rule of a break on a hook. The first error in a frame keeps its stack, and
// one that arrives while the agent sits at a break changes nothing.

// A caught error's text without its quoting. The engine's own error is a
// handle, and its text is written the way a string is written in code. It sits
// between two double quotes, and inside it a backslash stands before a quote,
// before a backslash, and in place of a line break. Each of those is put back.
// A text that does not start with a quote is returned as it is.
function __mmapi_debug_unquote(text) {
    text = string(text);
    var length = string_length(text);
    if (length < 2 || string_char_at(text, 1) != "\"") { return text; }
    // The closing quote is the last character, unless a backslash before it
    // makes it a quote of the text's own. An even run of backslashes does not.
    var body_length = length - 1;
    if (string_char_at(text, length) == "\"") {
        var slashes = 0;
        while (length - 1 - slashes >= 2 && string_char_at(text, length - 1 - slashes) == "\\") { slashes += 1; }
        if (slashes % 2 == 0) { body_length = length - 2; }
    }
    var rest = string_copy(text, 2, body_length);
    var out = "";
    while (true) {
        var at = string_pos("\\", rest);
        if (at == 0) {
            out += rest;
            break;
        }
        out += string_copy(rest, 1, at - 1);
        var next = string_char_at(rest, at + 1);
        if (next == "n") {
            out += "\n";
        } else if (next == "r") {
            out += "\r";
        } else if (next == "t") {
            out += "\t";
        } else {
            out += next;
        }
        var left = string_length(rest) - at - 1;
        if (left <= 0) { break; }
        rest = string_copy(rest, at + 2, left);
    }
    return out;
}

// One line of a backtrace as its frame's text, or undefined when the line is
// no frame. A frame's line is its number, a colon, a space, and the frame.
function __mmapi_debug_backtrace_entry(line) {
    var length = string_length(line);
    var i = 1;
    while (i <= length && string_char_at(line, i) == " ") { i += 1; }
    var digits = 0;
    while (i <= length && string_pos(string_char_at(line, i), "0123456789") > 0) {
        i += 1;
        digits += 1;
    }
    if (digits == 0 || i + 1 > length) { return undefined; }
    if (string_char_at(line, i) != ":" || string_char_at(line, i + 1) != " ") { return undefined; }
    var entry = string_copy(line, i + 2, length - i - 1);
    // The last line of a quoted text carries the closing quote, and a text
    // quoted twice leaves a backslash before each line break.
    var last = string_length(entry);
    while (last > 0 && (string_char_at(entry, last) == "\"" || string_char_at(entry, last) == " " || string_char_at(entry, last) == "\\")) {
        entry = string_copy(entry, 1, last - 1);
        last -= 1;
    }
    if (entry == "") { return undefined; }
    return entry;
}

// The entries of the backtrace in an error's text, the innermost call first,
// as debug_get_callstack gives them. undefined when the text holds none. A
// caught error's text is quoted, and the quoting is taken off first, so that a
// path with a backslash in it reads as the live stack gives it. The first
// block is the one read, since a later one belongs to an error that was thrown
// again.
function __mmapi_debug_backtrace_entries(text) {
    text = __mmapi_debug_unquote(text);
    var marker = "VM backtrace:";
    var at = string_pos(marker, text);
    if (at == 0) { return undefined; }
    var start = at + string_length(marker);
    var rest = string_copy(text, start, string_length(text) - start + 1);
    // A text that something else quoted has its line breaks as a backslash
    // and an n, and no real one.
    if (string_pos("\n", rest) == 0) { rest = string_replace_all(rest, "\\n", "\n"); }
    rest = string_replace_all(rest, "\r", "");
    var entries = [];
    var more = true;
    while (more) {
        var cut = string_pos("\n", rest);
        var line = rest;
        if (cut > 0) {
            line = string_copy(rest, 1, cut - 1);
            rest = string_copy(rest, cut + 1, string_length(rest) - cut);
        } else {
            more = false;
        }
        var entry = __mmapi_debug_backtrace_entry(line);
        if (entry != undefined) {
            array_push(entries, entry);
            continue;
        }
        // The rest of the marker's own line is empty. Past the first frame, a
        // line that is no frame ends the block.
        if (array_length(entries) > 0) { break; }
    }
    // A block with no frame in it holds no entries.
    if (array_length(entries) == 0) { return undefined; }
    return entries;
}

// The place of the frame around a try, given the place of the try's callback
// in a list of entries, or -1. The engine shows a try as its body's frame, a
// callback, and the frame around it, which is the same function again. The
// frame around is given only when the body's frame is in the same file, which
// a try's always is.
function __mmapi_debug_backtrace_try_frame(entries, callback_at) {
    if (callback_at < 1 || callback_at + 1 >= array_length(entries)) { return -1; }
    var body = __mmapi_stack_frame(string(entries[callback_at - 1]));
    var around = __mmapi_stack_frame(string(entries[callback_at + 1]));
    if (body == undefined || around == undefined) { return -1; }
    if (body.path != around.path) { return -1; }
    return callback_at + 1;
}

// The entries of a backtrace without the second frame of each try that can be
// proved to be one. In a backtrace a callback reads with a new address every
// time, so a try's cannot be told from any other native's by looking at it,
// and a native such as method_call can sit between two frames of one file too.
// The stack as it stands at the catch settles it, with nothing assumed.
//
// From the function that caught the error outward, the backtrace and the live
// stack are the same calls, entry for entry. In a live stack a try's callback
// is the one address learned for the session, so each try out there is known.
// The catching function is where the two part. The live stack has it at its
// catch, and the backtrace has it as the frame around its own try, which is a
// try because it caught the error.
//
// Nothing between the throw and the catch is left out, since nothing there
// can be proved.
//
// `entries` is the backtrace and `live` the stack read at the catch, each the
// innermost call first. `try_marker` is the session's try callback, or "".
function __mmapi_debug_backtrace_fold(entries, live, try_marker) {
    if (is_array(entries) == false || is_array(live) == false) { return entries; }
    var count = array_length(entries);
    var drop = array_create(count, false);
    var i = count - 1;
    var j = array_length(live) - 1;
    while (i >= 0 && j >= 0) {
        var theirs = string(entries[i]);
        var ours = string(live[j]);
        var theirs_callback = (string_pos("<callback", theirs) == 1);
        var ours_callback = (string_pos("<callback", ours) == 1);
        if (theirs_callback != ours_callback) { break; }
        if (theirs_callback == false && theirs != ours) { break; }
        if (theirs_callback && try_marker != "" && ours == try_marker) {
            var around = __mmapi_debug_backtrace_try_frame(entries, i);
            if (around >= 0) { drop[around] = true; }
        }
        i -= 1;
        j -= 1;
    }
    // Where the two part, both show the catching function, at two lines.
    if (i >= 2 && j >= 0) {
        var there = __mmapi_stack_frame(string(entries[i]));
        var here = __mmapi_stack_frame(string(live[j]));
        if (there != undefined && here != undefined && there.path == here.path
                && string_pos("<callback", string(entries[i - 1])) == 1) {
            var caught = __mmapi_debug_backtrace_try_frame(entries, i - 1);
            if (caught >= 0) { drop[caught] = true; }
        }
    }
    var kept = [];
    for (var k = 0; k < count; k++) {
        if (drop[k] == false) { array_push(kept, entries[k]); }
    }
    return kept;
}

// The rows of the backtrace in an error's text. undefined when the text holds
// none, and in a session where no stack is kept. This is called from the catch
// that received the error, since the live stack read here is what the folding
// of each try goes by.
function __mmapi_debug_error_stack(text) {
    var hidden = global[$ "__mmapi_debug_hidden"];
    if (hidden != undefined && hidden[$ "stack_off"] == true) { return undefined; }
    var rows = undefined;
    try {
        var entries = __mmapi_debug_backtrace_entries(text);
        if (is_array(entries)) {
            entries = __mmapi_debug_backtrace_fold(entries, debug_get_callstack(), __mmapi_debug_try_marker());
            // The folding is done, so the row maker is given no marker.
            rows = __mmapi_debug_stack_rows(entries, "");
        }
    } catch (err) {
        rows = undefined;
    }
    return rows;
}

// An error's message for a display, which is its text without the backtrace.
// The engine's own error is a handle whose text is quoted, and that quoting is
// taken off. A thrown text is left as it is.
function __mmapi_debug_error_message(err) {
    var text = "";
    try {
        text = string(err);
        if (typeof(err) == "ptr") {
            text = __mmapi_debug_error_display(text);
        } else {
            text = __mmapi_console_error_text(text);
        }
    } catch (failed) {
        return text;
    }
    return text;
}

// What a mod threw, out of the engine's text for it. The engine writes a
// thrown value as the words script error, a colon, and the value between two
// backticks, and a thrown text sits in double quotes there. The wrapper comes
// off, so a thrown text reads as the mod wrote it, which is also how it reads
// when its error crossed no native call. Any other text is an error of the
// engine's own, and it is left as it is.
function __mmapi_debug_thrown_text(text) {
    var head = "script error: `";
    var head_length = string_length(head);
    var length = string_length(text);
    if (length <= head_length + 1 || string_copy(text, 1, head_length) != head) { return text; }
    if (string_char_at(text, length) != "`") { return text; }
    return __mmapi_debug_unquote(string_copy(text, head_length + 1, length - head_length - 1));
}

// An error's text for a display, from the whole text the engine's handle
// gives. The quoting comes off, the backtrace is cut, and a thrown value is
// taken out of its wrapper. The agent's record and the log keep the whole
// text.
function __mmapi_debug_error_display(text) {
    return __mmapi_debug_thrown_text(__mmapi_console_error_text(__mmapi_debug_unquote(string(text))));
}

// A break on an error in words, for the bar, the console, the debug window,
// and the log. A hook handler's reads "error in <mod> on <hook>". Any other
// call's reads "error in <mod> <kind>", such as "error in my_mod installer". A
// function the agent ran by path has no mod, and reads "error in (path call)".
function __mmapi_debug_error_break_text(record) {
    var who = record[$ "mod_name"];
    if (who == undefined) { return "error in (path call)"; }
    var hook = record[$ "hook"];
    if (hook != undefined) { return "error in " + string(who) + " on " + string(hook); }
    return "error in " + string(who) + " " + string(record[$ "error_kind"]);
}

// One error, from wherever the framework caught it. With the switch off this
// is three reads.
function __mmapi_debug_error_hit(kind, mod_name, hook_name, err) {
    var state = global[$ "__mmapi_debug"];
    if (state == undefined || state.enabled != true || state.break_on_error != true) { return; }
    if (state.paused == true && is_struct(state.active_break)) { return; }
    if (__mmapi_debug_break_waits(state)) { return; }
    var text = "";
    try {
        text = string(err);
    } catch (failed) {
        text = "";
    }
    var stack = __mmapi_debug_error_stack(text);
    // An error that crossed no native call carries no backtrace, and a
    // backtrace whose frames cannot be read gives no rows. The stack at the
    // catch is kept in either one's place, which says what led to the call.
    if (is_array(stack) == false || array_length(stack) == 0) { stack = __mmapi_debug_capture_stack(); }
    state.paused = true;
    state.step_request = false;
    state.resume_request = false;
    state.last_break = { kind: "error", error_kind: kind, mod_name: mod_name, hook: hook_name,
        message: __mmapi_debug_error_message(err), game_frame: state.game_frame, stack: stack };
    state.active_break = state.last_break;
    mmapi_log_info(MMAPI_DEBUG_MOD, "[break] " + __mmapi_debug_error_break_text(state.last_break) + " @ game_frame " + string(state.game_frame));
}

// -- state.json emit ---------------------------------------------------
// Each section is isolated: every watch and every aggregate field encodes
// through a guarded encoder, so a single bad value cannot blank the whole
// snapshot.

// The most characters a watch's encoding may hold. Every watch is encoded for
// each snapshot, and the cost of an encoding grows faster than its size, so one
// large struct in the watch list would stop the game. A watch whose encoding
// reaches the limit is written as a word in its place, whoever asked for it.
#macro MMAPI_DEBUG_WATCH_MAX 4000

// A watched value's encoding, or undefined when it reaches the limit. The
// bounded encoder stops at its budget, so finding out costs the budget and not
// the value.
function __mmapi_debug_watch_json(value) {
    var encoded = __mmapi_debug_json_preview(value, MMAPI_DEBUG_WATCH_MAX);
    if (string_length(encoded) > MMAPI_DEBUG_WATCH_MAX) { return undefined; }
    return encoded;
}

// A record's encoding with the named fields held to the watch limit. A call's
// arguments and result, and the value a breakpoint caught, are whatever the
// game handed over, and their record is written to every snapshot for as long
// as it stands. A named field whose encoding reaches the limit is written as a
// word in its place. A record that is not a struct is encoded as it is.
function __mmapi_debug_record_json(record, limited) {
    if (is_struct(record) == false) { return __mmapi_debug_safe_json(record); }
    try {
        var keys = struct_get_names(record);
        var out = "{";
        for (var i = 0; i < array_length(keys); i++) {
            var key = keys[i];
            var held = false;
            for (var l = 0; l < array_length(limited); l++) {
                if (limited[l] == key) { held = true; }
            }
            var encoded;
            if (held) {
                encoded = __mmapi_debug_watch_json(record[$ key]);
                if (encoded == undefined) { encoded = "\"<too-large>\""; }
            } else {
                encoded = __mmapi_debug_safe_json(record[$ key]);
            }
            if (i > 0) { out += ","; }
            out += __mmapi_debug_json_quote(key) + ":" + encoded;
        }
        return out + "}";
    } catch (err) {
        return "\"<error>\"";
    }
}

function __mmapi_debug_watches_json(state) {
    var paths = state.watch_paths;
    var count = array_length(paths);
    var out = "{";
    for (var i = 0; i < count; i++) {
        var path = string(paths[i]);
        var value = mmapi_debug_resolve(path);
        var encoded;
        if (mmapi_debug_is_unresolved(value)) {
            encoded = "\"<unresolved>\"";
        } else {
            encoded = __mmapi_debug_watch_json(value);
            if (encoded == undefined) { encoded = "\"<too-large>\""; }
        }
        if (i > 0) { out += ","; }
        out += __mmapi_debug_json_quote(path) + ":" + encoded;
    }
    return out + "}";
}

// The published callable catalog, carrying name, mod_name, description and args
// as plain values. The `fn` method is excluded: it serializes as
// <unserializable> and is not transportable anyway. Encoded through the guarded
// serializer, so a single odd arg descriptor can never blank the snapshot. The
// catalog carries every registered function, those of an excluded mod too,
// since exclusion covers the in-game listings alone.
//
// The catalog is most of an ordinary snapshot and changes only when a function
// is registered, so its text is kept and encoded again only after that. Of a
// record only its function and its arguments are replaced once it is
// registered, and the arguments only by ones the catalog prints the same,
// which is what makes this safe.
function __mmapi_debug_functions_json(state) {
    var cache = __mmapi_debug_emit_cache();
    if (cache.catalog_dirty) {
        var list = [];
        __mmapi_debug_functions_push(list, state.fns);
        var hidden = global[$ "__mmapi_debug_hidden"];
        if (hidden != undefined) { __mmapi_debug_functions_push(list, hidden.fns); }
        cache.catalog = __mmapi_debug_safe_json(list);
        cache.catalog_dirty = false;
    }
    return cache.catalog;
}

// What the snapshot work keeps between frames. It sits apart from the agent's
// state, so nothing that shows or encodes that state carries it. The catalog
// text names the functions of excluded mods too.
function __mmapi_debug_emit_cache() {
    if (global[$ "__mmapi_debug_emit"] == undefined) {
        global.__mmapi_debug_emit = { catalog: "", catalog_dirty: true, body_a: "", body_b: "" };
    }
    return global.__mmapi_debug_emit;
}

// While paused the snapshot is built on every frame, for a client that steps
// frame by frame and reads each one. Off the cadence it is written only when
// it changed, and the cadence write keeps the frame counter moving as the
// heartbeat, as it does while running.
function __mmapi_debug_emit_only_changes(paused, on_cadence) {
    return (paused == true) && (on_cadence == false);
}

function __mmapi_debug_functions_push(list, registry) {
    var names = struct_get_names(registry);
    var count = array_length(names);
    for (var i = 0; i < count; i++) {
        var name = names[i];
        var record = registry[$ name];
        if (is_struct(record) == false) { continue; }
        var description = record[$ "description"];
        if (description == undefined) { description = ""; }
        var args = record[$ "args"];
        if (is_array(args) == false) { args = []; }
        array_push(list, {
            name: name,
            mod_name: record[$ "mod_name"],
            description: description,
            args: args,
        });
    }
}

// The throwing half, wrapped by the guarded caller below: the state.json write.
function __mmapi_debug_write_state_raw(json) {
    save_text_file(__mmapi_debug_state_path(), json);
    return true;
}

function __mmapi_debug_emit_state(state, force, only_changes) {
    // `force` marks a durability flush of a freshly-bumped applied_rev, which
    // must persist even while the snapshot is off. A normal cadence emit
    // (force != true) goes out only while something asks for the snapshot.
    // Without the forced write, a command applied while the snapshot is off
    // would never flush applied_rev and would replay on restart, which can
    // become a crash loop.
    if (force != true && __mmapi_debug_emit_on(state) == false) { return; }

    // The snapshot in two parts around the frame counter, the one thing in it
    // that moves on every frame.
    var part_a = ",\"applied_rev\":" + string(state.applied_rev)
        + ",\"paused\":" + __mmapi_debug_bool_json(state.paused)
        + ",\"game_frame\":" + string(state.game_frame);
    var part_b = ",\"step_request\":" + __mmapi_debug_bool_json(state.step_request)
        + ",\"pause_status\":" + string(PAUSE_STATUS)
        + ",\"last_break\":" + __mmapi_debug_break_json(state.last_break)
        + ",\"active_break\":" + __mmapi_debug_break_json(state.active_break)
        + ",\"last_call\":" + __mmapi_debug_record_json(__mmapi_debug_last_call(state), ["args", "result"])
        + ",\"last_keys\":" + __mmapi_debug_safe_json(__mmapi_debug_last_keys(state))
        + ",\"breakpoints\":" + __mmapi_debug_safe_json(state.breakpoints)
        + ",\"hook_breakpoints\":" + __mmapi_debug_safe_json(state.hook_breakpoints)
        + ",\"break_on_error\":" + __mmapi_debug_bool_json(state.break_on_error == true)
        + ",\"caps\":" + __mmapi_debug_safe_json(state.caps)
        + ",\"functions\":" + __mmapi_debug_functions_json(state)
        + ",\"watches\":" + __mmapi_debug_watches_json(state)
        + "}";

    // only_changes asks for the file only when something besides the frame
    // counter differs from the snapshot written last. Every change goes out
    // on its own frame. A forced write goes out whatever changed.
    var cache = __mmapi_debug_emit_cache();
    if (only_changes == true && force != true && part_a == cache.body_a && part_b == cache.body_b) { return; }

    var frame = string(state.engine_frame);
    var json = "{" + "\"rev\":" + frame + part_a + ",\"engine_frame\":" + frame + part_b;

    try {
        __mmapi_debug_write_state_raw(json);
        cache.body_a = part_a;
        cache.body_b = part_b;
    } catch (err) {
        mmapi_warn_rate_limited("debug:state_write", MMAPI_DEBUG_MOD,
            "debug state.json write failed: " + string(err));
    }
}

// -- Rehydrate applied_rev across a restart ----------------------------
// The in-memory applied_rev resets to 0 each launch, but control.json persists
// on disk, so without this the agent re-runs the last command batch every
// launch and a command whose effect crashes becomes a crash loop. This restores
// the high-water applied_rev from the agent's own last-emitted state.json, so a
// command runs at most once across restarts. It is crash-safe because
// apply_commands force-emits the bumped rev the same frame it applies, so the
// rev on disk reflects the command even if a later frame dies. A genuinely new
// command always carries a higher rev, since the client bumps past applied_rev,
// so this never suppresses fresh work.
function __mmapi_debug_rehydrate(state) {
    var path = __mmapi_debug_state_path();
    if (file_exists(path) == false) { return; }
    var prev = try_read_json_file(path, undefined, false);
    if (is_struct(prev) == false) { return; }
    var prev_applied = prev[$ "applied_rev"];
    if (is_real(prev_applied) && prev_applied > state.applied_rev) {
        state.applied_rev = prev_applied;
        mmapi_log_info(MMAPI_DEBUG_MOD,
            "[init] rehydrated applied_rev=" + string(prev_applied) + " from prior session");
    }
}

// -- Capability probe --------------------------------------------------
// Run once at enable, recording what this engine build actually supports and
// surfacing it via state.json.caps.

// The identity probe, called through __mmapi_debug_invoke_raw to confirm
// dynamic invocation works at all on this engine.
function __mmapi_debug_probe_identity(value) {
    return value;
}

function __mmapi_debug_probe() {
    var state = __mmapi_debug_state();
    var caps = {
        global_accessor: false,
        struct_get: false,
        method_call: false,
    };
    try { caps.global_accessor = (global[$ "__mmapi_debug"] == state); } catch (err) {}
    try { caps.struct_get = is_real(struct_get(state, "engine_frame")); } catch (err) {}  // framework-reads-exempt: the probe measures whether the callee exists
    try {
        var probe = __mmapi_debug_invoke_raw(
            { callable: __mmapi_debug_probe_identity, args: [42] });
        caps.method_call = (probe == 42);
    } catch (err) {
        caps.method_call = false;
    }
    state.caps = caps;
}

// -- Hotkeys -----------------------------------------------------------
// Registered through the registry, installed only once the agent is enabled, so
// a disabled debugger never claims F9 or F10.

function __mmapi_debug_hotkey_toggle_pause() {
    var state = __mmapi_debug_state();
    // The keys stay registered when the agent is switched off, and do nothing.
    if (state.enabled != true) { return; }
    var word = "pause";
    if (state.paused) {
        __mmapi_debug_request_resume(state);
        word = "resume";
    } else {
        state.paused = true;
        state.step_request = false;
        state.resume_request = false;
    }
    mmapi_log_info(MMAPI_DEBUG_MOD, "[F9] " + word + " game_frame=" + string(state.game_frame));
}

function __mmapi_debug_hotkey_step() {
    var state = __mmapi_debug_state();
    if (state.enabled != true) { return; }
    if (state.paused) { __mmapi_debug_request_step(state); }
}

// -- Emit --------------------------------------------------------------
// Nothing in the game reads state.json, and each write is a file write made
// during a frame. So the snapshot is written only while something asks for it.
// The session's own switch starts from mmapi.json's debug_emit, which is off
// when the key is absent, and the console's mmapi emit flips it. A client asks by
// writing "emit": true into its control file, and its request ends when that
// file is gone. Either one is enough.

function __mmapi_debug_emit_on(state) {
    return state.emit == true || state.client_emit == true;
}

// The switch's starting value. It is read on the agent's first tick, where
// file IO is safe, and once per session.
function __mmapi_debug_read_emit_key(state) {
    try {
        var cfg = mmapi_config_load("mmapi");
        state.emit = (mmapi_config_get(cfg, "debug_emit", false) == true);
    } catch (err) {
        state.emit = false;
    }
}

function __mmapi_debug_install_hotkeys(state) {
    if (state.hotkeys_installed) { return; }
    state.hotkeys_installed = true;
    mmapi_hotkey_register(vk_f9, __mmapi_debug_hotkey_toggle_pause, { mod_name: "mmapi" });
    mmapi_hotkey_register(vk_f10, __mmapi_debug_hotkey_step, { mod_name: "mmapi" });
}

// Publishes the hook statistics under their watchable global. Building them
// walks every handler of every hook, so they are built again only when a
// registration or a handler failure has changed them since the last time. A
// poll that finds nothing new costs one comparison. The global is also built
// again when something has cleared it. The first publish is on the agent's
// first tick, and it also makes sure the error counts exist, so a client that
// watches them reads zeros before the first error and not a missing path.
function __mmapi_debug_publish_stats(state) {
    var rev = __mmapi_hook_stats_revision();
    if (state.stats_rev == rev && global[$ "__mmapi_debug_stats"] != undefined) { return; }
    global.__mmapi_debug_stats = mmapi_hook_stats();
    state.stats_rev = rev;
    __mmapi_errors();
}

// -- The per-frame tick ------------------------------------------------
// Runs from Game begin_step via the install drain, which calls it with no
// arguments and contains any throw. Its position lets it both freeze the coming
// frame and always run to un-freeze it.

function mmapi_debug_tick() {
    var state = __mmapi_debug_state();
    if (__mmapi_debug_is_enabled(state) == false) { return; }

    state.engine_frame += 1;
    state.entry_paused = state.paused;

    if (state.probed == false) {
        state.probed = true;
        __mmapi_debug_rehydrate(state);   // applied_rev before the first poll, so nothing replays across restarts
        __mmapi_debug_probe();
        __mmapi_debug_install_hotkeys(state);
        __mmapi_debug_publish_stats(state);
        __mmapi_debug_read_emit_key(state);
        mmapi_log_info(MMAPI_DEBUG_MOD,
            "MMAPI debug agent enabled. F9 pause/resume, F10 step. "
            + "Files under " + __mmapi_debug_dir());
        if (state.emit == false) {
            mmapi_log_info(MMAPI_DEBUG_MOD,
                "Emit is off, so no state.json snapshot is written. Set \"debug_emit\": true in mmapi.json for every session, "
                + "type mmapi emit on in the console for this one, or have a client write \"emit\": true in control.json.");
        }
    }

    // A resume asked for since the last pass is made first, so a command the
    // client's file carries this frame comes after it.
    __mmapi_debug_take_resume_request(state);

    // control.json carries the watch list and the command channel. Polled
    // before the pause drive, so a pause, resume, step, set or call command
    // takes effect this same frame; every frame while paused, every
    // control_every frames otherwise.
    state.control_count += 1;
    var poll = state.paused;
    if (state.control_count >= state.control_every) {
        state.control_count = 0;
        poll = true;
    }
    if (poll) {
        // The file comes from outside and can hold anything. A throw in the
        // poll would end the pass ahead of the pause drive, so it is contained.
        try {
            __mmapi_debug_poll_control(state);
        } catch (err) {
            mmapi_warn_rate_limited("debug:poll", MMAPI_DEBUG_MOD, "[cmd] the control file could not be taken: " + string(err));
        }
        // A function a client's command called can switch the agent off. The
        // rest of the pass would pause or hold a game that nothing could
        // resume, so the pass lets go and ends here. The batch is still owed
        // its write, which makes its revision last across a restart and
        // carries its answers.
        if (state.enabled != true) {
            __mmapi_debug_let_go(state);
            if (state.force_emit) {
                state.force_emit = false;
                __mmapi_debug_emit_state(state, true, false);
            }
            return;
        }
        // The stats snapshot under its watchable global, so hook wiring stays
        // observable live. It is built again only when it changed.
        __mmapi_debug_publish_stats(state);
    }

    // Conditional breakpoints before the pause drive. A resume made in this
    // pass lets its frame run first.
    __mmapi_debug_check_breakpoints(state);

    // Drive the pause. game_frame advances only on frames whose logic runs.
    if (state.paused) {
        if (state.step_request) {
            PAUSE_STATUS = remove_flag(PAUSE_STATUS, PauseStatus.WINDOW);   // release exactly one frame
            state.step_request = false;
            state.game_frame += 1;
            __mmapi_debug_drop_spent_once(state);
            state.each_seen = {};
            state.active_break = undefined;   // stepped past it; a still-holding level bp re-fires next frame
            state.frame_held = false;
        } else {
            PAUSE_STATUS = set_flag(PAUSE_STATUS, PauseStatus.WINDOW);      // hold, so logic stays frozen
            state.frame_held = true;
        }
    } else {
        state.game_frame += 1;
        state.frame_held = false;
    }

    // Snapshot every emit_every frames, and on every frame while paused, when
    // it is written only if it changed.
    var should_emit = state.paused;
    var on_cadence = false;
    state.emit_count += 1;
    if (state.emit_count >= state.emit_every) {
        state.emit_count = 0;
        should_emit = true;
        on_cadence = true;
    }
    // A command batch that applied this frame flushes now rather than on the
    // next cadence tick, so the bumped applied_rev is durable before a command
    // whose effect crashes a later frame can take the game down. The durability
    // flush passes force=true and ignores the emit switch. A normal cadence
    // emit honors it.
    var force = state.force_emit;
    state.force_emit = false;
    if (force) {
        __mmapi_debug_emit_state(state, true, false);
    } else if (should_emit) {
        __mmapi_debug_emit_state(state, false, __mmapi_debug_emit_only_changes(state.paused, on_cadence));
    }
}

__mmapi_register_as(mmapi_debug_tick, "mmapi");
