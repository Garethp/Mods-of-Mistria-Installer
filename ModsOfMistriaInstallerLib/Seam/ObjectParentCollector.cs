namespace Garethp.ModsOfMistriaInstallerLib.Seam;

// Collects, from the engine's own GML, the objects that other objects sit
// under. The runtime cannot list its objects, and a live instance names its
// own object and never the one above it, so the debug agent cannot find a
// parent by looking at what is alive. An object names its parent where it is
// created, in the form object_create("<name>", object_reserve("<parent>"), ...),
// and the parent's name is read from there.
//
// That spelling alone is read. An object created with its name or its parent
// given another way contributes nothing. What the list cannot hold is a parent
// the engine's GML never creates an object under, such as one a mod alone
// defines.
public static class ObjectParentCollector
{
    // Every parent named in the source's engine tree, ordinal-sorted. The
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

    // The parents named in one source text, added to `names`. A parent's name
    // is taken only when it is spelled like an identifier, so it can be written
    // into a string literal as it stands.
    public static void CollectFrom(string source, ISet<string> names)
    {
        var tokens = GmlScanner.Tokenize(source);
        for (var i = 0; i + 7 < tokens.Count; i++)
        {
            if (!IsWord(source, tokens[i], "object_create")) continue;
            if (!IsChar(source, tokens[i + 1], '(')) continue;
            if (source[tokens[i + 2].Start] != '"') continue;
            if (!IsChar(source, tokens[i + 3], ',')) continue;
            if (!IsWord(source, tokens[i + 4], "object_reserve")) continue;
            if (!IsChar(source, tokens[i + 5], '(')) continue;
            if (source[tokens[i + 6].Start] != '"') continue;
            if (!IsChar(source, tokens[i + 7], ')')) continue;

            var parent = tokens[i + 6];
            var inner = source.AsSpan(parent.Start + 1, Math.Max(0, parent.End - parent.Start - 2));
            if (IsName(inner)) names.Add(inner.ToString());
        }
    }

    private static bool IsWord(string source, GmlToken token, string word) =>
        source.AsSpan(token.Start, token.End - token.Start).SequenceEqual(word);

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
