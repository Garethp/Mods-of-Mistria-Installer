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

// mmapi.gml. Mods of Mistria API: mod identity, lifecycle, logging, config.
//
// Compat dialect (.gml). There are no closures, and all top-level functions
// are hoisted and global, so entry points are callable from any mod regardless
// of load order. Three engine constraints shape the code throughout:
//   * A dot read of a field that is not there throws. Lazily-created globals
//     are read with the [$ ] accessor (global[$ "x"] == undefined).
//   * `mod` is a reserved keyword (modulo), so mod identifiers are `mod_name`.
//   * CONFIG_DIRECTORY is the only location GML can write to. All mod data
//     lives under it.

enum MmapiLogLevel {
    Trace,
    Debug,
    Info,
    Warn,
    Error,
}

// -- Mod identity ------------------------------------------------------
// Attribution is temporal: registration functions read the current mod at call
// time. mmapi_mod_declare is called at a mod's top-level boot.
// mmapi_run_installs sets and restores the current mod around each installer,
// so registrations made inside installers attribute correctly.

function mmapi_mod_declare(mod_name, version) {
    if (global[$ "__mmapi_mods"] == undefined) { global.__mmapi_mods = {}; }
    global.__mmapi_mods[$ mod_name] = { mod_name: mod_name, version: version };
    global.__mmapi_current_mod = mod_name;
    __mmapi_note_mod_folder(mod_name, __mmapi_caller_folder());
}

function mmapi_current_mod() {
    var current = global[$ "__mmapi_current_mod"];
    if (current == undefined) { return "unknown"; }
    return current;
}

// -- Call stack frames -------------------------------------------------
// The engine gives a call stack as texts, the innermost call first. A script
// frame reads "<file path>:<line>", and a native that called back into script
// reads "<callback 0x...>". A framework or mod script sits under
// "assets/gml/scripts/<folder>/", so the folder in a frame's path says whose
// code the frame is.

// One stack entry in parts, { path, line, area, folder }, or undefined for a
// callback and for a text with no line number. `area` is "scripts", "objects",
// or "other". `folder` is the first folder under the scripts tree, and "" for
// a script at its root.
function __mmapi_stack_frame(text) {
    text = string(text);
    if (string_pos("<callback", text) == 1) { return undefined; }
    var length = string_length(text);
    var cut = 0;
    for (var i = length; i >= 1; i--) {
        if (string_char_at(text, i) == ":") {
            cut = i;
            break;
        }
    }
    if (cut <= 1 || cut == length) { return undefined; }
    var line = 0;
    for (var d = cut + 1; d <= length; d++) {
        var digit = string_pos(string_char_at(text, d), "0123456789");
        if (digit == 0) { return undefined; }
        line = line * 10 + (digit - 1);
    }
    var path = string_copy(text, 1, cut - 1);
    var frame = { path: path, line: line, area: "other", folder: undefined };
    var scripts = "assets/gml/scripts/";
    if (string_pos(scripts, path) == 1) {
        frame.area = "scripts";
        var rest = string_copy(path, string_length(scripts) + 1, string_length(path) - string_length(scripts));
        var slash = string_pos("/", rest);
        frame.folder = "";
        if (slash > 0) { frame.folder = string_copy(rest, 1, slash - 1); }
    } else if (string_pos("assets/gml/objects/", path) == 1) {
        frame.area = "objects";
    }
    return frame;
}

// The file's name in a path, which is what stands after the last slash.
function __mmapi_stack_file_name(path) {
    path = string(path);
    for (var i = string_length(path); i >= 1; i--) {
        if (string_char_at(path, i) == "/") { return string_copy(path, i + 1, string_length(path) - i); }
    }
    return path;
}

