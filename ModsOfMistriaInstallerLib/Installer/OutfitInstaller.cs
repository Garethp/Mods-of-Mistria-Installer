using Garethp.ModsOfMistriaInstallerLib.Generator;
using Garethp.ModsOfMistriaInstallerLib.Models;
using Garethp.ModsOfMistriaInstallerLib.Models.MOMI;
using Garethp.ModsOfMistriaInstallerLib.ModTypes;
using Garethp.ModsOfMistriaInstallerLib.SpriteTags;
using Garethp.ModsOfMistriaInstallerLib.Utils;
using Tomlyn;
using Tomlyn.Model;

namespace Garethp.ModsOfMistriaInstallerLib.Installer;

// Processes momi/outfit/*.toml compact definitions and produces the data-layer
// content that ImageInstaller and TOMLInstaller cannot reach through virtual
// files. Each outfit gets one [id] entry in fiddle/player_assets.toml, an
// outline link from its item icon to the icon's outline sprite, and an outfit
// link from each of its player sprites to the outfit and slot the sprite is
// drawn for.
public class OutfitInstaller(
    Dictionary<string, string> fileNameUidMapping,
    IFileModifier _fileModifier)
    : Installer(fileNameUidMapping)
{
    public override void Install(
        IMod mod, 
        GeneratedInformation generatedInformation,
        Action<string, string> reportStatus
    ) {
        if (!mod.HasFilesInFolder("momi/outfit", ".toml"))
            return;

        foreach (var entry in mod.GetFilesInFolder("momi/outfit", ".toml"))
        {
            var relPath = OutfitGenerator.Relativize(mod, entry);
            var content = mod.ReadFile(relPath);
            if (string.IsNullOrWhiteSpace(content)) continue;

            foreach (var (_, def) in OutfitDefinition.ParseAll(content))
            {
                InstallFiddle(def, reportStatus);
                AddOutlineLink(def, generatedInformation);
                AddOutfitLinks(mod, def, generatedInformation);
                reportStatus($"Generated outfit data for: {def.Id}", "");
            }
        }
    }

    // ── fiddle/player_assets.toml ─────────────────────────────────────────────

    private void InstallFiddle(OutfitFile def, Action<string, string> reportStatus)
    {
        var dest = DestinationPath("fiddle/player_assets.toml");

        var entry = new TomlTable
        {
            ["name"]             = def.Name,
            ["lut"]              = OutfitGenerator.GetFiddleLutSprite(def),
            ["ui_slot"]          = OutfitGenerator.GetFiddleUiSlot(def.UiSlot),
            ["default_unlocked"] = def.DefaultUnlocked,
            ["ui_sub_category"]  = def.UiSubCategory,
        };
        if (def.PriceOverride.HasValue)
            entry["price_override"] = def.PriceOverride.Value;
        var patch = new TomlTable { [def.Id] = entry };

        if (_fileModifier.Exists(dest))
        {
            var existing = TomlSerializer.Deserialize<TomlTable>(_fileModifier.Read(dest));
            Operations.MOMIOperations.MergeTomlTables(existing, patch);
            _fileModifier.Write(dest, TomlSerializer.Serialize(existing));
        }
        else
        {
            _fileModifier.Write(dest, TomlSerializer.Serialize(patch));
        }
    }


    private void AddOutlineLink(OutfitFile def, GeneratedInformation generatedInformation)
    {
        if (OutfitGenerator.IsComplexSlot(def.UiSlot))
        {
            // A complex slot (beard, eyes, face_gear, facial_hair or hair) links
            // its merged icon to its outline, which is the merged outline unless
            // the outfit names one.
            var mergedSprite  = $"spr_ui_item_wearable_{def.Id}_merged";
            var outlineSprite = def.OutlineSprite ?? $"spr_ui_item_wearable_{def.Id}_merged_outline";
            generatedInformation.SpriteLinks.Add(SpriteLink.Outline(mergedSprite, outlineSprite));
        }
        else
        {
            // A simple slot links the icon sprite named after the id to the outline sprite.
            var derivedIconSprite = $"spr_ui_item_wearable_{def.Id}";
            generatedInformation.SpriteLinks.Add(SpriteLink.Outline(derivedIconSprite, def.ResolvedOutlineSprite));
        }
    }


    private void AddOutfitLinks(IMod mod, OutfitFile def, GeneratedInformation generatedInformation)
    {
        var parts = OutfitGenerator.GetParts(def.UiSlot);
        if (parts != null)
        {
            // A multi-part slot links each part the mod ships, with the part as its slot.
            var folder = OutfitGenerator.GetPlayerFolder(def.UiSlot);
            foreach (var part in parts)
            {
                var sprite = $"spr_player_{def.Id}_{part}";
                if (folder != null && !mod.FileExists($"animations/{folder}/{sprite}.png")) continue;
                generatedInformation.SpriteLinks.Add(SpriteLink.Outfit(sprite, def.Id, part));
            }
        }
        else
        {
            // Single-part slot
            generatedInformation.SpriteLinks.Add(SpriteLink.Outfit(
                OutfitGenerator.ResolveOutfitSprite(def),
                def.Id,
                OutfitGenerator.GetFiddleSlot(def.UiSlot)
            ));
        }
    }
}
