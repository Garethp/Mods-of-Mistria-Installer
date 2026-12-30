// mmapi_ext_vacant.gml. The questions a mod or a seam asks the extension
// registry. Three lookups go between a registrant's symbol and its ordinal, and
// the vacancy query says whether an ordinal's mod is gone, so an uninstalled
// member can be kept out of the player's view.

// This gives one of the registry's tables, by the name of its global. They are
// __mmapi_ext_id (point -> symbol -> ordinal), __mmapi_ext_symbol
// (point -> ordinal -> symbol), __mmapi_ext_ids (point -> live ordinals) and
// __mmapi_ext_vacant (point -> ordinal -> symbol of a mod that is gone). The
// answer is undefined when the install has no registry. The generated registry
// (mmapi_ext.gml) is written only when a registration or a vacancy exists, and
// its __mmapi_ext_publish() builds the four tables. A mod's top level can run
// before that file's does, so a table that is not there yet is built here, the
// first time one is needed. A call to a function that is not there throws when
// it runs, so an install with no registry is found by the throw and
// remembered.
function __mmapi_ext_table(name) {
    var table = global[$ name];
    if (table != undefined) { return table; }
    if (global[$ "__mmapi_ext_absent"] == true) { return undefined; }
    try {
        __mmapi_ext_publish();  // framework-reads-exempt: the generated registry may be absent
    } catch (err) {
        global.__mmapi_ext_absent = true;
        return undefined;
    }
    return global[$ name];
}

// This returns the ordinal a symbol holds in a point. It is undefined when the
// point or the symbol is absent, and when the install has no registry.
function mmapi_ext_id(point, symbol) {
    var ids = __mmapi_ext_table("__mmapi_ext_id");
    if (ids == undefined) { return undefined; }
    var entries = ids[$ point];
    if (entries == undefined) { return undefined; }
    return entries[$ symbol];
}

// This returns the symbol behind an ordinal. It is undefined when the point or
// the ordinal is absent, and when the install has no registry.
function mmapi_ext_symbol(point, ordinal) {
    var symbols = __mmapi_ext_table("__mmapi_ext_symbol");
    if (symbols == undefined) { return undefined; }
    var entries = symbols[$ point];
    if (entries == undefined) { return undefined; }
    return entries[$ string(ordinal)];
}

// This returns every live ordinal for a point, ascending. The list is empty
// for an unknown point, and when the install has no registry.
function mmapi_ext_ids(point) {
    var lists = __mmapi_ext_table("__mmapi_ext_ids");
    if (lists == undefined) { return []; }
    var entries = lists[$ point];
    if (entries == undefined) { return []; }
    return entries;
}

// Is this ordinal a ledger vacancy, an extension symbol whose mod is not
// installed? The answer is false when the install has no registry.
function mmapi_ext_is_vacant(point, ordinal) {
    var vacant = __mmapi_ext_table("__mmapi_ext_vacant");
    if (vacant == undefined) { return false; }
    var entries = vacant[$ point];
    if (entries == undefined) { return false; }
    return entries[$ string(ordinal)] != undefined;
}
