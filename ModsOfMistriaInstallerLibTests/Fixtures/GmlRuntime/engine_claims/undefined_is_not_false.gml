// undefined compares equal to undefined and not to false, on every path a
// handler's return travels. The framework reads an absent option with
// == false, and an undefined there must not read as false.
//
// Every line below must print PASS. A FAIL means an undefined compared equal to
// false on the pinned VM, and an absent option would then read as one that was
// set to false.

function uf_ret_implicit_undef() {
}

function uf_ret_explicit_undef() {
    return undefined;
}

function uf_ret_false() {
    return false;
}

function uf_ret_true() {
    return true;
}

function uf_ret_zero() {
    return 0;
}

function uf_expect(label, got, want) {
    if (got == want) {
        show_debug_message("PASS " + label);
    } else {
        show_debug_message("FAIL " + label + " -- the comparison went the wrong way");
    }
}

// The baseline is a literal undefined, never through a call frame.
var uf_lit = undefined;
uf_expect("literal undefined == false is false", uf_lit == false, false);
uf_expect("literal undefined == undefined is true", uf_lit == undefined, true);

// an undefined returned through a call frame
var uf_r1 = uf_ret_implicit_undef();
uf_expect("implicit-undef return == false is false", uf_r1 == false, false);
uf_expect("implicit-undef return == undefined is true", uf_r1 == undefined, true);

var uf_r2 = uf_ret_explicit_undef();
uf_expect("explicit-undef return == false is false", uf_r2 == false, false);
uf_expect("explicit-undef return == undefined is true", uf_r2 == undefined, true);

// inline, never bound to a local first (a different code path)
uf_expect("inline implicit-undef call == false is false",
    uf_ret_implicit_undef() == false, false);

// The converse is that a real false must not read as undefined.
var uf_r3 = uf_ret_false();
uf_expect("false return == undefined is false", uf_r3 == undefined, false);
uf_expect("false return == false is true", uf_r3 == false, true);

// other values must not read as undefined either
uf_expect("zero return == undefined is false", uf_ret_zero() == undefined, false);
uf_expect("true return == undefined is false", uf_ret_true() == undefined, false);

// through a struct field
var uf_holder = { result: undefined };
uf_holder.result = uf_ret_implicit_undef();
var uf_via = uf_holder.result;
uf_expect("via a struct field == false is false", uf_via == false, false);
uf_expect("via a struct field == undefined is true", uf_via == undefined, true);

// typeof, which the filter dispatch tests
uf_expect("typeof(implicit-undef return) is undefined",
    typeof(uf_ret_implicit_undef()) == "undefined", true);
uf_expect("typeof(false return) is bool", typeof(uf_ret_false()) == "bool", true);
uf_expect("typeof(zero return) is not undefined",
    typeof(uf_ret_zero()) == "undefined", false);

// The comparison inside an if, on a value read back from a struct field.
function uf_returns_nothing() {
}

function uf_if_on_false() {
    var holder = { result: undefined };
    holder.result = uf_returns_nothing();
    var result = holder.result;
    if (result == false) { return "the false branch"; }
    return "passed by";
}
uf_expect("an undefined read from a struct field does not take the == false branch",
    uf_if_on_false() == "passed by", true);
