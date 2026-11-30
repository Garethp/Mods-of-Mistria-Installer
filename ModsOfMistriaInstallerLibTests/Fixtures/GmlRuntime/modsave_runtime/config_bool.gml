// mmapi_config_bool reads a struct member as a boolean. It gives the value
// when the member is a boolean, and the default for anything else.

var cb_settings = { on: true, off: false, count: 1, word: "true" };
deq("a true setting is read as true", mmapi_config_bool(cb_settings, "on", false), true);
deq("  as a boolean", typeof(mmapi_config_bool(cb_settings, "on", false)), "bool");
deq("a false setting is read as false, whatever the default", mmapi_config_bool(cb_settings, "off", true), false);
deq("a key that is not there gives the default", mmapi_config_bool(cb_settings, "missing", true), true);
deq("a number is no boolean, so it gives the default", mmapi_config_bool(cb_settings, "count", false), false);
deq("  and so does a text", mmapi_config_bool(cb_settings, "word", false), false);
deq("a container that is no struct gives the default", mmapi_config_bool(undefined, "on", true), true);

// A config file is JSON, so a setting reaches this as json_parse made it.
var cb_parsed = json_parse("{\"on\": true, \"off\": false}");
deq("a true from a parsed file is read as true", mmapi_config_bool(cb_parsed, "on", false), true);
deq("  and a false as false", mmapi_config_bool(cb_parsed, "off", true), false);
