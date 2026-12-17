using Garethp.ModsOfMistriaInstallerLib.Lang;
using Garethp.ModsOfMistriaInstallerLib.ModTypes;
using Garethp.ModsOfMistriaInstallerLib.SpriteTags;
using Newtonsoft.Json.Linq;

namespace Garethp.ModsOfMistriaInstallerLib.Generator;

// A mod may ship any of four animation data files. They name the outline of an
// item icon, the shadow of a sprite, the sprite drawn for each outfit slot and
// the sprite drawn for each tool frame. The game reads these relationships from
// the tags on each source sprite's meta file, so the generator turns each entry
// into a sprite link, and the files themselves are not merged into the archive.
[InformationGenerator(2)]
public class AnimationDataGenerator : IGenerator
{
    private enum DataFile
    {
        Outlines,
        Shadows,
        OutfitParts,
        Tools,
    }

    private static readonly Dictionary<string, DataFile> DataFiles = new(StringComparer.OrdinalIgnoreCase)
    {
        ["data_files/animation/outlines.json"] = DataFile.Outlines,
        ["data_files/animation/shadow_manifest.json"] = DataFile.Shadows,
        ["data_files/animation/player_asset_parts.json"] = DataFile.OutfitParts,
        ["data_files/animation/player_tools.json"] = DataFile.Tools,
    };

    // Tells whether a path relative to the mod names one of the animation data files.
    internal static bool IsAnimationDataFile(string relativePath) =>
        DataFiles.ContainsKey(relativePath.Replace('\\', '/'));

    public GeneratedInformation Generate(IMod mod)
    {
        var information = new GeneratedInformation();

        foreach (var (file, kind) in GetFiles(mod))
        {
            JObject root;
            try
            {
                root = JObject.Parse(mod.ReadFile(file));
            }
            catch (Exception)
            {
                // Validate reports a file that does not parse.
                continue;
            }

            Read(kind, root, information.SpriteLinks, _ => { });
        }

        return information;
    }

    public bool CanGenerate(IMod mod) => GetFiles(mod).Any();

    public Validation Validate(IMod mod)
    {
        var validation = new Validation();

        foreach (var (file, kind) in GetFiles(mod))
        {
            JObject root;
            try
            {
                root = JObject.Parse(mod.ReadFile(file));
            }
            catch (Exception e)
            {
                validation.AddError(mod, file, string.Format(Resources.CoreCouldNotParseFile, e.Message));
                continue;
            }

            Read(kind, root, [], message => validation.AddWarning(mod, file, message));
        }

        return validation;
    }

    // Turns one file's entries into links. The tool part order differs between
    // the file and the link, because the file nests the animation above the
    // attachment and the link takes the attachment first.
    private static void Read(DataFile kind, JObject root, List<SpriteLink> links, Action<string> report)
    {
        switch (kind)
        {
            case DataFile.Outlines:
                foreach (var (source, target) in SpriteNames(root, report))
                    links.Add(SpriteLink.Outline(source, target));
                break;

            case DataFile.Shadows:
                foreach (var (source, target) in SpriteNames(root, report))
                    links.Add(SpriteLink.Shadow(source, target));
                break;

            case DataFile.OutfitParts:
                foreach (var (outfit, slots) in Objects(root, "slots", report))
                foreach (var (slot, sprite) in SpriteNames(slots, report))
                    links.Add(SpriteLink.Outfit(sprite, outfit, slot));
                break;

            case DataFile.Tools:
                foreach (var (tool, animations) in Objects(root, "animations", report))
                foreach (var (animation, attachments) in Objects(animations, "attachments", report))
                foreach (var (attachment, directions) in Objects(attachments, "directions", report))
                foreach (var (direction, sprite) in SpriteNames(directions, report))
                    links.Add(SpriteLink.Tool(sprite, tool, attachment, animation, direction));
                break;
        }
    }

    // Yields each entry whose value is an object and reports every other entry.
    private static IEnumerable<(string Name, JObject Value)> Objects(JObject parent, string holds,
        Action<string> report)
    {
        foreach (var property in parent.Properties())
        {
            if (property.Value is JObject value)
                yield return (property.Name, value);
            else
                report(string.Format(Resources.CoreAnimationDataEntryNotObject, property.Path, holds));
        }
    }

    // Yields each entry whose value names a sprite and reports every entry
    // whose value is not a string. An empty name is a placeholder, and it is
    // passed over without a report.
    private static IEnumerable<(string Name, string Sprite)> SpriteNames(JObject parent, Action<string> report)
    {
        foreach (var property in parent.Properties())
        {
            if (property.Value.Type != JTokenType.String)
            {
                report(string.Format(Resources.CoreAnimationDataEntryNotSpriteName, property.Path));
                continue;
            }

            var sprite = property.Value.Value<string>()!;
            if (sprite.Length > 0) yield return (property.Name, sprite);
        }
    }

    // Lists the animation data files the mod ships, each with the path the mod
    // reads it by. It looks at every file the mod has, because the extension
    // is matched without regard to case as well.
    private static IEnumerable<(string File, DataFile Kind)> GetFiles(IMod mod)
    {
        foreach (var path in mod.GetAllFiles(""))
        {
            var file = RelativePath(mod, path);
            if (DataFiles.TryGetValue(file.Replace('\\', '/'), out var kind))
                yield return (file, kind);
        }
    }

    // Strips the mod's base path and keeps the path's own separators, so the
    // file is read by the name the mod listed it under.
    private static string RelativePath(IMod mod, string path)
    {
        var normalizedBase = mod.GetBasePath().Replace('\\', '/').TrimEnd('/') + '/';
        return path.Replace('\\', '/').StartsWith(normalizedBase, StringComparison.OrdinalIgnoreCase)
            ? path[normalizedBase.Length..]
            : path;
    }
}