// The script folder of the code that called into the framework, read from a
// stack. It is the folder of the first script frame outside the framework's
// own, and undefined when that frame is not in a folder under the scripts tree.
function __mmapi_stack_caller_folder(stack) {
    if (is_array(stack) == false) { return undefined; }
    for (var i = 0; i < array_length(stack); i++) {
        var frame = __mmapi_stack_frame(stack[i]);
        if (frame == undefined) { continue; }
        if (frame.area != "scripts" || frame.folder == "") { return undefined; }
        if (frame.folder == "mmapi") { continue; }
        return frame.folder;
    }
    return undefined;
}

// The script folder of whoever called the framework function this is called
// from, or undefined when it cannot be read.
function __mmapi_caller_folder() {
    var folder = undefined;
    try {
        folder = __mmapi_stack_caller_folder(debug_get_callstack());
    } catch (err) {
        folder = undefined;
    }
    return folder;
}

// The mod whose code called the framework function this is called from. It is
// the mod that declared from the caller's script folder, and the current mod
// when the caller's folder cannot be read or declared nothing.
function __mmapi_caller_mod() {
    var folder = __mmapi_caller_folder();
    var names = global[$ "__mmapi_folder_mods"];
    if (folder != undefined && names != undefined && names[$ folder] != undefined) { return names[$ folder]; }
    return mmapi_current_mod();
}

// A script folder and the name of the mod that declared from it. A folder can
// hold more than one declared name, and the first is kept.
function __mmapi_note_mod_folder(mod_name, folder) {
    if (folder == undefined) { return; }
    if (global[$ "__mmapi_folder_mods"] == undefined) { global.__mmapi_folder_mods = {}; }
    var names = global.__mmapi_folder_mods;
    if (names[$ folder] == undefined) { names[$ folder] = mod_name; }
}

// Whether a script folder holds a mod's code, by the list the installer wrote.
// false when no list is installed.
function __mmapi_is_mod_folder(folder) {
    var known = global[$ "__mmapi_mod_folder_set"];
    if (known == undefined) {
        // The list comes from a file of its own, which may not have run when
        // the first stack is read. The set is kept only once the list is there.
        var list = global[$ "__mmapi_mod_folders"];
        if (is_array(list) == false) { return false; }
        known = {};
        for (var i = 0; i < array_length(list); i++) { known[$ string(list[i])] = true; }
        global.__mmapi_mod_folder_set = known;
    }
    return known[$ folder] == true;
}

// Whose code a frame is. "mmapi" is the framework and "game" is the game's own
// scripts and objects. A mod reads as the name it declared, or as its script
// folder when it never declared. "unknown" is a path outside the game's tree.
function __mmapi_stack_owner(frame) {
    if (frame.area == "objects") { return "game"; }
    if (frame.area != "scripts") { return "unknown"; }
    if (frame.folder == "mmapi") { return "mmapi"; }
    if (frame.folder == "") { return "game"; }
    var names = global[$ "__mmapi_folder_mods"];
    if (names != undefined && names[$ frame.folder] != undefined) { return names[$ frame.folder]; }
    if (__mmapi_is_mod_folder(frame.folder)) { return frame.folder; }
    return "game";
}

// -- Lifecycle ---------------------------------------------------------
// Mods queue installers, and the Game begin_step seam drains the queue every
// frame. Installers must be idempotent, guarded with a marker on whatever they
// wrap. The queue is never cleared, so wrappers re-apply to instances rebuilt
// mid-game (e.g. clock on a new day) at about zero cost once installed.

function mmapi_register(install_fn) {
    __mmapi_register_as(install_fn, mmapi_current_mod());
}

// Queue an installer with explicit attribution. mmapi's own modules
// self-register through this, so they never read or disturb the current-mod
// global at file scope.
function __mmapi_register_as(install_fn, mod_name) {
    if (global[$ "__mmapi_installs"] == undefined) { global.__mmapi_installs = []; }
    array_push(global.__mmapi_installs, { fn: install_fn, mod_name: mod_name });
}

