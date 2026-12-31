// This body runs after ahead_lookups.gml, the framework's files and the
// generated registry file. A mod whose file runs here gets the answers the mod
// ahead of them got.

deq("after the generated file a symbol's ordinal is known", mmapi_ext_id("status_effect", "moda_tired"), 18);
deq("  an ordinal's symbol is known", mmapi_ext_symbol("status_effect", 18), "moda_tired");
var er_after_ids = mmapi_ext_ids("status_effect");
deq("  the point lists one live ordinal", array_length(er_after_ids), 1);
deq("  which is the registered one", er_after_ids[0], 18);
deq("an ordinal whose mod is gone is vacant", mmapi_ext_is_vacant("status_effect", 17), true);
deq("  and it has no symbol among the live ones", mmapi_ext_symbol("status_effect", 17), undefined);
deq("a live ordinal is not vacant", mmapi_ext_is_vacant("status_effect", 18), false);
