namespace Garethp.ModsOfMistriaInstallerLib.Utils;

// MOMI addresses every game file as "assets/<rel>". Builds up to 1.0.8 store the
// archive entries under that prefix; 1.0.9 and later store them at the archive
// root ("gml/...", "fiddle/..."). Only the two archive readers and writers
// translate, so everything above them keeps the "assets/" names.
public static class ArchiveLayout
{
    private const string Root = "assets/";

    // Unprefixed only for a filled archive with nothing under "assets/" (the 1.0.9 root).
    // An empty one stays prefixed, the layout MOMI has always written.
    public static bool IsPrefixed(IEnumerable<string> entryNames)
    {
        var names = entryNames.ToList();
        return names.Count == 0 || names.Any(n => n.StartsWith(Root, StringComparison.Ordinal));
    }

    public static string ToEntry(string name, bool prefixed) =>
        !prefixed && name.StartsWith(Root, StringComparison.Ordinal) ? name[Root.Length..] : name;

    public static string ToName(string entry, bool prefixed) => prefixed ? entry : Root + entry;
}
