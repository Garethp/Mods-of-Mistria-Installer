// A try/catch inside a function that was called with arguments catches what its
// callees throw. The framework's dispatch rests on this. Every call into a mod's
// code sits in a plain try/catch at the call site, inside functions that take
// arguments.
//
// Every shape below must print PASS. A FAIL means a catch did not run on the
// pinned VM, and a throwing handler would then escape the dispatcher that
// called it.
//
// The file is .gml on purpose, since the extension selects the compat dialect
// mmapi ships in.

function tc_thrower() {
    throw "boom";
}

function tc_check(label, got) {
    if (got == "YES") {
        show_debug_message("PASS " + label);
    } else {
        show_debug_message("FAIL " + label + " -- the catch did not run");
    }
}

// The baseline has no declared params and is called with no args.
function tc_p0_a0() {
    var c = "NO";
    try { tc_thrower(); } catch (e) { c = "YES"; }
    return c;
}

// This one has no declared params and is called with args, which is the shape
// of fabricator's own try_catch.gml.
function tc_p0_a3() {
    var c = "NO";
    try { tc_thrower(); } catch (e) { c = "YES"; }
    return c;
}

// This one has declared params and is called with args, which is the shape of
// mmapi_config_save(mod_name, cfg).
function tc_p2_a2(x, y) {
    var c = "NO";
    try { tc_thrower(); } catch (e) { c = "YES"; }
    return c;
}

// declared params, called with no args
function tc_p2_a0(x, y) {
    var c = "NO";
    try { tc_thrower(); } catch (e) { c = "YES"; }
    return c;
}

// throw written directly in the try, not raised in a callee
function tc_direct(x) {
    var c = "NO";
    try { throw "direct"; } catch (e) { c = "YES"; }
    return c;
}

// The callee is reached through a local variable, as a handler reference is.
function tc_via_local(hook_name, ctx) {
    var c = "NO";
    var fn = tc_thrower;
    try { fn(ctx); } catch (e) { c = "YES"; }
    return c;
}

// callee reached through a struct field
function tc_via_struct(hook_name, ctx) {
    var c = "NO";
    var holder = { fn: tc_thrower };
    try { holder.fn(); } catch (e) { c = "YES"; }
    return c;
}

// callee reached through a struct on `global`
function tc_via_global(hook_name, ctx) {
    global.__tc_holder = { fn: tc_thrower };
    var c = "NO";
    var s = global.__tc_holder;
    try { s.fn(); } catch (e) { c = "YES"; }
    return c;
}

// nested arg-taking frames
function tc_inner(a, b) {
    var c = "NO";
    var fn = tc_thrower;
    try { fn(a); } catch (e) { c = "YES"; }
    return c;
}
function tc_outer(x, y) {
    return tc_inner(x, y);
}

// The dispatcher's own structure, which is a function that takes arguments,
// loops over handler records, and calls record.fn(ctx) in a try/catch.
function tc_emit_shape(hook_name, ctx) {
    var handlers = [{ fn: tc_thrower, mod_name: "probe" }];
    var caught = 0;
    for (var i = 0; i < array_length(handlers); i++) {
        var record = handlers[i];
        try {
            record.fn(ctx);
        } catch (err) {
            caught += 1;
        }
    }
    if (caught == 1) { return "YES"; }
    return "NO";
}

tc_check("params=0 args=0 named callee", tc_p0_a0());
tc_check("params=0 args=3 named callee", tc_p0_a3(1, 2, 3));
tc_check("params=2 args=2 named callee (mmapi_config_save shape)", tc_p2_a2(1, 2));
tc_check("params=2 args=0 named callee", tc_p2_a0());
tc_check("params=1 args=1 direct throw", tc_direct(1));
tc_check("params=2 args=2 callee via local", tc_via_local("h", undefined));
tc_check("params=2 args=2 callee via struct field", tc_via_struct("h", undefined));
tc_check("params=2 args=2 callee via struct on global", tc_via_global("h", undefined));
tc_check("nested arg-taking frames", tc_outer(1, 2));
tc_check("a dispatcher looping over handler records", tc_emit_shape("h", 42));
