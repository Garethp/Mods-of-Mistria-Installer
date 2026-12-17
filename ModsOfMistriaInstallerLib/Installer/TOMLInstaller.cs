using Garethp.ModsOfMistriaInstallerLib.Collector;
using Garethp.ModsOfMistriaInstallerLib.ModTypes;
using Garethp.ModsOfMistriaInstallerLib.Operations;
using Garethp.ModsOfMistriaInstallerLib.SpriteTags;
using Garethp.ModsOfMistriaInstallerLib.Utils;
using Tomlyn;
using Tomlyn.Model;

namespace Garethp.ModsOfMistriaInstallerLib.Installer;

// Installs all TOML files from a mod:
//   • spr_*.meta.toml   → copies to the same path in the archive, injects the ID from FileNameUIDMapping
//   • poly_*.meta.toml  → copies to the same path in the archive, generates a new ID, links required_assets
//   • other *.toml      → merges with the existing game file using MOMI patch semantics
//   • other *.meta.toml → copies/merges as plain TOML
//
// ImageInstaller must run first so FileNameUIDMapping is populated.
public class TOMLInstaller(
    Dictionary<string, string> fileNameUidMapping,
    IFileModifier modifier)
    : Installer(fileNameUidMapping)
{
    public override void Install(
        IMod mod, 
        GeneratedInformation generatedInformation,
        Action<string, string> reportStatus
    ) {
        foreach (var animationGroup in generatedInformation.AnimationGroups.Values)
        {
            if (animationGroup.HasAnimation)
                InstallAnimationMeta(mod, animationGroup, reportStatus);

            if (animationGroup.HasShape)
                InstallShapeMeta(mod, animationGroup, reportStatus);
        }

        foreach (var relPath in generatedInformation.Toml)
            InstallGenericToml(mod, relPath, reportStatus);
    }

    // Animation .meta.toml

    private void InstallAnimationMeta(IMod mod, AnimationGroup group, Action<string, string> reportStatus)
    {
        var dest    = DestinationPath(group.AnimationMetaRelPath!.FilePath);

        var toml = group.AnimationMetaRelPath.ReadToml(mod);
        var meta  = EnsureTable(toml, "meta_properties");

        // If the mod's file already has an id, honour it and register it for
        // related files (poly_) to reference.  Otherwise use the ID assigned by
        // ImageInstaller, or generate one now (animation with no PNG strip).
        if (meta.TryGetValue("id", out var existingIdObj) &&
            existingIdObj is string existingId &&
            !string.IsNullOrEmpty(existingId))
        {
            if (!FileNameUIDMapping.ContainsKey(group.BaseName))
                FileNameUIDMapping[group.BaseName] = existingId;
        }
        else
        {
            // A meta that names neither id and lands on a sprite the archive
            // already holds keeps that sprite's id, because other sprites link to
            // it by id. The sprite at this path decides, not another sprite that
            // shares its name. A replace_id was resolved by ImageInstaller.
            var namesReplaceId = meta.TryGetValue("replace_id", out var replaceId) &&
                                 replaceId is string replaceText && replaceText.Length > 0;
            var id = namesReplaceId ? null : ExistingMetaId(dest);
            if (id is null && !FileNameUIDMapping.TryGetValue(group.BaseName, out id))
                id = IDManager.GenerateUniqueId();
            FileNameUIDMapping[group.BaseName] = id;
            meta["id"] = id;
        }

        // Tags carry a sprite's links to other sprites, so a mod meta's tags
        // merge into the tags already there by kind instead of replacing them.
        if (modifier.Exists(dest) && AssetProperties(toml) is { } incoming &&
            incoming.TryGetValue("tags", out var incomingTags) && incomingTags is TomlArray incomingArray)
        {
            var existingMeta = TomlSerializer.Deserialize<TomlTable>(modifier.Read(dest));
            var existingTags = AssetProperties(existingMeta) is { } existing &&
                               existing.TryGetValue("tags", out var tagsValue) && tagsValue is TomlArray existingArray
                ? existingArray.OfType<string>().ToList()
                : [];
            var merged = SpriteTagMerge.Merge(existingTags, incomingArray.OfType<string>().ToList())!;
            var array = new TomlArray();
            foreach (var tag in merged) array.Add(tag);
            incoming["tags"] = array;
        }

        // The installed meta names the atlas the frames actually landed in:
        // retired categories fold to Default exactly as the packer folds them.
        if (toml.TryGetValue("asset_properties", out var apObj) && apObj is TomlTable ap &&
            ap.TryGetValue("atlas", out var atlasObj) && atlasObj is string atlasName)
        {
            ap["atlas"] = Atlas.CanonicalType(atlasName)!;
        }

        MergeOrWriteToml(toml, dest);
        reportStatus($"Installed animation meta: {group.AnimationMetaRelPath.FilePath}", "");
    }

    // Poly .meta.toml

    private void InstallShapeMeta(IMod mod, AnimationGroup group, Action<string, string> reportStatus)
    {
        var dest    = DestinationPath(group.ShapeMetaRelPath!.FilePath);

        var toml = group.ShapeMetaRelPath.ReadToml(mod);
        var meta  = EnsureTable(toml, "meta_properties");

        // Preserve the mod's own shape id if provided; generate one otherwise.
        if (!meta.TryGetValue("id", out var existingIdObj) ||
            existingIdObj is not string existingId ||
            string.IsNullOrEmpty(existingId))
        {
            meta["id"] = IDManager.GenerateUniqueId();
        }

        // Link to the paired animation only when the mod hasn't already set it.
        if (!meta.TryGetValue("required_assets", out _) &&
            FileNameUIDMapping.TryGetValue(group.BaseName, out var animId))
        {
            meta["required_assets"] = new TomlArray { animId };
        }

        MergeOrWriteToml(toml, dest);
        reportStatus($"Installed shape meta: {group.ShapeMetaRelPath.FilePath}", "");
    }

    // Generic TOML / ungrouped .meta.toml
    private void InstallGenericToml(IMod mod, GeneratedTomlItem item, Action<string, string> reportStatus)
    {
        var dest = DestinationPath(item.FilePath);
        var sourceToml = item.ReadToml(mod);

        MergeOrWriteToml(sourceToml, dest);
        reportStatus($"Installed TOML: {item.FilePath}", "");
    }

    // Helpers

    // Merges sourceToml into the existing destination file (if it exists),
    // or writes it directly if the destination is new.
    private void MergeOrWriteToml(TomlTable sourceToml, string destPath)
    {
        if (!modifier.Exists(destPath))
        {
            modifier.Write(destPath, TomlSerializer.Serialize(sourceToml));
        } 

        var destToml = TomlSerializer.Deserialize<TomlTable>(modifier.Read(destPath))!;
        MOMIOperations.MergeTomlTables(destToml, sourceToml);
        
        modifier.Write(destPath, TomlSerializer.Serialize(destToml));
    }

    private static TomlTable? AssetProperties(TomlTable meta) =>
        meta.TryGetValue("asset_properties", out var value) && value is TomlTable table ? table : null;

    // Returns the id of the meta already at a destination, or null when there
    // is none or it carries no id.
    private string? ExistingMetaId(string dest)
    {
        if (!modifier.Exists(dest)) return null;

        try
        {
            var existing = TomlSerializer.Deserialize<TomlTable>(modifier.Read(dest));
            return existing.TryGetValue("meta_properties", out var props) && props is TomlTable properties &&
                   properties.TryGetValue("id", out var id) && id is string text && text.Length > 0
                ? text
                : null;
        }
        catch (Exception)
        {
            return null;
        }
    }

    private static TomlTable EnsureTable(TomlTable parent, string key)
    {
        if (!parent.TryGetValue(key, out var obj) || obj is not TomlTable table)
        {
            table = new TomlTable();
            parent[key] = table;
        }
        return table;
    }
}
