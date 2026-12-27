// A load that threw is logged in one line, with the save's file name and the
// whole text of the error. The engine fix calls the load through a native, so
// the error its catch receives carries the engine's backtrace.

function sf_reader(saved) {
    throw "no such item: " + saved.item;
}

function sf_load(saved) {
    return sf_reader(saved);
}

var sf_loader = { save_path: "C:/Users/someone/saves/game-7-autosave.sav" };

// A text the load threw, as the engine's crash and its asserts throw one.
var sf_lines = global.__sl_warned;
try {
    method_call(sf_load, [{ item: "echo_mint" }]);
} catch (sf_thrown) {
    __mmapi_save_load_failed(sf_loader, sf_thrown);
}
deq("a load that threw is logged in one line", global.__sl_warned, sf_lines + 1);
deq("the line names the save by its file name", global.__sl_last_warn[1], "game-7-autosave.sav");
var sf_text = global.__sl_last_warn[2];
dcheck("  and holds what was thrown", string_pos("no such item: echo_mint", sf_text) > 0);
dcheck("  and the engine's backtrace, which starts on a line of its own", string_pos("\nVM backtrace:\n", sf_text) > 0);
dcheck("  with no line break left written as two characters", string_pos("\\n", sf_text) == 0);

// An error of the engine's own, which is what a dot read on undefined raises.
try {
    method_call(sf_load, [undefined]);
} catch (sf_raised) {
    __mmapi_save_load_failed(sf_loader, sf_raised);
}
deq("an error of the engine's own is logged in one line too", global.__sl_warned, sf_lines + 2);
sf_text = global.__sl_last_warn[2];
dcheck("  with the engine's backtrace on lines of its own", string_pos("\nVM backtrace:\n", sf_text) > 0);
dcheck("  and without the quotes the engine writes around its text", string_char_at(sf_text, 1) != "\"");
