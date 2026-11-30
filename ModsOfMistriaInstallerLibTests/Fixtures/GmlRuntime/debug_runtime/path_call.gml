// A method the agent calls by path runs with the struct in the path as its
// self, which is what a call written as thing.method() gives it in game code.
// A function declared or assigned in a constructor carries its struct, and is
// unchanged when it is reached through that struct. A static and a plain
// function held in a field carry none, and the agent's native call alone would
// run them with the agent's self. A function bound to one struct and held by
// another runs with the holder, and a command that carries bind false runs any
// of them as it is.

function PcBox(name) constructor {
    self.name = name;
    self.total = 10;
    function declared() { return self.name; }
    self.assigned = function() { return self.name; };
    static shared = function() { return self.name; };
    static add = function(amount, more) { return self.total + amount + more; };
}
function pc_plain() { return self.name; }

global.__pc = {
    owner: new PcBox("owner"),
    holder: { name: "holder", count: 3 },
    list: [undefined],
};
global.__pc.holder.plain = pc_plain;
global.__pc.holder.borrowed = global.__pc.owner.declared;
global.__pc.holder.made = method(global.__pc.owner, pc_plain);
global.__pc.list[0] = global.__pc.owner.declared;

// One call through the agent, answered with the record it leaves.
function pc_call(command) {
    __mmapi_debug_apply_call(command);
    return __mmapi_debug_state().last_call;
}

var pc_start = __mmapi_errors().path_calls;

// A function that carries its own struct, reached through that struct.
deq("a function declared in a constructor runs with its own struct", pc_call({ path: "global.__pc.owner.declared", args: [] }).result, "owner");
deq("  and so does one assigned there", pc_call({ path: "global.__pc.owner.assigned", args: [] }).result, "owner");

// The two kinds that carry no struct.
deq("a static runs with the struct in the path", pc_call({ path: "global.__pc.owner.shared", args: [] }).result, "owner");
deq("a plain function held in a field runs with the struct that holds it", pc_call({ path: "global.__pc.holder.plain", args: [] }).result, "holder");
deq("a bind of true is the default", pc_call({ path: "global.__pc.owner.shared", args: [], bind: true }).result, "owner");

// A function bound to one struct and held by another.
deq("a function bound to another struct runs with the holder", pc_call({ path: "global.__pc.holder.borrowed", args: [] }).result, "holder");
deq("  and with the struct it was bound to when the command says bind false", pc_call({ path: "global.__pc.holder.borrowed", args: [], bind: false }).result, "owner");
deq("one made with method() is bound over in the same way", pc_call({ path: "global.__pc.holder.made", args: [] }).result, "holder");
deq("  and runs as it is with bind false", pc_call({ path: "global.__pc.holder.made", args: [], bind: false }).result, "owner");
deq("the binding is made for the call alone, and the field is left as it was", global.__pc.holder.borrowed(), "owner");

// Arguments and the record of the call.
var pc_sum = pc_call({ path: "global.__pc.owner.add", args: [5, 7] });
deq("arguments reach a method called by path", pc_sum.result, 22);
deq("  and the call is named by its path", pc_sum.target, "global.__pc.owner.add");
deq("none of the calls that returned was counted as a failure", __mmapi_errors().path_calls, pc_start);

// A static called as it is gets the caller's self, which holds no such field.
var pc_as_is = pc_call({ path: "global.__pc.owner.shared", args: [], bind: false });
dcheck("a static called as it is does not get its struct", pc_as_is[$ "result"] == undefined);
dcheck("  and its error is kept", is_string(pc_as_is[$ "error"]) && pc_as_is.error != "not callable");
deq("  and counted as a call by path", __mmapi_errors().path_calls, pc_start + 1);

// A member that is no function, and a path that ends at nothing.
var pc_number = pc_call({ path: "global.__pc.holder.count", args: [] });
deq("a member that is no function is not callable", pc_number.error, "not callable");
var pc_missing = pc_call({ path: "global.__pc.holder.nowhere", args: [] });
deq("  and neither is a member that is not there", pc_missing.error, "not callable");
deq("  and neither is counted as a failure", __mmapi_errors().path_calls, pc_start + 1);

// A call that names nothing the agent can reach. Each leaves a record with an
// error, as a member that is not callable does.
var pc_short = pc_call({ path: "pc_alone", args: [1] });
deq("a path of one part leaves a record with an error", pc_short.error, "path needs a receiver and a method");
deq("  named by its path", pc_short.target, "pc_alone");
deq("  with its arguments", pc_short.args[0], 1);
var pc_lost = pc_call({ path: "global.__pc.nowhere.method", args: [] });
deq("a receiver that is not found leaves one too", pc_lost.error, "receiver unresolved");
deq("  named by its path", pc_lost.target, "global.__pc.nowhere.method");
var pc_bare = pc_call({ args: [] });
deq("a command with neither a function nor a path leaves one", pc_bare.error, "needs path or fn");
dcheck("none of the three carries a result", pc_short[$ "result"] == undefined && pc_lost[$ "result"] == undefined && pc_bare[$ "result"] == undefined);
deq("  and none is counted as a failure", __mmapi_errors().path_calls, pc_start + 1);

// A receiver the engine will not bind. The function is called as it is.
var pc_listed = pc_call({ path: "global.__pc.list.0", args: [] });
deq("a function held in an array is called as it is", pc_listed.result, "owner");
dcheck("  with no error for the binding", pc_listed[$ "error"] == undefined);

// A registered function is called by its name, and the key is not read.
function pc_named(value) { return value * 2; }
mmapi_debug_register_fn("pc_named", pc_named);
deq("a registered function called by name is unchanged by the key", pc_call({ fn: "pc_named", args: [21], bind: false }).result, 42);
deq("  with or without it", pc_call({ fn: "pc_named", args: [4] }).result, 8);