function mmapi_run_installs() {
    // The drain runs from the Game begin_step seam, inside a frame, where file
    // IO is safe. Top-level boot code (mod declare and registration) runs
    // before the first drain, and file IO there throws in-engine, so IO is
    // marked ready here. The log file sink defers every flush until this first
    // drain and buffers lines in memory; the buffer keeps every session line,
    // so nothing is lost. Config and modsave use the same lazy-IO discipline.
    if (global[$ "__mmapi_io_ready"] != true) {
        // The opening line goes in before IO is marked ready, so it is put
        // first in the buffer before the first write.
        __mmapi_log_banner();
        global.__mmapi_io_ready = true;
        __mmapi_log_flush_all_pending();
    }

    var installs = global[$ "__mmapi_installs"];
    if (installs == undefined) { return; }
    var count = array_length(installs);
    for (var i = 0; i < count; i++) {
        var record = installs[i];
        var previous_mod = global[$ "__mmapi_current_mod"];
        global.__mmapi_current_mod = record.mod_name;
        try {
            if (__mmapi_error_traced()) { method_call(__mmapi_traced_fn0, [record]); } else { record.fn(); }
        } catch (err) {
            __mmapi_failure("installer",
                "install:" + record.mod_name,
                record.mod_name,
                "mmapi installer from " + record.mod_name + " failed: " + string(err));
            __mmapi_debug_error_hit("installer", record.mod_name, undefined, err);
        }
        global.__mmapi_current_mod = previous_mod;
    }
}

// -- Calling into mod code ---------------------------------------------
// Every call into mod-supplied code sits in a plain try/catch at the call
// site, containing the failure per kind. A throwing handler is isolated. The
// chain continues, and the error is counted against the mod that raised it.

// A traced call. While the debug agent's break on an error is on, the
// framework calls a mod's code through method_call, which is a native. An
// error that crosses a native call arrives with the engine's backtrace in its
// text, and an error from a direct call is the message alone. The backtrace is
// what lets the break show where in the mod the error was thrown. The call
// costs one array and one more call, so it is made only while the switch is on.
//
// The peek reads only an agent state that already exists, with a gate that is
// already resolved. It creates nothing and reads no config, which keeps boot
// memory-only.
function __mmapi_error_traced() {
    var state = global[$ "__mmapi_debug"];
    if (state == undefined) { return false; }
    return state.enabled == true && state.break_on_error == true;
}

// What the native runs for a traced call. method_call gives an unbound
// function its caller's self, where a call written as record.fn() gives it the
// record. So the native runs one of these, and the call inside is written the
// plain way. A mod's function then has the same self with the switch on as it
// has with it off. There is one for each shape of call the framework makes.
function __mmapi_traced_fn0(record) { return record.fn(); }
function __mmapi_traced_fn1(record, a) { return record.fn(a); }
function __mmapi_traced_fn2(record, a, b) { return record.fn(a, b); }
function __mmapi_traced_callback(entry) { return entry.callback(); }
function __mmapi_traced_save_fn(entry) { return entry.save_fn(); }
function __mmapi_traced_load_fn(entry, data) { return entry.load_fn(data); }

// -- Rate-limited warnings and errors ----------------------------------
// The first occurrence per key logs immediately, then one log every 60th
// occurrence. Each form returns the occurrence count for the key. The error
// form is for a mod's code that threw when the framework called it, which
// covers a hook handler, an installer, a hotkey callback, a modsave function,
// and a console command. The warning form is for everything else that
// repeats.

function mmapi_warn_rate_limited(key, mod_name, msg) {
    if (global[$ "__mmapi_warn_counts"] == undefined) { global.__mmapi_warn_counts = {}; }
    var counts = global.__mmapi_warn_counts;
    var count = counts[$ key];
    if (count == undefined) { count = 0; }
    count += 1;
    counts[$ key] = count;
    if ((count - 1) % 60 == 0) {
        mmapi_log_warn(mod_name, msg);
    }
    return count;
}

