namespace Garethp.ModsOfMistriaInstallerLib.SpriteTags;

// The names the game accepts inside outfit and tool tags. The game checks a
// tag when it loads, and a tag with a name it does not know costs the sprite
// every link it carries, so MOMI refuses such a link before writing it.
//
// Each list keeps the game's own order.
public static class SpriteTagNames
{
    public static readonly IReadOnlyList<string> Slots =
    [
        "base_arm_left", "base_arm_right", "base_chest", "base_head", "base_legs",
        "sleeve_right", "sleeve_left", "tool", "tool_effect", "hair_mid", "hair_back", "held_item",
        "eyes", "feet", "legs", "torso", "waist",
        "base_effect", "face_gear", "face", "facial_hair", "head_gear",
        "back_gear", "hair_front", "head_gear_back", "legs_top", "baby_back",
    ];

    public static readonly IReadOnlyList<string> Attachments =
    [
        "tool", "tool_effect", "tool_effect_critical", "tool_effect_fire", "tool_effect_fire_outline",
        "tool_effect_ice", "tool_effect_ice_outline", "tool_effect_venom", "tool_effect_venom_outline",
    ];

    public static readonly IReadOnlyList<string> Animations =
    [
        "idle", "blink", "walk", "run", "pickup", "throw", "jump", "combo1", "combo2", "combo3",
        "down_attack", "spellcast_start", "spellcast_loop", "spellcast_end", "hurt", "hurt_blink",
        "eyes_closed", "water", "axe", "charge_hoe", "till", "sow", "shovel", "net", "saw",
        "fish_cast", "fish_bite", "fish_reel", "action", "swim_idle", "swim", "submerge", "emerge",
        "swim_celebrate", "celebrate", "eat", "identify", "kiss", "sneeze", "sweat", "tired", "cold",
        "sleep_start", "sleep_loop", "sleep_end", "sit", "sit_celebrate", "ride", "ride_walk",
        "ride_run", "ride_jump", "faint",
    ];

    // The game's direction list also names west, but a tool tag refuses it.
    // The game draws a west facing tool by mirroring the east one.
    public static readonly IReadOnlyList<string> Directions = ["east", "north", "south"];

    private static readonly HashSet<string> SlotSet = new(Slots, StringComparer.Ordinal);
    private static readonly HashSet<string> AttachmentSet = new(Attachments, StringComparer.Ordinal);
    private static readonly HashSet<string> AnimationSet = new(Animations, StringComparer.Ordinal);
    private static readonly HashSet<string> DirectionSet = new(Directions, StringComparer.Ordinal);

    // Returns why the game would refuse this link, or null when it would accept it.
    public static string? Problem(SpriteLink link)
    {
        if (string.IsNullOrWhiteSpace(link.Source))
            return "it names no sprite to carry it";

        return link.Kind switch
        {
            SpriteLinkKind.Outline or SpriteLinkKind.Shadow => string.IsNullOrWhiteSpace(link.Parts[0])
                ? "it names no target sprite"
                : null,
            _ => PartsProblem(link.KindName, link.Parts),
        };
    }

    // Returns why the game would refuse a tag already on a sprite, or null
    // when it would accept it. The game passes over a tag with no "=".
    public static string? TagProblem(string tag)
    {
        var equals = tag.IndexOf('=');
        if (equals < 0) return null;

        var kind = tag[..equals];
        var value = tag[(equals + 1)..];
        return kind switch
        {
            "outline" or "shadow" => value.Length == 0 ? "it names no target" : null,
            "outfit" or "tool" => PartsProblem(kind, value.Split(',')),
            _ => $"the game knows no tag kind '{kind}'",
        };
    }

    private static string? PartsProblem(string kind, IReadOnlyList<string> parts)
    {
        if (kind == "outfit")
        {
            if (parts.Count != 2) return "an outfit tag takes an outfit and a slot";
            return NameProblem("outfit", parts[0])
                   ?? (SlotSet.Contains(parts[1]) ? null : $"the game knows no outfit slot '{parts[1]}'");
        }

        if (parts.Count != 4) return "a tool tag takes a tool, an attachment, an animation and a direction";
        if (NameProblem("tool", parts[0]) is { } toolProblem) return toolProblem;
        if (!AttachmentSet.Contains(parts[1])) return $"the game knows no tool attachment '{parts[1]}'";
        if (!AnimationSet.Contains(parts[2])) return $"the game knows no animation '{parts[2]}'";
        if (parts[3] == "west")
            return "the game takes no west tool tag and draws west by mirroring east";
        return DirectionSet.Contains(parts[3]) ? null : $"the game knows no direction '{parts[3]}'";
    }

    // An outfit or tool name is the mod's own, so only the characters that
    // would change how the game splits the tag are refused.
    private static string? NameProblem(string what, string name)
    {
        if (string.IsNullOrWhiteSpace(name)) return $"it names no {what}";
        return name.Contains(',') || name.Contains('=')
            ? $"the {what} name '{name}' holds a ',' or '=', which the game reads as a separator"
            : null;
    }
}
