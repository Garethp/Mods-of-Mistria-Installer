// A registered filter decides the name a runtime stores. The handler is given
// the caller's name and the runtime that is storing it, so it can act on one
// runtime and leave the others alone.

function ta_frost(name, par) {
    global.ta_seen_name = name;
    global.ta_seen_par = par;
    if (par != global.ta_player) { return undefined; }
    if (name == "axe_copper") { return "my_mod_axe_frost"; }
    return undefined;
}

global.ta_player = new PlayerAnimationRuntime();
var ta_preview = new PlayerAnimationRuntime();
mmapi_filter("player.tool_attachment", ta_frost, { mod_name: "frost_mod" });

global.ta_player.set_attachment("axe_copper");
deq("the handler receives the name the caller passed", global.ta_seen_name, "axe_copper");
dcheck("  and the runtime as ctx", global.ta_seen_par == global.ta_player);
deq("the runtime stores the name the handler returned",
    global.ta_player.attachment, "my_mod_axe_frost");

global.ta_player.set_attachment("hoe_copper");
deq("a name the handler declines is stored as the caller passed it",
    global.ta_player.attachment, "hoe_copper");

ta_preview.set_attachment("axe_copper");
dcheck("a call on another runtime dispatches with that runtime as ctx",
       global.ta_seen_par == ta_preview);
deq("  and the handler's decline leaves that runtime's name alone",
    ta_preview.attachment, "axe_copper");
dcheck("  and the first runtime's name too",
       global.ta_player.attachment == "hoe_copper");

// A second handler receives the first one's name, as on every filter.
function ta_glow(name, par) {
    if (name == "my_mod_axe_frost") { return "my_mod_axe_frost_glow"; }
    return undefined;
}
mmapi_filter("player.tool_attachment", ta_glow, { mod_name: "glow_mod" });

global.ta_player.set_attachment("axe_copper");
deq("a later handler receives the earlier handler's name, and the last name is stored",
    global.ta_player.attachment, "my_mod_axe_frost_glow");
