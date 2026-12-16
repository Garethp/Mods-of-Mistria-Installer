namespace Garethp.ModsOfMistriaInstallerLib.SpriteTags;

// Merges tags into a sprite's tag list by kind. A sprite has at most one
// outline and one shadow, so a new tag of either kind replaces the old one.
// A sprite may be drawn for several outfits or tools, so those tags add.
// Every other tag is kept as it is.
public static class SpriteTagMerge
{
    private static readonly HashSet<string> SingleKinds = new(["outline", "shadow"], StringComparer.Ordinal);

    // Returns the text before the "=", or null for a tag without one.
    public static string? KindOf(string tag)
    {
        var equals = tag.IndexOf('=');
        return equals < 0 ? null : tag[..equals];
    }

    // Adds one tag and returns whether the list changed.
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

    // Returns the existing list with every incoming tag added in order. A
    // null incoming list leaves the existing one as it is.
    public static List<string>? Merge(List<string>? existing, List<string>? incoming)
    {
        if (incoming is null) return existing;

        var merged = existing is null ? [] : new List<string>(existing);
        foreach (var tag in incoming) Add(merged, tag);
        return merged;
    }
}
