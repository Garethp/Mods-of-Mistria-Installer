namespace Garethp.ModsOfMistriaInstallerLib.Seam;

// Collects, from the engine's own GML, the names an instance variable could
// have. The runtime cannot list an instance's variables and reads one by its
// name, so the debug agent tries these names on an instance and keeps the ones
// that hold a value.
//
// A name is collected in three places, after a dot, as the target of a bare
// assignment, and as the literal key of the [$ ] accessor. The list is generous
// on purpose. A local or a struct field lands in it beside the real variables,
// and a name no instance holds costs the agent one read that comes back
// undefined. What the list cannot hold is a name the engine's GML never spells,
// such as one a mod alone gives an instance.
public static class InstanceNameCollector
{
    // Words that are never a variable's name. A bare assignment target is
    // checked against them, since a keyword can sit in front of an equals sign
    // only in broken source.
    private static readonly HashSet<string> Keywords = new(StringComparer.Ordinal)
    {
        "var", "static", "if", "else", "for", "while", "do", "repeat", "switch", "case", "default",
        "break", "continue", "return", "exit", "function", "new", "with", "try", "catch", "finally",
        "throw", "enum", "global", "self", "other", "true", "false", "undefined", "and", "or", "not",
        "xor", "mod", "div", "constructor", "delete",
    };

    // Every candidate name in the source's engine tree, ordinal-sorted. The
    // framework's own tree is skipped, and a file that is missing or not UTF-8
    // contributes nothing, since the staging pass is the one that reports it.
    public static IReadOnlyList<string> Collect(IPristineSource pristine)
    {
        SortedSet<string> names = new(StringComparer.Ordinal);
        foreach (var rel in pristine.GmlFiles())
        {
            if (rel.StartsWith(SeamStager.MmapiTreePrefix, StringComparison.Ordinal)) continue;

            var raw = pristine.Read(rel);
            if (raw is null) continue;

            string text;
            try
            {
                text = StagingText.Decode(raw);
            }
            catch (System.Text.DecoderFallbackException)
            {
                continue;
            }

            CollectFrom(text, names);
        }

        return names.ToList();
    }

    // The candidate names in one source text, added to `names`.
    public static void CollectFrom(string source, ISet<string> names)
    {
        var tokens = GmlScanner.Tokenize(source);
        for (var i = 0; i < tokens.Count; i++)
        {
            var token = tokens[i];
            var first = source[token.Start];

            // The literal key of the accessor, as in inst[$ "name"].
            if (first == '"')
            {
                if (i >= 2 && IsChar(source, tokens[i - 1], '$') && IsChar(source, tokens[i - 2], '['))
                {
                    var inner = source.AsSpan(token.Start + 1, Math.Max(0, token.End - token.Start - 2));
                    if (IsName(inner)) names.Add(inner.ToString());
                }

                continue;
            }

            if (!IsNameStart(first)) continue;

            var word = source.AsSpan(token.Start, token.End - token.Start);
            if (i > 0 && IsChar(source, tokens[i - 1], '.'))
            {
                names.Add(word.ToString());
                continue;
            }

            if (!IsAssignedAt(source, tokens, i + 1)) continue;
            if (i > 0 && IsDeclarator(source, tokens[i - 1])) continue;

            var name = word.ToString();
            if (!Keywords.Contains(name)) names.Add(name);
        }
    }

    // Whether an assignment operator starts at tokens[at]. The tokenizer gives
    // one token per symbol, so `=` must not be followed by another `=`, and a
    // compound operator is its symbol followed by `=`.
    private static bool IsAssignedAt(string source, List<GmlToken> tokens, int at)
    {
        if (at >= tokens.Count) return false;

        if (IsChar(source, tokens[at], '='))
            return at + 1 >= tokens.Count || !IsChar(source, tokens[at + 1], '=');

        if (at + 1 < tokens.Count && IsChar(source, tokens[at + 1], '=')
            && tokens[at].End - tokens[at].Start == 1
            && source[tokens[at].Start] is '+' or '-' or '*' or '/' or '%' or '|' or '&' or '^')
            return at + 2 >= tokens.Count || !IsChar(source, tokens[at + 2], '=');

        // The null-coalescing assignment, `??=`.
        return at + 2 < tokens.Count
               && IsChar(source, tokens[at], '?')
               && IsChar(source, tokens[at + 1], '?')
               && IsChar(source, tokens[at + 2], '=');
    }

    // `var` and `static` declare a local or a static, which is not a variable
    // of the instance.
    private static bool IsDeclarator(string source, GmlToken token)
    {
        var word = source.AsSpan(token.Start, token.End - token.Start);
        return word.SequenceEqual("var") || word.SequenceEqual("static");
    }

    private static bool IsChar(string source, GmlToken token, char c) =>
        token.End - token.Start == 1 && source[token.Start] == c;

    private static bool IsNameStart(char c) => c is '_' or (>= 'a' and <= 'z') or (>= 'A' and <= 'Z');

    private static bool IsName(ReadOnlySpan<char> text)
    {
        if (text.Length == 0 || !IsNameStart(text[0])) return false;
        foreach (var c in text)
            if (!(IsNameStart(c) || c is >= '0' and <= '9'))
                return false;
        return true;
    }
}
