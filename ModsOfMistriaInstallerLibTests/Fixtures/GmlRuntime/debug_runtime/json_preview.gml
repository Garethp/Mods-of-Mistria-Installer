// The bounded encoder. A value within the budget encodes exactly as the full
// encoder does, a value beyond it stops at the budget with a cut marker and the
// same prefix the full encoder would have produced, depth is capped the same
// way, and a method inside reports itself the same way. A display shows the
// encoder's word for a value it cannot encode without the quotes.

var small = { a: 1, b: "two", c: [true, false, undefined], d: { e: 2.5 } };
deq("a value within the budget encodes like the full encoder", __mmapi_debug_json_preview(small, 500), __mmapi_debug_safe_json(small));
deq("a primitive encodes alone", __mmapi_debug_json_preview("text", 10), "\"text\"");
deq("  and undefined is null", __mmapi_debug_json_preview(undefined, 10), "null");

var big = [];
for (var i = 0; i < 5000; i++) { array_push(big, { index: i, name: "entry_" + string(i) }); }
var cut = __mmapi_debug_json_preview(big, 120);
deq("a value beyond the budget stops at the budget", string_length(cut), 122);
deq("  with the cut marker at the end", string_copy(cut, 121, 2), "..");
deq("  and the prefix is the start of the full encoding", string_copy(cut, 1, 120), string_copy(__mmapi_debug_safe_json(big), 1, 120));

var nested = { l1: { l2: { l3: { l4: { l5: { l6: { l7: { l8: 1 } } } } } } } };
dcheck("depth is capped like the full encoder", string_pos("<max-depth>", __mmapi_debug_json_preview(nested, 500)) > 0);
deq("  so the two agree on a deep value", __mmapi_debug_json_preview(nested, 500), __mmapi_debug_safe_json(nested));

var holder = { fn: __mmapi_debug_json_preview };
dcheck("a method inside reports as unserializable", string_pos("<unserializable>", __mmapi_debug_json_preview(holder, 100)) > 0);

// What a display makes of an encoding. The encoder's own words are JSON
// strings, and a display shows them bare, so that quotes there mean a text.
deq("a method alone encodes as the word in quotes", __mmapi_debug_safe_json(holder.fn), "\"<unserializable>\"");
deq("  and a display shows the word bare", __mmapi_debug_display_text(holder.fn, __mmapi_debug_safe_json(holder.fn)), "<unserializable>");
deq("a text that holds the same word keeps its quotes", __mmapi_debug_display_text("<unserializable>", __mmapi_debug_safe_json("<unserializable>")), "\"<unserializable>\"");
deq("an encode that failed shows its word bare", __mmapi_debug_display_text(holder.fn, "\"<error>\""), "<error>");
deq("an infinity shows bare", __mmapi_debug_display_text(infinity, __mmapi_debug_safe_json(infinity)), "Infinity");
deq("  and so does its negative", __mmapi_debug_display_text(-infinity, __mmapi_debug_safe_json(-infinity)), "-Infinity");
deq("a text that says Infinity keeps its quotes", __mmapi_debug_display_text("Infinity", "\"Infinity\""), "\"Infinity\"");
var not_a_number = sqrt(-1);
deq("a number that is not one encodes as the word in quotes", __mmapi_debug_safe_json(not_a_number), "\"NaN\"");
deq("  inside a container too", __mmapi_debug_safe_json({ held: not_a_number }), "{\"held\":\"NaN\"}");
deq("  and the bounded encoder writes it the same way", __mmapi_debug_json_preview(not_a_number, 10), "\"NaN\"");
deq("  and a display shows the word bare", __mmapi_debug_display_text(not_a_number, __mmapi_debug_safe_json(not_a_number)), "NaN");
deq("a text that says NaN keeps its quotes", __mmapi_debug_display_text("NaN", "\"NaN\""), "\"NaN\"");
deq("a number is shown as the encoder wrote it", __mmapi_debug_display_text(36, __mmapi_debug_safe_json(36)), "36");
deq("a word inside a container stays as the encoder wrote it", __mmapi_debug_display_text(holder, __mmapi_debug_safe_json(holder)), __mmapi_debug_safe_json(holder));

