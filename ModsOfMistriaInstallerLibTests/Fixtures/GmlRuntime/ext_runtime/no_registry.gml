// An install with no registration and no vacancy has no generated registry
// file. The lookups and the vacancy query are safe to call there, and they
// answer as an empty registry does.

deq("with no registry a symbol has no ordinal", mmapi_ext_id("status_effect", "moda_tired"), undefined);
deq("  an ordinal has no symbol", mmapi_ext_symbol("status_effect", 18), undefined);
deq("  a point lists nothing", array_length(mmapi_ext_ids("status_effect")), 0);
deq("  and no ordinal is vacant", mmapi_ext_is_vacant("status_effect", 17), false);
