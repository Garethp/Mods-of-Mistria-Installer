// A boolean keeps its type when it is bound to a local. The framework binds a
// guard's answer to a local before it tests the type, and reads a config value
// into one the same way.
//
// Every line below must print PASS. A FAIL means a boolean read as another type
// on the pinned VM, and then no guard would veto and every boolean setting
// would read as its default.

function bl_ret_false() {
    return false;
}

function bl_type_of_argument(value) {
    return typeof(value);
}

function bl_expect(label, got, want) {
    if (got == want) {
        show_debug_message("PASS " + label);
    } else {
        show_debug_message("FAIL " + label + " -- got " + string(got));
    }
}

var bl_literal = true;
bl_expect("a true bound to a local is a bool", typeof(bl_literal), "bool");

var bl_returned = bl_ret_false();
bl_expect("a false returned from a call and bound to a local is a bool", typeof(bl_returned), "bool");

var bl_holder = { flag: false };
var bl_field = bl_holder[$ "flag"];
bl_expect("a false read from a struct field into a local is a bool", typeof(bl_field), "bool");

bl_expect("a true passed as an argument is a bool", bl_type_of_argument(true), "bool");

var bl_parsed = json_parse("{\"flag\": true}");
var bl_from_json = bl_parsed[$ "flag"];
bl_expect("a true read from parsed JSON into a local is a bool", typeof(bl_from_json), "bool");