function mmapi_error_rate_limited(key, mod_name, msg) {
    if (global[$ "__mmapi_warn_counts"] == undefined) { global.__mmapi_warn_counts = {}; }
    var counts = global.__mmapi_warn_counts;
    var count = counts[$ key];
    if (count == undefined) { count = 0; }
    count += 1;
    counts[$ key] = count;
    if ((count - 1) % 60 == 0) {
        mmapi_log_error(mod_name, msg);
    }
    return count;
}

// Every time a mod's code throws inside a call the framework made, it is
// counted here, in one struct that the debug bar, the console's `mmapi errors`,
// and an outside debugger all read:
//   { total, kinds: { <kind>: n }, mods: { <mod>: { total, <kind>: n } }, path_calls }
// The log line above is rate-limited and these counts are not, so they are
// exact. The kinds are hook, installer, hotkey, save, command, and call, where
// call is a function run through the debug agent. `mods` is keyed by the mod
// whose code threw. A call the agent made by path has no owner, so it is
// counted in `path_calls` and under no mod.
function __mmapi_failure_kinds() {
    return ["hook", "installer", "hotkey", "save", "command", "call"];
}

function __mmapi_errors() {
    if (global[$ "__mmapi_errors"] == undefined) {
        global.__mmapi_errors = { total: 0, kinds: {}, mods: {}, path_calls: 0 };
    }
    return global.__mmapi_errors;
}

// The counts by kind alone.
function __mmapi_failure_counts() {
    return __mmapi_errors().kinds;
}

// One failure of a kind, by the mod whose code threw. A mod of undefined is a
// call made by path.
function __mmapi_failure_count(kind, mod_name) {
    var tally = __mmapi_errors();
    tally.total += 1;
    var of_kind = tally.kinds[$ kind];
    if (of_kind == undefined) { of_kind = 0; }
    tally.kinds[$ kind] = of_kind + 1;
    if (mod_name == undefined) {
        tally.path_calls += 1;
        return;
    }
    var entry = tally.mods[$ mod_name];
    if (entry == undefined) {
        entry = { total: 0 };
        tally.mods[$ mod_name] = entry;
    }
    entry.total += 1;
    var of_mod = entry[$ kind];
    if (of_mod == undefined) { of_mod = 0; }
    entry[$ kind] = of_mod + 1;
}

// Counts one failure and logs it as a rate-limited error.
function __mmapi_failure(kind, key, mod_name, msg) {
    __mmapi_failure_count(kind, mod_name);
    return mmapi_error_rate_limited(key, mod_name, msg);
}

// -- Logging -----------------------------------------------------------
// Levels Trace to Error, with Trace file-only by policy. The console sink is
// show_debug_message coloured via the runner's text_color_logging, falling back
// to a plain line. The file sink is a per-mod in-memory buffer, flushed as one
// save_text_file of the accumulated session log every 20 buffered lines, or
// immediately at level >= Warn.
//
// [PROBE] lines flush immediately while the debug agent is enabled: probe
// consumers tail the file, so capture must not depend on where a probe lands
// in a 20-line batch. Each flush rewrites the whole session file, so per-line
// flushing hitches frames harder as the session grows.
//
// A [break] line flushes immediately too, under the same condition. A break
// pauses the game, and that is the moment its line is looked for. A break is
// paced by a resume or a step, so these flushes are few.

function mmapi_log_set_level(level) {
    global.__mmapi_log_level = level;
}

function mmapi_log_set_sinks(console_on, file_on) {
    global.__mmapi_log_console = console_on;
    global.__mmapi_log_file = file_on;
}

// Map a config "log_level" string onto the enum (default Info).
function mmapi_log_level_from_string(text) {
    switch (string_lower(string(text))) {
        case "trace":   return MmapiLogLevel.Trace;
        case "debug":   return MmapiLogLevel.Debug;
        case "warn":    return MmapiLogLevel.Warn;
        case "warning": return MmapiLogLevel.Warn;
        case "error":   return MmapiLogLevel.Error;
        default:        return MmapiLogLevel.Info;
    }
}

