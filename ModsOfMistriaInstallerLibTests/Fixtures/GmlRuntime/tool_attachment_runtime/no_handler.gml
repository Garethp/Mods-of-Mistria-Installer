// With no handler registered the method stores what the caller passed, the
// way the engine's own method does, and writes nothing to the log.

// The file sink fills the framework's log buffer, so it has to be on to
// assert that the buffer stayed empty. It writes no file off-engine.
mmapi_log_set_sinks(false, true);

var ta_par = new PlayerAnimationRuntime();

ta_par.set_attachment("axe_copper");
deq("a name is stored as the caller passed it", ta_par.attachment, "axe_copper");

ta_par.set_attachment("craftinghammer");
deq("a second call replaces the name", ta_par.attachment, "craftinghammer");

ta_par.set_attachment(undefined);
dcheck("a value that is not a string is stored as the caller passed it",
       ta_par.attachment == undefined);

deq("nothing is logged", array_length(mmapi_log_buffer_lines("mmapi")), 0);
