using Garethp.ModsOfMistriaInstallerLib.Lang;
using Garethp.ModsOfMistriaInstallerLib.ModTypes;
using Garethp.ModsOfMistriaInstallerLib.SpriteTags;
using Newtonsoft.Json.Linq;

namespace Garethp.ModsOfMistriaInstallerLib.Generator;

// Turns a mod's animation data files (outlines, shadows, outfit parts, tools) into
// sprite links, which are written as tags. The files themselves are not installed.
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

    // The tools file nests the animation above the attachment, and a tool link takes the attachment first.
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

    // An empty sprite name is a placeholder and is skipped without a warning.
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

    // Every file is checked, because the extension matches in any case.
    private static IEnumerable<(string File, DataFile Kind)> GetFiles(IMod mod)
    {
        foreach (var path in mod.GetAllFiles(""))
        {
            var file = RelativePath(mod, path);
            if (DataFiles.TryGetValue(file.Replace('\\', '/'), out var kind))
                yield return (file, kind);
        }
    }

    // Keeps the mod's own separators so the file reads back by its listed name.
    private static string RelativePath(IMod mod, string path)
    {
        var normalizedBase = mod.GetBasePath().Replace('\\', '/').TrimEnd('/') + '/';
        return path.Replace('\\', '/').StartsWith(normalizedBase, StringComparison.OrdinalIgnoreCase)
            ? path[normalizedBase.Length..]
            : path;
    }
}