// Lazy and cached. An explicit mmapi_log_set_level() override wins, otherwise
// the "log_level" key is read from the mmapi config once IO is ready.
// Boot-time file IO throws, so until then this reports Info without caching and
// the real verdict is read once gameplay-time IO is live. Trace is the verbose
// tier, carrying probes and noisy diagnostics; the default Info keeps a normal
// build quiet.
function mmapi_log_get_level() {
    var level = global[$ "__mmapi_log_level"];
    if (level != undefined) { return level; }
    if (mmapi_io_is_ready() == false) { return MmapiLogLevel.Info; }
    var resolved = MmapiLogLevel.Info;
    try {
        var cfg = mmapi_config_load("mmapi");
        resolved = mmapi_log_level_from_string(mmapi_config_get(cfg, "log_level", "info"));
    } catch (err) {}
    global.__mmapi_log_level = resolved;
    return resolved;
}

function mmapi_log_console_on() {
    var console_on = global[$ "__mmapi_log_console"];
    if (console_on == undefined) { return true; }
    return console_on;
}

function mmapi_log_file_on() {
    // File sink on by default: console output is unattached for a windowed
    // launch, so the file is the reliable log view on this engine.
    var file_on = global[$ "__mmapi_log_file"];
    if (file_on == undefined) { return true; }
    return file_on;
}

function mmapi_log_level_tag(level) {
    switch (level) {
        case MmapiLogLevel.Trace: return "TRACE";
        case MmapiLogLevel.Debug: return "DEBUG";
        case MmapiLogLevel.Info:  return "INFO ";
        case MmapiLogLevel.Warn:  return "WARN ";
        default:                  return "ERROR";
    }
}

// MmapiLogLevel -> the game's LogLevel enum, so text_color_logging colors
// these lines exactly like the game's own Logger.
function mmapi_log_game_level(level) {
    switch (level) {
        case MmapiLogLevel.Trace: return LogLevel.Trace;
        case MmapiLogLevel.Warn:  return LogLevel.Warn;
        case MmapiLogLevel.Error: return LogLevel.Error;
        default:                  return LogLevel.Info; // Debug + Info
    }
}

// Per-mod log buffer { lines, text, pending }. `lines` keeps every session line
// and is the testability seam. `text` is the pre-joined session log, so a flush
// is a single save_text_file. `pending` counts lines since the last flush.
function __mmapi_log_buffer(mod_name) {
    if (global[$ "__mmapi_log_buffers"] == undefined) { global.__mmapi_log_buffers = {}; }
    var buffers = global.__mmapi_log_buffers;
    var buffer = buffers[$ mod_name];
    if (buffer == undefined) {
        buffer = { lines: [], text: "", pending: 0 };
        buffers[$ mod_name] = buffer;
    }
    return buffer;
}

// Testability seam: every line buffered for a mod this session, flushed or not.
function mmapi_log_buffer_lines(mod_name) {
    return __mmapi_log_buffer(mod_name).lines;
}

// Write the accumulated session log to <mod-data>/logs/<mod>.log. Failures are
// swallowed: a bad path must not take down the mod, and the console sink still
// carries the messages.
function mmapi_log_flush(mod_name) {
    var buffer = __mmapi_log_buffer(mod_name);
    buffer.pending = 0;
    try {
        var dir = mmapi_mod_data_dir(mod_name) + "/logs";
        if (directory_exists(dir) == false) { directory_create(dir); }
        save_text_file(dir + "/" + mod_name + ".log", buffer.text);
    } catch (err) {
    }
}

// True once the first begin_step install drain has run (mmapi_run_installs).
// Before that it is still top-level boot, where file IO throws in-engine, so
// the log file sink defers flushing and lines buffer in memory.
function mmapi_io_is_ready() {
    return global[$ "__mmapi_io_ready"] == true;
}

