// A captured call stack. The engine gives a stack as texts, the innermost call
// first. The agent keeps one as rows on the break it belongs to. A row is a
// path, a line, and whose code it is. The framework's own frames at the top are
// left out, and so is a native that called back into script. A try's two frames
// are one row, and a frame in an excluded mod's folder is a row with nothing in
// it but that it is hidden. The function a traced call goes through leaves no
// row either. The texts here are in the form the engine gives.

// -- one entry in parts ------------------------------------------------------
var frame = __mmapi_stack_frame("assets/gml/scripts/someauthor_warp_kit/core/Warp.gml:212");
deq("a mod script's path", frame.path, "assets/gml/scripts/someauthor_warp_kit/core/Warp.gml");
deq("  its line", frame.line, 212);
deq("  its area", frame.area, "scripts");
deq("  and its folder, the first under the scripts tree", frame.folder, "someauthor_warp_kit");
frame = __mmapi_stack_frame("assets/gml/scripts/Tango.gml:15");
deq("a script at the root of the tree has no folder", frame.folder, "");
frame = __mmapi_stack_frame("assets/gml/objects/characters/obj_ari.gml:1782");
deq("an object's file is in the objects area", frame.area, "objects");
deq("  with its line", frame.line, 1782);
frame = __mmapi_stack_frame("C:/somewhere/else.gml:7");
deq("a path outside the game's tree is in neither area", frame.area, "other");
deq("  and the path is what stands before the last colon", frame.path, "C:/somewhere/else.gml");
dcheck("a callback is no frame", __mmapi_stack_frame("<callback 0x1934ae90b70>") == undefined);
dcheck("nor is a text with no line", __mmapi_stack_frame("assets/gml/scripts/Tango.gml") == undefined);
dcheck("nor one whose line is not a number", __mmapi_stack_frame("assets/gml/scripts/Tango.gml:1x") == undefined);

// -- the caller's folder -----------------------------------------------------
// As the engine reads at file scope, through a helper, inside a try.
var boot = [
    "<callback 0x1>",
    "assets/gml/scripts/mmapi/mmapi.gml:120",
    "<callback 0x2>",
    "assets/gml/scripts/mmapi/mmapi.gml:119",
    "assets/gml/scripts/mmapi/mmapi.gml:43",
    "assets/gml/scripts/someauthor_warp_kit/Boot.gml:9",
    "<callback 0x2>",
    "assets/gml/scripts/someauthor_warp_kit/Boot.gml:8",
];
deq("the caller's folder is that of the first script frame outside the framework",
    __mmapi_stack_caller_folder(boot), "someauthor_warp_kit");
deq("a caller at the root of the scripts tree has no folder to give",
    __mmapi_stack_caller_folder(["<callback 0x1>", "assets/gml/scripts/mmapi/mmapi.gml:43", "assets/gml/scripts/Tango.gml:15"]), undefined);
deq("nor has a caller in an object",
    __mmapi_stack_caller_folder(["assets/gml/scripts/mmapi/mmapi.gml:43", "assets/gml/objects/Game.gml:571"]), undefined);
deq("nor has a stack that is not one", __mmapi_stack_caller_folder(undefined), undefined);
deq("off the engine the path is not the game's, so none is read", __mmapi_caller_folder(), undefined);

// -- the name declared from a folder -----------------------------------------
global.__mmapi_folder_mods = undefined;
__mmapi_note_mod_folder("warp_kit", "someauthor_warp_kit");
__mmapi_note_mod_folder("warp_kit_extra", "someauthor_warp_kit");
deq("the first name declared from a folder is kept", global.__mmapi_folder_mods[$ "someauthor_warp_kit"], "warp_kit");

// -- whose code a frame is ---------------------------------------------------
// The installer's list of the folders that hold a mod's code.
global.__mmapi_mod_folders = ["otherauthor_stump", "someauthor_quiet", "someauthor_warp_kit"];
global.__mmapi_mod_folder_set = undefined;
deq("the framework's folder is mmapi",
    __mmapi_stack_owner(__mmapi_stack_frame("assets/gml/scripts/mmapi/mmapi_hooks.gml:291")), "mmapi");
deq("an object is the game's",
    __mmapi_stack_owner(__mmapi_stack_frame("assets/gml/objects/Game.gml:582")), "game");
deq("so is a script at the root of the tree",
    __mmapi_stack_owner(__mmapi_stack_frame("assets/gml/scripts/Tango.gml:15")), "game");
deq("and a folder that is on no list",
    __mmapi_stack_owner(__mmapi_stack_frame("assets/gml/scripts/GameplaySystems/Locations/Taxi.gml:114")), "game");
