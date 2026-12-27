// A function that is bound to no struct takes its self from the form of the
// call. Called by its bare name it runs with its caller's self and its
// caller's other, and through method_call it runs with the same two. Called
// as a field it runs with the struct it was called on, and through
// method_call it does not. The framework calls an engine function through
// method_call so that an error it raises carries the engine's backtrace, and
// it calls a mod's function through method_call for the same reason, by way
// of a function that makes the field call.
//
// Every line below must print PASS. A FAIL means method_call gave a function
// another self or another other than its direct call does on the pinned VM,
// and then an engine function called through it would read and write another
// struct's fields.

function sm_self_label() {
    return self.label;
}

function sm_other_label() {
    return other.label;
}

function sm_field_call(record) {
    return record.fn();
}

function sm_expect(label, got, want) {
    if (got == want) {
        show_debug_message("PASS " + label);
    } else {
        show_debug_message("FAIL " + label + " -- got " + string(got));
    }
}

function SmCaller(label) constructor {
    self.label = label;
    static run = function(record) {
        sm_expect("a bare call runs with the caller's self", sm_self_label(), "caller");
        sm_expect("the same call through method_call runs with the caller's self", method_call(sm_self_label, []), "caller");
        sm_expect("a bare call keeps the caller's other", sm_other_label(), "origin");
        sm_expect("  and so does the same call through method_call", method_call(sm_other_label, []), "origin");
        sm_expect("a call as a field runs with the struct it was called on", record.fn(), "record");
        sm_expect("the same function through method_call runs with the caller's self", method_call(record.fn, []), "caller");
        sm_expect("a function that makes the field call keeps the struct through method_call", method_call(sm_field_call, [record]), "record");
    };
}

// The caller is called from inside a with, so its other is a struct the checks
// can name.
var sm_caller = new SmCaller("caller");
var sm_origin = { label: "origin" };
with (sm_origin) {
    sm_caller.run({ label: "record", fn: sm_self_label });
}