// Flush every mod's pending buffer once, when IO first becomes ready, so the
// boot-time lines that could not be written safely land on the first frame.
function __mmapi_log_flush_all_pending() {
    var buffers = global[$ "__mmapi_log_buffers"];
    if (buffers == undefined) { return; }
    var names = struct_get_names(buffers);
    for (var i = 0; i < array_length(names); i++) {
        var buffer = buffers[$ names[i]];
        if (buffer != undefined && buffer.pending > 0) {
            mmapi_log_flush(names[i]);
        }
    }
}

// True when the debug agent is enabled and the line is a probe or a break, so
// the file sink flushes it immediately. The guarded-global read keeps this
// safe when mmapi_debug is absent, e.g. unit tests or a bare engine. `enabled`
// only turns true once the agent's lazy config gate has run, so plain boot
// keeps the batched policy.
function __mmapi_log_flush_now(line) {
    var debug_state = global[$ "__mmapi_debug"];
    if (debug_state == undefined) { return false; }
    if (debug_state[$ "enabled"] != true) { return false; }
    return string_pos("[PROBE] ", line) > 0 || string_pos("[break] ", line) > 0;
}

function __mmapi_log_buffer_append(mod_name, line, level) {
    var buffer = __mmapi_log_buffer(mod_name);
    array_push(buffer.lines, line);
    buffer.text += line + "\n";
    buffer.pending += 1;
    // Defer all file IO until boot is over, at the first install drain:
    // boot-time file IO throws in-engine, so lines keep buffering and the first
    // frame flushes them. After boot the usual policy applies: flush at Warn+
    // or every 20, or immediately for a probe or break line while the agent is on.
    if (mmapi_io_is_ready() == false) {
        return;
    }
    if (level >= MmapiLogLevel.Warn || buffer.pending >= 20
            || __mmapi_log_flush_now(line)) {
        mmapi_log_flush(mod_name);
    }
}

function mmapi_log(level, mod_name, msg) {
    if (level < mmapi_log_get_level()) {
        return;
    }
    var line = "[" + mmapi_log_level_tag(level) + "] " + string(msg);

    if (level != MmapiLogLevel.Trace && mmapi_log_console_on()) {
        // A text_color_logging failure falls back to the plain line below.
        try {
            show_debug_message(
                text_color_logging(mmapi_log_game_level(level))
                + " [" + string(mod_name) + "] " + string(msg));
        } catch (err) {
            show_debug_message("[" + string(mod_name) + "] " + line);
        }
    }

    if (mmapi_log_file_on()) {
        try {
            __mmapi_log_buffer_append(mod_name, line, level);
        } catch (err) {
        }
    }
}

function mmapi_log_trace(mod_name, msg) { mmapi_log(MmapiLogLevel.Trace, mod_name, msg); }
function mmapi_log_debug(mod_name, msg) { mmapi_log(MmapiLogLevel.Debug, mod_name, msg); }
function mmapi_log_info(mod_name, msg)  { mmapi_log(MmapiLogLevel.Info,  mod_name, msg); }
function mmapi_log_warn(mod_name, msg)  { mmapi_log(MmapiLogLevel.Warn,  mod_name, msg); }
function mmapi_log_error(mod_name, msg) { mmapi_log(MmapiLogLevel.Error, mod_name, msg); }

// -- Config and mod-data directories -----------------------------------
// CONFIG_DIRECTORY (= game_save_id, the game's writable save and config dir) is
// the only location GML can write to. A write to a bare relative path, or to
// an absolute path elsewhere, returns without an error and writes nothing, and
// GML exposes no working_directory. So mod data sits beside the game's own
// saves and settings.

function mmapi_mod_data_dir(mod_name) {
    return CONFIG_DIRECTORY + "/mod_data/" + mod_name;
}

function mmapi_config_dir(mod_name) {
    var dir = mmapi_mod_data_dir(mod_name);
    try {
        if (directory_exists(dir) == false) {
            directory_create(dir);
        }
    } catch (err) {}
    return dir;
}

function mmapi_config_path(mod_name) {
    return mmapi_config_dir(mod_name) + "/" + mod_name + ".json";
}

