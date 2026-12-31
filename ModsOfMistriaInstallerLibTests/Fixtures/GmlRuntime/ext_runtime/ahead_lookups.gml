// The extension registry answers the same on either side of the generated
// file. This body is a mod whose file runs ahead of the framework's files and
// of the generated file. The test runs those next, and then after_registry.gml.

deq("ahead of the generated file a symbol's ordinal is known", mmapi_ext_id("status_effect", "moda_tired"), 18);
deq("  an ordinal's symbol is known", mmapi_ext_symbol("status_effect", 18), "moda_tired");
var er_ahead_ids = mmapi_ext_ids("status_effect");
deq("  the point lists one live ordinal", array_length(er_ahead_ids), 1);
deq("  which is the registered one", er_ahead_ids[0], 18);
deq("a symbol nobody registered has no ordinal", mmapi_ext_id("status_effect", "nobody"), undefined);
deq("a point nobody extends gives no ordinal", mmapi_ext_id("nowhere", "moda_tired"), undefined);
deq("  gives no symbol", mmapi_ext_symbol("nowhere", 18), undefined);
deq("  and lists nothing", array_length(mmapi_ext_ids("nowhere")), 0);
deq("an ordinal whose mod is gone is vacant", mmapi_ext_is_vacant("status_effect", 17), true);
deq("  a live ordinal is not", mmapi_ext_is_vacant("status_effect", 18), false);
deq("  and neither is an ordinal of a point nobody extends", mmapi_ext_is_vacant("nowhere", 17), false);
