// The framework's opening log line. It names the installer release that built
// the archive when the archive carries one, it is written once, and it is the
// first line of the framework's log whatever was logged before it.

mmapi_log_set_sinks(false, true);

function bb_count(needle) {
    var lines = mmapi_log_buffer_lines("mmapi");
    var found = 0;
    for (var i = 0; i < array_length(lines); i++) {
        if (string_pos(needle, lines[i]) > 0) { found += 1; }
    }
    return found;
}

deq("nothing is written while the files load", bb_count("starting."), 0);
deq("a build with no release reads as the bare name", __mmapi_log_banner_text(), "MMAPI starting.");

global.__mmapi_installer_version = "9.8.7";
deq("a build with a release names it", __mmapi_log_banner_text(), "MMAPI v9.8.7 starting.");

// Two lines the framework logs while the files load, before the opening line
// can be written.
mmapi_log_warn("mmapi", "a first line logged during boot");
mmapi_log_info("mmapi", "a second line logged during boot");
__mmapi_log_banner();
deq("the line is written at the info level", bb_count("[INFO ] MMAPI v9.8.7 starting."), 1);
var bb_lines = mmapi_log_buffer_lines("mmapi");
deq("it is the first line of the framework's log", bb_lines[0], "[INFO ] MMAPI v9.8.7 starting.");
deq("  with what was logged during boot after it, in order", bb_lines[1], "[WARN ] a first line logged during boot");
deq("  and nothing lost", bb_lines[2], "[INFO ] a second line logged during boot");
deq("  three lines in all", array_length(bb_lines), 3);
deq("the text the file is written from has the same order", __mmapi_log_buffer("mmapi").text,
    "[INFO ] MMAPI v9.8.7 starting.\n[WARN ] a first line logged during boot\n[INFO ] a second line logged during boot\n");
__mmapi_log_banner();
deq("the line is never written a second time", bb_count("starting."), 1);

// With the file sink off there is nothing to move, and nothing breaks.
global.__mmapi_banner_logged = undefined;
mmapi_log_set_sinks(false, false);
__mmapi_log_banner();
deq("with the file sink off the line is not buffered", bb_count("starting."), 1);
deq("  and the buffer is as it was", array_length(mmapi_log_buffer_lines("mmapi")), 3);
