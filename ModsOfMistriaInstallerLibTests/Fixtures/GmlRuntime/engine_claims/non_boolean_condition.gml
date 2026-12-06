// A value of any type can stand as a condition, and the VM reads each type by
// one rule. A boolean is itself. undefined is false. An int64 is true above 0.
// A number is true above 0.5. A value of any other type is true. The framework
// tests a filtered boolean with a bare `if` and reads a break condition the
// same way, so an answer of another type is read by this rule.
//
// Every line below must print PASS. A FAIL means the pinned VM reads a
// condition by another rule, and a bare `if` on a filtered boolean then decides
// differently for a handler that answered with another type.

function nb_expect(label, got, want) {
    if (got == want) {
        show_debug_message("PASS " + label);
    } else {
        show_debug_message("FAIL " + label + " -- got " + string(got));
    }
}

// The value travels through a call frame, the way a handler's answer reaches
// the code that tests it.
function nb_pass(v) {
    return v;
}

function nb_in_if(v) {
    if (v) {
        return true;
    }
    return false;
}

function nb_in_and(v) {
    if (true && v) {
        return true;
    }
    return false;
}

function nb_in_or(v) {
    if (false || v) {
        return true;
    }
    return false;
}

function nb_in_not(v) {
    if (!v) {
        return false;
    }
    return true;
}

// One value on every form a condition takes. The value is bound to a local
// first, which is the shape a dispatch result has when it is tested.
function nb_check(label, v, want) {
    var held = nb_pass(v);
    nb_expect(label + " in an if", nb_in_if(held), want);
    nb_expect(label + " in an && chain", nb_in_and(held), want);
    nb_expect(label + " in an || chain", nb_in_or(held), want);
    nb_expect(label + " under a !", nb_in_not(held), want);
}

// ---------------------------------------------------------------------------
// The rule, one type at a time.
// ---------------------------------------------------------------------------

nb_check("bool true is true", true, true);
nb_check("bool false is false", false, false);
nb_check("undefined is false", undefined, false);

nb_check("int64 one is true", 1, true);
nb_check("int64 two is true", 2, true);
nb_check("int64 zero is false", 0, false);
nb_check("int64 negative is false", -1, false);

nb_check("number one is true", 1.0, true);
nb_check("number just above a half is true", 0.51, true);
nb_check("number half is false", 0.5, false);
nb_check("number below a half is false", 0.4, false);
nb_check("number zero is false", 0.0, false);
nb_check("number negative is false", -0.5, false);

nb_check("empty string is true", "", true);
nb_check("string zero is true", "0", true);
nb_check("string false is true", "false", true);
nb_check("empty struct is true", {}, true);
nb_check("empty array is true", [], true);
nb_check("function reference is true", nb_pass, true);

// ---------------------------------------------------------------------------
// The same rule for a condition written as a literal, which the compiler may
// decide before the code runs. The two must never disagree.
// ---------------------------------------------------------------------------

var nb_literal_half = false;
if (0.5) {
    nb_literal_half = true;
}
nb_expect("a literal number half is false", nb_literal_half, false);

var nb_literal_above = false;
if (0.51) {
    nb_literal_above = true;
}
nb_expect("a literal number just above a half is true", nb_literal_above, true);

var nb_literal_zero = false;
if (0) {
    nb_literal_zero = true;
}
nb_expect("a literal int64 zero is false", nb_literal_zero, false);

var nb_literal_negative = false;
if (-1) {
    nb_literal_negative = true;
}
nb_expect("a literal int64 negative is false", nb_literal_negative, false);

var nb_literal_text = false;
if ("text") {
    nb_literal_text = true;
}
nb_expect("a literal string is true", nb_literal_text, true);
