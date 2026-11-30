// The instance.created poll. It walks each registration's object with `with`
// and calls the handler once for each instance it has not seen, as a field of
// the registration's record, with the instance as the argument.
//
// The probe VM has no object assets. A struct stands in for a watched object,
// since `with` walks a struct once, and the two objects the poll refuses to
// watch are stood in for by two functions, which gives their names something
// to read.
function obj_node_renderer() { }
function par_interactable() { }

mmapi_debug_set_enabled(true);
mmapi_log_set_sinks(false, true);
var debug = __mmapi_debug_state();

global.__ip_seen = [];
function ip_created(inst) { array_push(global.__ip_seen, { self_was: self, inst: inst }); }
var ip_first = { tag: "first" };
var ip_second = { tag: "second" };
mmapi_on("instance.created", ip_created, { object: ip_first, mod_name: "ip_mod" });
mmapi_on("instance.created", ip_created, { object: ip_second, mod_name: "ip_mod" });
var ip_records = global.__mmapi_hooks[$ "instance.created"];
// The struct whose code runs the poll, as the game's own object does.
var ip_game = { step_begin: function() { mmapi_instances_poll(); } };

ip_game.step_begin();
deq("the poll calls the handler once for each watched instance", array_length(global.__ip_seen), 2);
ip_game.step_begin();
deq("  and not again for one it has seen", array_length(global.__ip_seen), 2);
var ip_seen = global.__ip_seen;
dcheck("the instance is the handler's argument", ip_seen[0].inst == ip_first && ip_seen[1].inst == ip_second);
dcheck("  and the registration's record is its self", ip_seen[0].self_was == ip_records[0] && ip_seen[1].self_was == ip_records[1]);

// With the debug agent's break on an error on, the handler is called through
// the native, and nothing a handler can see changes.
struct_remove(ip_first, ip_records[0].marker);
struct_remove(ip_second, ip_records[1].marker);
debug.break_on_error = true;
ip_game.step_begin();
deq("with the break on an error on the poll calls each again", array_length(ip_seen), 4);
dcheck("  with the same self as with it off", ip_seen[2].self_was == ip_seen[0].self_was && ip_seen[3].self_was == ip_seen[1].self_was);
dcheck("  which is never the instance, nor the struct whose code ran the poll",
    ip_seen[2].self_was != ip_first && ip_seen[3].self_was != ip_second && ip_seen[2].self_was != ip_game && ip_seen[3].self_was != ip_game);
dcheck("  and with the instance as the argument", ip_seen[2].inst == ip_first && ip_seen[3].inst == ip_second);

// A handler that throws is contained, and with the switch on it breaks as an
// error on the hook.
function ip_boom(inst) { throw "ip: boom"; }
var ip_third = { tag: "third" };
mmapi_on("instance.created", ip_boom, { object: ip_third, mod_name: "ip_bad" });
ip_game.step_begin();
dcheck("a handler that throws does not stop the poll", true);
deq("  and breaks as an error on the hook", debug.active_break[$ "hook"], "instance.created");
deq("  from its mod", debug.active_break[$ "mod_name"], "ip_bad");
deq("  with the thrown text as its message", debug.active_break.message, "ip: boom");
debug.break_on_error = false;
debug.paused = false;
debug.active_break = undefined;
mmapi_debug_set_enabled(false);
mmapi_log_set_sinks(false, false);
