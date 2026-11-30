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

// mmapi_modsave.gml. Per-save mod data: each registered mod hands over a
// struct payload, which lands in a JSON sidecar keyed by the save prefix. The
// prefix is read off the save path.
// Example: ".../saves/game-abc123-01.sav" -> prefix "abc123"
//
// This module uses the framework the same way a mod would. At file scope it
// registers two ordinary event handlers on the hook engine, "save.game_saving"
// and "save.game_loaded", which the save seams emit. The work lives in
// mmapi_modsave_run_save and mmapi_modsave_run_load, which tests call directly.

function mmapi_modsave_register(mod_name, save_fn, load_fn) {
    if (global[$ "__mmapi_modsave"] == undefined) { global.__mmapi_modsave = []; }
    array_push(global.__mmapi_modsave, { mod_name: mod_name, save_fn: save_fn, load_fn: load_fn });
}

// "game-<prefix>-..." -> the prefix. "" when the path carries no game ident.
function mmapi_modsave_prefix(save_path) {
    var path = string(save_path);
    var marker = "game-";
    var marker_pos = string_pos(marker, path);
    if (marker_pos == 0) { return ""; }
    var start = marker_pos + string_length(marker);
    var rest = string_copy(path, start, string_length(path) - start + 1);
    var dash = string_pos("-", rest);
    if (dash == 0) { return ""; }
    return string_copy(rest, 1, dash - 1);
}

function mmapi_modsave_file(mod_name, prefix) {
    return mmapi_mod_data_dir(mod_name) + "/saves/" + prefix + ".json";
}

// The mod's save_fn and load_fn run inside a plain try/catch. A failure is
// logged as an error and the loop continues to the other mods, so one bad mod
// cannot cost every other mod its save.
function mmapi_modsave_run_save(save_path) {
    var prefix = mmapi_modsave_prefix(save_path);
    if (prefix == "") { return; }
    var registrations = global[$ "__mmapi_modsave"];
    if (registrations == undefined) { return; }
    var count = array_length(registrations);
    for (var i = 0; i < count; i++) {
        var entry = registrations[i];
        var data = undefined;
        try {
            if (__mmapi_error_traced()) { data = method_call(__mmapi_traced_save_fn, [entry]); } else { data = entry.save_fn(); }
        } catch (err) {
            __mmapi_failure("save",
                "modsave_save:" + entry.mod_name,
                entry.mod_name,
                "mmapi modsave: save_fn from " + entry.mod_name + " failed: "
                + string(err));
            __mmapi_debug_error_hit("save", entry.mod_name, undefined, err);
            // `data` stays undefined, which skips this mod's write below and
            // leaves its previous sidecar intact. Same outcome as a save_fn
            // that declines by returning nothing: a mod whose save_fn threw
            // produced no data, so its old state must not be overwritten.
        }
        if (data == undefined) { continue; }
        // The write is contained as the call is. Data the engine cannot write,
        // such as a struct that holds a function, throws here, and that is the
        // mod's failure. The loop goes on to the other mods.
        try {
            var dir = mmapi_mod_data_dir(entry.mod_name) + "/saves";
            if (directory_exists(dir) == false) { directory_create(dir); }
            var path = mmapi_modsave_file(entry.mod_name, prefix);
            // The last-good copy is made from the old contents, before the
            // primary write. The ordering is the design (see
            // __mmapi_backup_last_good). A failed primary write leaves the
            // previous state in .bak. The backup is guarded, so its failure
            // costs neither this mod's save nor, since this is a loop, anyone
            // else's.
            __mmapi_backup_last_good(entry.mod_name, path);
            save_json_file(path, data);
        } catch (err) {
            __mmapi_failure("save",
                "modsave_write:" + entry.mod_name,
                entry.mod_name,
                "mmapi modsave: the save data of " + entry.mod_name + " could not be written: "
                + string(err));
            __mmapi_debug_error_hit("save", entry.mod_name, undefined, err);
        }
    }
}

// load_fn receives undefined when no sidecar file exists yet, which is the
// case for a fresh save.
function mmapi_modsave_run_load(save_path) {
    var prefix = mmapi_modsave_prefix(save_path);
    if (prefix == "") { return; }
    var registrations = global[$ "__mmapi_modsave"];
    if (registrations == undefined) { return; }
    var count = array_length(registrations);
    for (var i = 0; i < count; i++) {
        var entry = registrations[i];
        var path = mmapi_modsave_file(entry.mod_name, prefix);
        var data = undefined;
        if (file_exists(path)) {
            data = try_read_json_file(path, undefined, false);
            // The sidecar exists but does not parse: a save interrupted partway
            // through the write. Handing load_fn `undefined` here would be
            // indistinguishable from a fresh save, silently resetting the mod's
            // state. Try the last-good copy first.
            if (data == undefined) {
                data = __mmapi_recover_last_good(entry.mod_name, path);
            }
        }
        try {
            if (__mmapi_error_traced()) { method_call(__mmapi_traced_load_fn, [entry, data]); } else { entry.load_fn(data); }
        } catch (err) {
            __mmapi_failure("save",
                "modsave_load:" + entry.mod_name,
                entry.mod_name,
                "mmapi modsave: load_fn from " + entry.mod_name + " failed: "
                + string(err));
            __mmapi_debug_error_hit("save", entry.mod_name, undefined, err);
        }
    }
}

function __mmapi_modsave_handle_game_saving(ctx) {
    mmapi_modsave_run_save(ctx.save_path);
}

function __mmapi_modsave_handle_game_loaded(ctx) {
    mmapi_modsave_run_load(ctx.save_path);
}

mmapi_on("save.game_saving", __mmapi_modsave_handle_game_saving, { mod_name: "mmapi" });
mmapi_on("save.game_loaded", __mmapi_modsave_handle_game_loaded, { mod_name: "mmapi" });