// -- a control character in a text ----------------------------------------------
// JSON allows no control character inside a string. The encoder writes a line
// break, a return, and a tab as their letters, and any other as its code, so
// one such text does not make a whole file unreadable to a strict parser. The
// text here comes out of a parse, since the engine has no way to write such a
// character in code.
var jp_raw = json_parse("{ \"s\": \"a\\u001bb\\u0001\" }").s;
deq("a text can hold a control character", ord(string_char_at(jp_raw, 2)), 27);
var jp_quoted = __mmapi_debug_json_quote(jp_raw);
deq("the encoder writes it as its code", jp_quoted, "\"a\\u001bb\\u0001\"");
var jp_clean = true;
for (var jp = 1; jp <= string_length(jp_quoted); jp++) {
    if (ord(string_char_at(jp_quoted, jp)) < 32) { jp_clean = false; }
}
dcheck("  and leaves none raw", jp_clean);
dcheck("  and the text reads back as it was", json_parse("{ \"s\": " + jp_quoted + " }").s == jp_raw);
dcheck("  inside a value as well", string_pos("\\u001b", __mmapi_debug_safe_json({ note: jp_raw })) > 0);
deq("a quote and a backslash are each written with a backslash before it", __mmapi_debug_json_quote("plain \"q\" C:\\dir"), "\"plain \\\"q\\\" C:\\\\dir\"");
deq("  and a line break and a tab are written as their letters", __mmapi_debug_json_quote("a\nb\tc"), "\"a\\nb\\tc\"");
// A short text is read one character at a time and a longer one is searched.
// Both write the same thing.
var jp_esc = string_char_at(jp_raw, 2);
var jp_long = "";
for (var jl = 0; jl < 40; jl++) { jp_long += "0123456789"; }
deq("a long text with none is quoted as it is", __mmapi_debug_json_quote(jp_long), "\"" + jp_long + "\"");
deq("  and one with a control character at its end writes it as its code", __mmapi_debug_json_quote(jp_long + jp_esc), "\"" + jp_long + "\\u001b\"");
deq("  and at its start", __mmapi_debug_json_quote(jp_esc + jp_long), "\"\\u001b" + jp_long + "\"");
deq("  and one that holds the same one twice has both written", __mmapi_debug_json_quote(jp_long + jp_esc + "a" + jp_esc), "\"" + jp_long + "\\u001ba\\u001b\"");
var jp_edge = "abcdefghijklmnopqrstuvw";
deq("the longest text that is read by the character writes its last one as its code", __mmapi_debug_json_quote(jp_edge + jp_esc), "\"" + jp_edge + "\\u001b\"");
deq("  and so does the shortest that is searched", __mmapi_debug_json_quote(jp_edge + "x" + jp_esc), "\"" + jp_edge + "x\\u001b\"");
// Every control character there is, in a short text and in a long one.
var jp_digits = "0123456789abcdef";
var jp_all = true;
for (var jc = 0; jc < 32; jc++) {
    var jp_code = "\\u00" + string_char_at(jp_digits, floor(jc / 16) + 1) + string_char_at(jp_digits, (jc % 16) + 1);
    var jp_one = json_parse("\"" + jp_code + "\"");
    var jp_want = jp_code;
    if (jc == 9) { jp_want = "\\t"; }
    if (jc == 10) { jp_want = "\\n"; }
    if (jc == 13) { jp_want = "\\r"; }
    if (__mmapi_debug_json_quote("k" + jp_one + "k") != "\"k" + jp_want + "k\"") { jp_all = false; }
    if (__mmapi_debug_json_quote(jp_long + jp_one + "k") != "\"" + jp_long + jp_want + "k\"") { jp_all = false; }
}
dcheck("each of the thirty two control characters is written as its code or its letter, in a short text and in a long one", jp_all);
