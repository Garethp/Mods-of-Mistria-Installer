// The cost of a quote. The engine walks to a character from the start of its
// text, so a quote that reads a long text one character at a time costs the
// square of the text's length. The quote searches a long text instead. This
// body quotes one text of over two million characters, and the test that runs
// it holds the run to a time that only a cost that grows with the length
// meets.

var qc_piece = "abcdefghij klmnopqrs tuvwxyz 0123456789 ";
var qc_text = qc_piece;
while (string_length(qc_text) < 2000000) { qc_text += qc_text; }
var qc_quoted = __mmapi_debug_json_quote(qc_text);
deq("a very long text is quoted whole", string_length(qc_quoted), string_length(qc_text) + 2);
// The second quote ends in a control character, so the timed run also covers
// the search and the rewrite.
var qc_esc = json_parse("\"\\u001b\"");
qc_quoted = __mmapi_debug_json_quote(qc_text + qc_esc);
deq("  and one that ends in a control character has it written as its code", string_copy(qc_quoted, string_length(qc_quoted) - 6, 7), "\\u001b\"");
