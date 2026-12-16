namespace Garethp.ModsOfMistriaInstallerLib.SpriteTags;

// The kinds of link the game reads from the tags on a sprite's meta file.
public enum SpriteLinkKind
{
    Outline,
    Shadow,
    Outfit,
    Tool,
}

// One link between sprites, written as a tag on the source sprite's meta.
// An outline or shadow link names its target sprite, and the writer turns that
// name into the target's id. An outfit or tool link carries its parts in the
// order the tag takes them.
public sealed class SpriteLink
{
    public SpriteLinkKind Kind { get; }

    // Names the sprite whose meta carries the tag.
    public string Source { get; }

    public IReadOnlyList<string> Parts { get; }

    private SpriteLink(SpriteLinkKind kind, string source, IReadOnlyList<string> parts)
    {
        Kind = kind;
        Source = source;
        Parts = parts;
    }

    // Links an item icon to the sprite drawn as its outline.
    public static SpriteLink Outline(string source, string target) =>
        new(SpriteLinkKind.Outline, source, [target]);

    // Links a sprite to the sprite drawn as its shadow.
    public static SpriteLink Shadow(string source, string target) =>
        new(SpriteLinkKind.Shadow, source, [target]);

    // Links a player sprite to the outfit and slot it is drawn for.
    public static SpriteLink Outfit(string source, string outfit, string slot) =>
        new(SpriteLinkKind.Outfit, source, [outfit, slot]);

    // Links a tool sprite to the tool, attachment, animation and direction it
    // is drawn for. The tool is the item id of the tool item.
    public static SpriteLink Tool(string source, string tool, string attachment, string animation,
        string direction) =>
        new(SpriteLinkKind.Tool, source, [tool, attachment, animation, direction]);

    // Gives the tag's kind as the game spells it, which is the text before the "=".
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

// A link together with the mod it came from, so a problem with it is reported
// on that mod.
public sealed record SpriteLinkEntry(string Owner, SpriteLink Link);
