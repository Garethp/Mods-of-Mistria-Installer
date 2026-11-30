// Guard dispatch: false vetoes, everything else allows, and the first veto
// short-circuits.
//
// A guard that returns nothing has declined, and declining allows. That is
// protocol, and it is what this file pins. If a guard that declines ever starts
// reading as a veto, the game silently stops letting players do things.

function g_allow(ctx)   { return true; }
function g_veto(ctx)    { return false; }
function g_undef(ctx)   { return undefined; }
function g_nothing(ctx) { }              // implicit undefined
function g_number(ctx)  { return 1; }     // not false → allow
function g_zero(ctx)    { return 0; }     // int64 zero → allows (see below)
function g_fzero(ctx)   { return 0.0; }   // float zero → allows (see below)
function g_empty(ctx)   { return ""; }    // allows

function g_a(ctx) { global.g_log += "a"; return true; }
function g_b(ctx) { global.g_log += "b"; return false; }
function g_c(ctx) { global.g_log += "c"; return true; }

deq("no guards allows", mmapi_check_guards("g.none", undefined), true);

mmapi_guard("g.allow", g_allow);
deq("a guard returning true allows", mmapi_check_guards("g.allow", undefined), true);

mmapi_guard("g.veto", g_veto);
deq("a guard returning false vetoes", mmapi_check_guards("g.veto", undefined), false);

mmapi_guard("g.undef", g_undef);
deq("a guard returning undefined allows", mmapi_check_guards("g.undef", undefined), true);

mmapi_guard("g.nothing", g_nothing);
deq("a guard that returns nothing at all allows (declining is not vetoing)",
    mmapi_check_guards("g.nothing", undefined), true);

mmapi_guard("g.number", g_number);
deq("a non-zero number allows", mmapi_check_guards("g.number", undefined), true);

// A zero does not veto. `==` compares a boolean with a number as numbers, so a
// bare `result == false` is true for 0 (typeof int64) and for 0.0 (typeof
// number), and a guard returning a stray zero would block the player silently.
// The dispatcher tests the type first. Both zero widths are pinned, since they
// are separate types and a test that excludes one has to name both.
mmapi_guard("g.zero", g_zero);
deq("an int64 zero allows - only a real boolean false vetoes",
    mmapi_check_guards("g.zero", undefined), true);

mmapi_guard("g.fzero", g_fzero);
deq("a float zero allows too (typeof 0.0 is `number`, not `int64`)",
    mmapi_check_guards("g.fzero", undefined), true);

// A text never vetoes either, since it is not a boolean.
mmapi_guard("g.empty", g_empty);
deq("an empty string allows", mmapi_check_guards("g.empty", undefined), true);

// A real false vetoes behind an allowing guard too, where a veto test that
// excluded too much would be quietest.
function g_true_then_false_a(ctx) { return true; }
mmapi_guard("g.stillvetoes", g_true_then_false_a);
mmapi_guard("g.stillvetoes", g_veto);
deq("a real false vetoes behind an allowing guard",
    mmapi_check_guards("g.stillvetoes", undefined), false);

// Short-circuit: b vetoes, so c must never run.
global.g_log = "";
mmapi_guard("g.short", g_a);
mmapi_guard("g.short", g_b);
mmapi_guard("g.short", g_c);
deq("the check vetoes", mmapi_check_guards("g.short", undefined), false);
deq("  and short-circuited at the first veto (c never ran)", global.g_log, "ab");

// A veto anywhere wins, even behind an allowing guard.
global.g_log = "";
mmapi_guard("g.late", g_a);
mmapi_guard("g.late", g_c);
mmapi_guard("g.late", g_b);
deq("a late veto still vetoes", mmapi_check_guards("g.late", undefined), false);
deq("  and every guard before it ran", global.g_log, "acb");

// Kind isolation: only guard records dispatch here.
function g_event_impostor(ctx) { global.g_impostor = true; }
global.g_impostor = false;
mmapi_guard("g.mixed", g_veto);
mmapi_on("g.mixed", g_event_impostor);
deq("check_guards dispatches only guard-kind records",
    mmapi_check_guards("g.mixed", undefined), false);
dcheck("  and left the event record alone", global.g_impostor == false);
