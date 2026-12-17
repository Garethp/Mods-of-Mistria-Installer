using Garethp.ModsOfMistriaInstallerLib.Generator;
using Garethp.ModsOfMistriaInstallerLib.ModTypes;
using Garethp.ModsOfMistriaInstallerLib.Operations;
using Garethp.ModsOfMistriaInstallerLib.SpriteTags;
using Garethp.ModsOfMistriaInstallerLib.Utils;
using Tomlyn;
using Tomlyn.Model;
using Toml = Garethp.ModsOfMistriaInstallerLib.Utils.Toml;

namespace Garethp.ModsOfMistriaInstallerLib.Installer;

// Turns a mod's furniture content into game data. Each section of a
// momi/furniture/*.toml definition becomes an item in
// fiddle/items/furniture/<file>.toml and an object prototype in
// fiddle/object_prototypes/furniture.toml. The compact layout merges the
// tables under momi/furniture/items into fiddle/items/furniture/<file>.toml
// and the tables under momi/furniture/objects into
// fiddle/object_prototypes/furniture.toml.
//
// Links between sprites go into the GeneratedInformation, and the install
// writes them as tags on the source sprites' metas once every mod has placed
// its sprites. An item icon links to its outline sprite, and a definition
// whose mask image is present links its mask sprite to its shadow sprite.
public class FurnitureInstaller(
    Dictionary<string, string> fileNameUidMapping,
    IFileModifier fileModifier)
    : Installer(fileNameUidMapping)
{
    public override void Install(
        IMod mod, 
        GeneratedInformation generatedInformation,
        Action<string, string> reportStatus
    ) {
        InstallLegacyDefinitions(mod, generatedInformation, reportStatus);
        InstallCompactItemFiles(mod, reportStatus);
        InstallCompactObjectFiles(mod, reportStatus);
        InstallCompactOutlines(mod, generatedInformation, reportStatus);
    }


    private void InstallLegacyDefinitions(
        IMod mod,
        GeneratedInformation generatedInformation,
        Action<string, string> reportStatus)
    {
        if (!mod.HasFilesInFolder("momi/furniture", ".toml"))
            return;

        foreach (var entry in mod.GetFilesInFolder("momi/furniture", ".toml"))
        {
            var relPath = OutfitGenerator.Relativize(mod, entry);
            var content = mod.ReadFile(relPath);
            if (string.IsNullOrWhiteSpace(content)) continue;

            var sourceFileName = Path.GetFileNameWithoutExtension(relPath);
            foreach (var (_, def) in FurnitureDefinition.ParseAll(content, sourceFileName))
            {
                var hasMask = mod.FileExists(
                    $"animations/Placeables/Furniture/{def.Sprite}_mask.png");
                RegisterOutline(generatedInformation, def.IconSprite, def.OutlineSprite);
                if (hasMask) RegisterShadow(generatedInformation, def.MaskSprite, def.ShadowSprite);
                InstallItemFiddle(def);
                InstallObjectPrototype(def);
                reportStatus($"Generated furniture data for: {def.Id}", "");
            }
        }
    }


    private static IEnumerable<string> FindTomlsRecursive(IMod mod, string folder)
    {
        var prefix = folder + "/";
        return mod.GetAllFiles(".toml")
            .Select(p => OutfitGenerator.Relativize(mod, p))
            .Where(p => p.Replace('\\', '/').StartsWith(prefix, StringComparison.OrdinalIgnoreCase));
    }

    private static void InstallCompactOutlines(
        IMod mod,
        GeneratedInformation generatedInformation,
        Action<string, string> reportStatus)
    {
        const string prefix = "momi/furniture/images/ui/";
        var outlinePngs = mod.GetAllFiles(".png")
            .Select(p => OutfitGenerator.Relativize(mod, p))
            .Where(p =>
            {
                var norm = p.Replace('\\', '/');
                return norm.StartsWith(prefix, StringComparison.OrdinalIgnoreCase)
                    && Path.GetFileNameWithoutExtension(norm)
                        .EndsWith("_outline", StringComparison.OrdinalIgnoreCase);
            });

        foreach (var relPath in outlinePngs)
        {
            var outlineSprite = Path.GetFileNameWithoutExtension(relPath);
            var iconSprite    = outlineSprite[..^"_outline".Length];

            RegisterOutline(generatedInformation, iconSprite, outlineSprite);
            reportStatus($"Linked outline: {iconSprite} → {outlineSprite}", "");
        }
    }

    private void InstallCompactItemFiles(IMod mod, Action<string, string> reportStatus)
    {
        foreach (var relPath in FindTomlsRecursive(mod, "momi/furniture/items"))
        {
            var content = mod.ReadFile(relPath);
            if (string.IsNullOrWhiteSpace(content)) continue;

            TomlTable table;
            try { table = TomlSerializer.Deserialize<TomlTable>(content); }
            catch
            {
                reportStatus($"Skipping {relPath}: invalid TOML.", "");
                continue;
            }

            var setName = Path.GetFileNameWithoutExtension(relPath);
            var dest    = DestinationPath($"fiddle/items/furniture/{setName}.toml");
            MergeToml(dest, table);
            reportStatus($"Installed furniture items: {setName} ({table.Count} item(s))", "");
        }
    }

    private void InstallCompactObjectFiles(IMod mod, Action<string, string> reportStatus)
    {
        foreach (var relPath in FindTomlsRecursive(mod, "momi/furniture/objects"))
        {
            var content = mod.ReadFile(relPath);
            if (string.IsNullOrWhiteSpace(content)) continue;

            TomlTable table;
            try { table = TomlSerializer.Deserialize<TomlTable>(content); }
            catch
            {
                reportStatus($"Skipping {relPath}: invalid TOML.", "");
                continue;
            }

            var dest = DestinationPath("fiddle/object_prototypes/furniture.toml");
            MergeToml(dest, table);
            reportStatus($"Installed furniture prototypes from {Path.GetFileName(relPath)} ({table.Count} object(s))", "");
        }
    }


    // Links an item icon to the sprite the game draws as its outline.
    private static void RegisterOutline(
        GeneratedInformation generatedInformation, string iconSprite, string outlineSprite)
    {
        generatedInformation.SpriteLinks.Add(SpriteLink.Outline(iconSprite, outlineSprite));
    }

    // Links a sprite to the sprite the game draws as its shadow.
    private static void RegisterShadow(
        GeneratedInformation generatedInformation, string sprite, string shadowSprite)
    {
        generatedInformation.SpriteLinks.Add(SpriteLink.Shadow(sprite, shadowSprite));
    }

    // ── fiddle/items/furniture/<set>.toml ─────────────────────────────────────

    private void InstallItemFiddle(FurnitureDefinition def)
    {
        var dest = DestinationPath($"fiddle/items/furniture/{def.SourceFileName}.toml");

        var entry = new TomlTable
        {
            ["name"]        = def.Name,
            ["description"] = def.Description,
            ["icon_sprite"] = def.IconSprite,
            ["object"]      = def.Id,
        };

        if (def.StoreValue.HasValue)
            entry["value"] = new TomlTable
            {
                ["bin"]   = "self.recipe * 1.1",
                ["store"] = (long)def.StoreValue.Value,
            };

        if (def.RecipeKey is not null)
            entry["recipe_key"] = def.RecipeKey;

        if (def.Tags is not null)
            entry["tags"] = def.Tags;

        if (def.CraftingLevelRequirement.HasValue)
            entry["crafting_level_requirement"] = (long)def.CraftingLevelRequirement.Value;

        if (def.Recipe is not null)
            entry["recipe"] = def.Recipe;

        MergeToml(dest, new TomlTable { [def.Id] = entry });
    }

    // ── fiddle/object_prototypes/furniture.toml ───────────────────────────────

    private void InstallObjectPrototype(FurnitureDefinition def)
    {
        var dest = DestinationPath("fiddle/object_prototypes/furniture.toml");

        var entry = new TomlTable
        {
            ["size"]  = new TomlArray { (long)def.Size[0], (long)def.Size[1] },
            ["south"] = new TomlTable
            {
                ["sprite"] = def.SpringSprite,
                ["offset"] = new TomlArray { (long)def.ResolvedSouthOffsetX, (long)def.ResolvedSouthOffsetY },
            },
        };

        if (def.RuleGrid is not null)
            entry["rule_grid"] = def.RuleGrid;

        if (def.WindowTiles is not null)
            entry["window_tiles"] = def.WindowTiles;

        if (def.Formation is not null)
            entry["formation"] = def.Formation;

        MergeToml(dest, new TomlTable { [def.Id] = entry });
    }

    // ── Helpers ───────────────────────────────────────────────────────────────

    private void MergeToml(string destPath, TomlTable patch)
    {
        if (fileModifier.Exists(destPath))
        {
            var existing = TomlSerializer.Deserialize<TomlTable>(fileModifier.Read(destPath));
            MOMIOperations.MergeTomlTables(existing, patch);
            fileModifier.Write(destPath, TomlSerializer.Serialize(existing));
        }
        else
        {
            fileModifier.Write(destPath, TomlSerializer.Serialize(patch));
        }
    }
}