// -- Last-good copies --------------------------------------------------
// save_json_file is single-shot: a crash partway through leaves a truncated
// file, try_read_json_file then yields undefined, and the caller silently falls
// back to "no data", so a mod's per-save state resets with nothing said. These
// two make that recoverable.
//
// Both use only calls that work inside the save and load events, a read
// inside the save event included.

// Copy `path`'s current contents to `<path>.bak`, before the caller overwrites
// it. The ordering is the design. The copy is made from the old contents, so a
// failed primary write leaves the previous state in .bak. A failed .bak write
// is caught here and logged, and the caller's primary write still goes ahead,
// so a backup failure can never cost the real save.
function __mmapi_backup_last_good(mod_name, path) {
    try {
        if (file_exists(path) == false) { return; }
        var old_data = try_read_json_file(path, undefined, false);
        // The primary is already corrupt, so a copy of it would overwrite the
        // last good .bak there is with garbage.
        if (old_data == undefined) { return; }
        save_json_file(path + ".bak", old_data);
    } catch (err) {
        mmapi_warn_rate_limited(
            "backup:" + string(path), mod_name,
            "mmapi: could not write a last-good copy of " + string(path) + ": "
            + string(err) + ". The primary write is unaffected");
    }
}

// The load-side half, consulted only when the primary exists and does not
// parse. Without it that case loses the data in silence, since the caller has
// nothing else to return.
//
// Not consulted when the primary is merely absent: that is a fresh save, whose
// contract is that load_fn receives undefined. Resurrecting a stale .bak there
// would hand a mod another save's state.
function __mmapi_recover_last_good(mod_name, path) {
    try {
        var backup = string(path) + ".bak";
        if (file_exists(backup) == false) { return undefined; }
        var data = try_read_json_file(backup, undefined, false);
        if (data == undefined) {
            mmapi_log_warn(mod_name, "mmapi: " + string(path) + " did not parse, and "
                + "neither did " + backup + " - this data is lost");
            return undefined;
        }
        mmapi_log_warn(mod_name, "mmapi: " + string(path) + " did not parse; recovered "
            + "the last-good copy from " + backup);
        return data;
    } catch (err) {
        return undefined;
    }
}

// Load a mod's config as a struct. Returns {} if the file is missing or
// unparseable.
function mmapi_config_load(mod_name) {
    var path = mmapi_config_path(mod_name);
    if (file_exists(path)) {
        var data = try_read_json_file(path, undefined, false);
        if (data != undefined) {
            return data;
        }
        // The primary is corrupt. Try the last-good copy before giving up.
        var recovered = __mmapi_recover_last_good(mod_name, path);
        if (recovered != undefined) {
            return recovered;
        }
        mmapi_log_warn(mod_name, "config exists but failed to parse: " + path);
    }
    return {};
}

function mmapi_config_save(mod_name, cfg) {
    try {
        mmapi_config_dir(mod_name);
        var path = mmapi_config_path(mod_name);
        // Last-good copy first, from the old contents. See
        // __mmapi_backup_last_good for why the ordering is the design.
        __mmapi_backup_last_good(mod_name, path);
        save_json_file(path, cfg);
    } catch (err) {
        mmapi_log_warn(mod_name, "config save failed: " + mmapi_config_path(mod_name));
    }
}

// Typed get with default (returns default if key absent).
function mmapi_config_get(cfg, key, default_value) {
    if (cfg == undefined) { return default_value; }
    var value = cfg[$ key];
    if (value == undefined) { return default_value; }
    return value;
}

// Typed get with default and inclusive [lo, hi] range guard.
function mmapi_config_get_range(cfg, key, default_value, lo, hi) {
    var value = mmapi_config_get(cfg, key, default_value);
    if (value < lo || value > hi) { return default_value; }
    return value;
}

