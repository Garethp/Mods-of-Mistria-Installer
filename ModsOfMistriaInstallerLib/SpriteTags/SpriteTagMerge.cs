namespace Garethp.ModsOfMistriaInstallerLib.SpriteTags;

// Merges tags by kind. A new outline or shadow replaces the old one, and every
// other tag is added once.
public static class SpriteTagMerge
{
    private static readonly HashSet<string> SingleKinds = new(["outline", "shadow"], StringComparer.Ordinal);

    public static string? KindOf(string tag)
    {
        var equals = tag.IndexOf('=');
        return equals < 0 ? null : tag[..equals];
    }

    public static bool Add(List<string> tags, string tag)
    {
        var kind = KindOf(tag);
        if (kind is not null && SingleKinds.Contains(kind))
        {
            var sameKind = tags.Where(t => KindOf(t) == kind).ToList();
            if (sameKind.Count == 1 && sameKind[0] == tag) return false;

            tags.RemoveAll(t => KindOf(t) == kind);
            tags.Add(tag);
            return true;
        }

        if (tags.Contains(tag)) return false;
        tags.Add(tag);
        return true;
    }

    // A null incoming list leaves the existing tags unchanged.
    public static List<string>? Merge(List<string>? existing, List<string>? incoming)
    {
        if (incoming is null) return existing;

        var merged = existing is null ? [] : new List<string>(existing);
        foreach (var tag in incoming) Add(merged, tag);
        return merged;
    }
}