deq("a mod reads as the name it declared",
    __mmapi_stack_owner(__mmapi_stack_frame("assets/gml/scripts/someauthor_warp_kit/core/Warp.gml:212")), "warp_kit");
deq("a mod that never declared reads as its folder",
    __mmapi_stack_owner(__mmapi_stack_frame("assets/gml/scripts/otherauthor_stump/Stump.gml:9")), "otherauthor_stump");
deq("a path outside the game's tree is unknown",
    __mmapi_stack_owner(__mmapi_stack_frame("C:/somewhere/else.gml:7")), "unknown");

// -- a stack as rows ---------------------------------------------------------
var marker = "<callback 0x2>";
var raw = [
    "<callback 0x1>",
    "assets/gml/scripts/mmapi/mmapi_debug.gml:1400",
    "<callback 0x2>",
    "assets/gml/scripts/mmapi/mmapi_debug.gml:1399",
    "assets/gml/scripts/mmapi/mmapi_debug.gml:1380",
    "assets/gml/scripts/someauthor_warp_kit/core/Warp.gml:212",
    "assets/gml/scripts/someauthor_warp_kit/core/Floor.gml:88",
    "assets/gml/scripts/mmapi/mmapi_hooks.gml:291",
    "<callback 0x2>",
    "assets/gml/scripts/mmapi/mmapi_hooks.gml:290",
    "assets/gml/scripts/GameplaySystems/Locations/Taxi.gml:114",
    "<callback 0x2>",
    "assets/gml/scripts/GameplaySystems/Locations/Taxi.gml:113",
    "<callback 0x3>",
    "assets/gml/scripts/Utilities/Misc/function_execute_alt.gml:3",
    "assets/gml/scripts/Tango.gml:15",
    "assets/gml/scripts/otherauthor_stump/Stump.gml:9",
    "assets/gml/scripts/someauthor_quiet/Hidden.gml:40",
    "<callback 0x2>",
    "assets/gml/scripts/someauthor_quiet/Hidden.gml:39",
    "assets/gml/objects/Game.gml:582",
];
var hidden = __mmapi_debug_hidden();
hidden.folders[$ "someauthor_quiet"] = true;
var rows = __mmapi_debug_stack_rows(raw, marker);
deq("21 entries become 9 rows", array_length(rows), 9);
deq("the first row is the mod's line, with the framework's own frames above it left out",
    rows[0].path, "assets/gml/scripts/someauthor_warp_kit/core/Warp.gml");
deq("  with its line", rows[0].line, 212);
deq("  and the name the mod declared", rows[0].owner, "warp_kit");
deq("the next frame of the same mod follows", rows[1].line, 88);
deq("a framework frame lower in the stack is kept", rows[2].owner, "mmapi");
deq("  as the line inside its try", rows[2].line, 291);
deq("the try's second frame is folded into it, so the game's frame comes next", rows[3].path,
    "assets/gml/scripts/GameplaySystems/Locations/Taxi.gml");
deq("  as the line inside its own try", rows[3].line, 114);
deq("  owned by the game", rows[3].owner, "game");
deq("a native that called back into script leaves no row", rows[4].path,
    "assets/gml/scripts/Utilities/Misc/function_execute_alt.gml");
deq("a script at the root of the tree is the game's", rows[5].owner, "game");
deq("a mod that never declared reads as its folder", rows[6].owner, "otherauthor_stump");
deq("a frame in an excluded mod's folder is a hidden row", rows[7].hidden, true);
dcheck("  with no path", rows[7][$ "path"] == undefined);
dcheck("  no line", rows[7][$ "line"] == undefined);
dcheck("  and no owner", rows[7][$ "owner"] == undefined);
deq("  and its try is one row too, so the outermost frame is next", rows[8].path, "assets/gml/objects/Game.gml");
dcheck("the excluded mod's folder is nowhere in what is kept",
    string_pos("someauthor_quiet", __mmapi_debug_safe_json(rows)) == 0 && string_pos("Hidden.gml", __mmapi_debug_safe_json(rows)) == 0);
dcheck("  and the kept rows carry the hidden marker", string_pos("\"hidden\":true", __mmapi_debug_safe_json(rows)) > 0);
deq("with no marker learned nothing is folded", array_length(__mmapi_debug_stack_rows(raw, "")), 12);
deq("a stack that is not one gives no rows", array_length(__mmapi_debug_stack_rows(undefined, marker)), 0);
hidden.folders = {};

