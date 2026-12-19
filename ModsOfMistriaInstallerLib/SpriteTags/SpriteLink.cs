namespace Garethp.ModsOfMistriaInstallerLib.SpriteTags;

public enum SpriteLinkKind
{
    Outline,
    Shadow,
    Outfit,
    Tool,
}

// One link, written as a tag on the source sprite's meta. An outline or shadow
// target is a sprite name that the writer turns into the sprite's id.
public sealed class SpriteLink
{
    public SpriteLinkKind Kind { get; }

    public string Source { get; }

    public IReadOnlyList<string> Parts { get; }

    private SpriteLink(SpriteLinkKind kind, string source, IReadOnlyList<string> parts)
    {
        Kind = kind;
        Source = source;
        Parts = parts;
    }

    public static SpriteLink Outline(string source, string target) =>
        new(SpriteLinkKind.Outline, source, [target]);

    public static SpriteLink Shadow(string source, string target) =>
        new(SpriteLinkKind.Shadow, source, [target]);

    public static SpriteLink Outfit(string source, string outfit, string slot) =>
        new(SpriteLinkKind.Outfit, source, [outfit, slot]);

    // The tool is the tool item's id.
    public static SpriteLink Tool(string source, string tool, string attachment, string animation,
        string direction) =>
        new(SpriteLinkKind.Tool, source, [tool, attachment, animation, direction]);

    public string KindName => KindNameOf(Kind);

    public static string KindNameOf(SpriteLinkKind kind) => kind switch
    {
        SpriteLinkKind.Outline => "outline",
        SpriteLinkKind.Shadow => "shadow",
        SpriteLinkKind.Outfit => "outfit",
        SpriteLinkKind.Tool => "tool",
        _ => throw new ArgumentOutOfRangeException(nameof(kind), kind, null),
    };

    public override string ToString() => $"{KindName} link on '{Source}' ({string.Join(", ", Parts)})";
}

// A link with the mod it came from, so problems are reported on that mod.
public sealed record SpriteLinkEntry(string Owner, SpriteLink Link);