// -- Standard config-load kit ------------------------------------------
// The one way to load a mod config, so no mod re-implements the version gate,
// the materialise-on-load write, or the value validators. A mod's
// <mod>_config_ensure_loaded reads:
//
//     var src = mmapi_config_read_valid("<mod>", <MOD>_CONFIG_VERSION);   // {} if missing/invalid
//     var cfg = {
//         some_flag: mmapi_config_bool(src, "some_flag", DEFAULT_FLAG),
//         some_num:  mmapi_config_number(src, "some_num", DEFAULT_NUM, LO, HI),
//         // mod-specific validators (allow-lists, arrays) stay explicit here
//     };
//     mmapi_config_write("<mod>", <MOD>_CONFIG_VERSION, cfg);            // stamps version + materialises
//     state.config = cfg;

// True when `loaded` carries __config_version == version. A JSON number reads
// back as int64 when it is whole and as number when it has a fraction part or
// was written with one, so both types are accepted.
function mmapi_config_version_ok(loaded, version) {
    if (!is_struct(loaded)) { return false; }
    var v = loaded[$ "__config_version"];
    if (typeof(v) != "int64" && typeof(v) != "number") { return false; }
    return v == version;
}

// Read a mod's config file, returning it only when its __config_version
// matches, else {} so every key falls back to its default. A missing or
// unparseable file also yields {}.
function mmapi_config_read_valid(mod_name, version) {
    var loaded = mmapi_config_load(mod_name);   // {} if missing/unparseable
    if (mmapi_config_version_ok(loaded, version)) { return loaded; }
    return {};
}

// Stamp __config_version onto the built config and write it back, so the
// on-disk file always exists and carries every key for the user to edit.
function mmapi_config_write(mod_name, version, cfg) {
    cfg.__config_version = version;
    mmapi_config_save(mod_name, cfg);
}

// Read a struct member as a bool, defaulting when the container or key is
// missing or the value is not a bool.
function mmapi_config_bool(container, key, dflt) {
    if (!is_struct(container)) { return dflt; }
    var v = container[$ key];
    if (typeof(v) == "bool") { return v; }
    return dflt;
}

// Read a struct member as a number in [lo, hi], else the default. A JSON number
// reads back as int64 when it is whole and as number otherwise, so both types
// are accepted and normalized through real().
function mmapi_config_number(container, key, dflt, lo, hi) {
    if (!is_struct(container)) { return dflt; }
    var v = container[$ key];
    if ((typeof(v) == "number" || typeof(v) == "int64") && v >= lo && v <= hi) { return real(v); }
    return dflt;
}

// -- Boot banner -------------------------------------------------------
// The framework's opening line, with the installer release that built the
// archive when the archive carries one. The file that holds the release may run
// after this one, so the line is written at the first install drain, when every
// file has run. It is then moved ahead of anything the framework logged during
// boot, so it is the first line of the file.
function __mmapi_log_banner_text() {
    var version = global[$ "__mmapi_installer_version"];
    if (version == undefined) { return "MMAPI starting."; }
    return "MMAPI v" + string(version) + " starting.";
}

function __mmapi_log_banner() {
    if (global[$ "__mmapi_banner_logged"] == true) { return; }
    global.__mmapi_banner_logged = true;
    var buffer = __mmapi_log_buffer("mmapi");
    var before = array_length(buffer.lines);
    // A mod may have set a level above Info at top level, which would drop the
    // line. The level is put to Info for this one line and then put back.
    var level = global[$ "__mmapi_log_level"];
    global.__mmapi_log_level = MmapiLogLevel.Info;
    mmapi_log_info("mmapi", __mmapi_log_banner_text());
    global.__mmapi_log_level = level;
    // Nothing to move when the buffer was empty, or when the line was not
    // buffered because the file sink is off.
    if (before == 0 || array_length(buffer.lines) <= before) { return; }
    var line = buffer.lines[before];
    array_delete(buffer.lines, before, 1);
    array_insert(buffer.lines, 0, line);
    buffer.text = line + "\n" + string_copy(buffer.text, 1, string_length(buffer.text) - string_length(line) - 1);
}