// -- the framework's way of calling a mod ------------------------------------
// With the break on an error on, the framework calls a mod's code through a
// native, so that the error carries the stack of its throw. The call goes
// through one of six small framework functions. The frame of each is learned
// once, as the engine writes it, and leaves no row, since it is the call
// itself and not a step of the program. The dispatcher's row under it stays.
var sr_traced = struct_get_names(__mmapi_debug_traced_frames());
deq("the frame of each function a traced call goes through is learned", array_length(sr_traced), 6);
var sr_frames = 0;
for (var st = 0; st < array_length(sr_traced); st++) {
    if (__mmapi_stack_frame(sr_traced[st]) != undefined) { sr_frames += 1; }
}
deq("  each as a frame with its line", sr_frames, 6);
var sr_left = 0;
for (var sl = 0; sl < array_length(sr_traced); sl++) {
    var traced = [
        "assets/gml/scripts/someauthor_warp_kit/core/Warp.gml:212",
        sr_traced[sl],
        "<callback 0x4>",
        "assets/gml/scripts/mmapi/mmapi_hooks.gml:288",
        "<callback 0x2>",
        "assets/gml/scripts/mmapi/mmapi_hooks.gml:287",
        "assets/gml/scripts/GameplaySystems/Locations/Taxi.gml:114",
    ];
    rows = __mmapi_debug_stack_rows(traced, marker);
    if (array_length(rows) == 3 && rows[0].line == 212 && rows[1].line == 288 && rows[1].owner == "mmapi" && rows[2].owner == "game") { sr_left += 1; }
    // The stack of an error is made into rows with no try marker, and the
    // frame leaves no row there either.
    if (array_length(__mmapi_debug_stack_rows(traced, "")) == 4) { sr_left += 1; }
}
deq("each leaves no row, so the mod's row, the dispatcher's, and the game's are the three kept", sr_left, 12);
// Any other framework frame keeps its row.
var called = [
    "assets/gml/scripts/someauthor_warp_kit/core/Warp.gml:212",
    "assets/gml/scripts/mmapi/mmapi_debug.gml:1915",
    "<callback 0x4>",
    "assets/gml/scripts/mmapi/mmapi_debug.gml:1073",
    "assets/gml/objects/Game.gml:582",
];
deq("a framework frame that is none of the six keeps its row",
    array_length(__mmapi_debug_stack_rows(called, marker)), 4);

// -- the breaks keep their stack ---------------------------------------------
mmapi_debug_set_enabled(true);
var debug = __mmapi_debug_state();
dcheck("a capture gives rows", is_array(__mmapi_debug_capture_stack()));
mmapi_debug_break("sr_label", true);
dcheck("a break made from mod code keeps the stack it was reached with", is_array(debug.last_break.stack));
dcheck("  which reaches the snapshot", string_pos("\"stack\":[", __mmapi_debug_safe_json(debug.last_break)) > 0);

debug.paused = false;
debug.active_break = undefined;
mmapi_debug_break_each("sr_each");
dcheck("a break at every reach keeps its stack too", is_array(debug.active_break.stack));
array_push(debug.active_break.stack, "kept");
var kept_length = array_length(debug.active_break.stack);
mmapi_debug_break_each("sr_each");
dcheck("reached again while the agent sits at it, the stack is the one first kept",
    array_length(debug.active_break.stack) == kept_length && debug.active_break.stack[kept_length - 1] == "kept");

// -- an excluded mod whose folder cannot be read ------------------------------
// Off the engine the caller's folder is never read, so this is the case.
mmapi_log_set_sinks(false, true);
function sr_warnings() {
    var lines = mmapi_log_buffer_lines("mmapi");
    var found = 0;
    for (var i = 0; i < array_length(lines); i++) {
        if (string_pos("[WARN ] mmapi_debug_exclude: the calling script's folder could not be read", lines[i]) > 0) { found += 1; }
    }
    return found;
}
mmapi_mod_declare("sr_secret", "1");
deq("the exclusion still succeeds", mmapi_debug_exclude(), true);
deq("  with one warning", sr_warnings(), 1);
deq("  and no stack is captured for the rest of the session", __mmapi_debug_capture_stack(), undefined);
mmapi_mod_declare("sr_secret_two", "1");
mmapi_debug_exclude();
deq("a second excluded mod does not warn again", sr_warnings(), 1);
debug.paused = false;
debug.active_break = undefined;
mmapi_debug_break("sr_after", true);
deq("a break made after that still pauses", debug.paused, true);
dcheck("  and carries no stack", debug.last_break.stack == undefined);
mmapi_log_set_sinks(false, false);
