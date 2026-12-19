using Garethp.ModsOfMistriaInstallerLib.Collector;
using Garethp.ModsOfMistriaInstallerLib.Models;
using Garethp.ModsOfMistriaInstallerLib.Models.SDK;
using Garethp.ModsOfMistriaInstallerLib.ModTypes;
using Garethp.ModsOfMistriaInstallerLib.SpriteTags;
using Garethp.ModsOfMistriaInstallerLib.Utils;
using SixLabors.ImageSharp;
using SixLabors.ImageSharp.Formats.Png;
using SixLabors.ImageSharp.PixelFormats;
using Tomlyn;

namespace Garethp.ModsOfMistriaInstallerLib.Installer;

// Packs each mod sprite's frames into the game atlas and records the
// assigned ID in FileNameUIDMapping for TOMLInstaller. images/ holds new
// sprites. images/replace/ repacks an existing game texture_id under the
// same ID so game references stay valid.
public class ImageInstaller(
    Dictionary<string, string> fileNameUidMapping,
    AtlasUtilities atlasUtils,
    IFileModifier fileModifier)
    : Installer(fileNameUidMapping)
{
    public override void Install(
        IMod mod, 
        GeneratedInformation generatedInformation,
        Action<string, string> reportStatus
    ) {
        // --- 1. Sprite replacements (images/replace/) ---
        InstallReplacements(mod, reportStatus);

        // --- 2. New sprites (images/, excluding the replace/ subfolder) ---
        foreach (var animationGroup in generatedInformation.AnimationGroups.Values)
        {
            if (!animationGroup.HasAnimation || !animationGroup.HasPng) continue;

            // Skip anything that lives inside a replace/ subfolder
            if (IsUnderReplaceFolder(animationGroup.PngRelPath!)) continue;

            var metaToml = TomlSerializer.Deserialize<SpriteMetaFile>(animationGroup.AnimationMetaRelPath!.ReadString(mod))!;

            if (string.IsNullOrEmpty(metaToml.Asset?.Atlas) || metaToml.Asset.FrameWidth == 0 || metaToml.Asset.FrameHeight == 0)
            {
                reportStatus($"Skipping {animationGroup.BaseName}: missing animation metadata.", "");
                continue;
            }
            if (metaToml.Asset.FrameCount is null or <= 0) metaToml.Asset.FrameCount = 1; // frame_len omitted = single frame
            metaToml.Asset.Atlas = Atlas.CanonicalType(metaToml.Asset.Atlas);

            if (metaToml.Meta is not null)
            {
                // replace_id: reuse an existing game texture_id and remove the old atlas entries.
                if (!string.IsNullOrEmpty(metaToml.Meta.ReplaceId))
                {
                    FileNameUIDMapping[animationGroup.BaseName] = metaToml.Meta.ReplaceId;
                    IDManager.RegisterId(metaToml.Meta.ReplaceId);
                    atlasUtils.RemoveById(metaToml.Meta.ReplaceId);
                    reportStatus($"Replacing {animationGroup.BaseName} (id {metaToml.Meta.ReplaceId})", "");
                }
                // id: preset ID for a new sprite.
                else if (!string.IsNullOrEmpty(metaToml.Meta.Id) && !FileNameUIDMapping.ContainsKey(animationGroup.BaseName))
                {
                    FileNameUIDMapping[animationGroup.BaseName] = metaToml.Meta.Id;
                    // An id with frames on the atlas belongs to a sprite being replaced, so its old
                    // frames go. The generators register the ids they make, so registered is not enough.
                    if (!IDManager.RegisterId(metaToml.Meta.Id) && atlasUtils.RemoveById(metaToml.Meta.Id))
                        reportStatus($"Replacing {animationGroup.BaseName} under the id it names {metaToml.Meta.Id}", "");
                }
            }

            // A meta with neither id replaces the sprite at its path under that sprite's id,
            // like images/replace/, because other sprites link to it by id.
            if (string.IsNullOrEmpty(metaToml.Meta?.ReplaceId) && string.IsNullOrEmpty(metaToml.Meta?.Id) &&
                ExistingMetaId(animationGroup.AnimationMetaRelPath!.FilePath) is { } existingId)
            {
                FileNameUIDMapping[animationGroup.BaseName] = existingId;
                IDManager.RegisterId(existingId);
                atlasUtils.RemoveById(existingId);
                reportStatus($"Replacing {animationGroup.BaseName} under its own id {existingId}", "");
            }

            using var pngStream = mod.ReadFileAsStream(animationGroup.PngRelPath!);
            var id = atlasUtils.AddStrip(
                metaToml.Asset.Atlas,
                metaToml.Asset.FrameWidth,
                metaToml.Asset.FrameHeight,
                metaToml.Asset.FrameCount ?? 1,
                pngStream,
                FileNameUIDMapping,
                animationGroup.BaseName
            );

            reportStatus($"Packed {animationGroup.BaseName} → {metaToml.Asset.Atlas} atlas (id {id})", "");

            // A named sprite, which is what string_to_asset resolves, requires
            // a meta+png pair under animations/, so the png is copied into the
            // tree beside the meta. images/ sprites stay id-referenced.
            if (animationGroup.PngRelPath!.Replace('\\', '/').StartsWith("animations/", StringComparison.OrdinalIgnoreCase))
            {
                using var source = mod.ReadFileAsStream(animationGroup.PngRelPath!);
                using var buffer = new MemoryStream();
                source.CopyTo(buffer);
                fileModifier.Write(
                    DestinationPath(animationGroup.PngRelPath!).Replace(Path.DirectorySeparatorChar, '/'),
                    buffer.ToArray());
                reportStatus($"Installed named sprite: {animationGroup.PngRelPath}", "");
            }
        }
    }

    // ── Replacement path ──────────────────────────────────────────────────────────

    private void InstallReplacements(IMod mod, Action<string, string> reportStatus)
    {
        if (!mod.HasFilesInFolder("images/replace", ".png")) return;

        foreach (var pngPath in mod.GetFilesInFolder("images/replace", ".png"))
        {
            var fileName   = Path.GetFileName(pngPath.Replace('\\', '/'));
            var spriteName = Path.GetFileNameWithoutExtension(fileName);
            var baseName   = spriteName.StartsWith("spr_", StringComparison.OrdinalIgnoreCase)
                             ? spriteName[4..] : spriteName;

            // Find the game's own animation meta, which provides id, atlas, frame_size and frame_len.
            var gameMetaPath = FindGameAnimationMetaPath(spriteName);
            if (gameMetaPath is null)
            {
                reportStatus($"Skipping replacement {spriteName}: no matching game sprite found.", "");
                continue;
            }

            var gameMeta = TomlSerializer.Deserialize<SpriteMetaFile>(fileModifier.Read(gameMetaPath));

            if (gameMeta?.Asset is null)
            {
                reportStatus($"Skipping replacement {spriteName}: couldn't read game animation metadata.", "");
                continue;
            }
            if (gameMeta.Asset.FrameCount is null or <= 0) gameMeta.Asset.FrameCount = 1; // frame_len omitted = single frame

            if (string.IsNullOrEmpty(gameMeta.Meta?.Id))
            {
                reportStatus($"Skipping replacement {spriteName}: game meta has no id field.", "");
                continue;
            }

            // Optional mod meta.toml: can override atlas type, frame_size, frame_len.
            // Also accepts an explicit replace_id to target a different texture_id than
            // the one the game file names (edge case; rarely needed).
            var modMetaRelPath = $"images/replace/{spriteName}.meta.toml";
            if (mod.FileExists(modMetaRelPath))
            {
                var modMeta = TomlSerializer.Deserialize<SpriteMetaFile>(mod.ReadFile(modMetaRelPath));
                if (modMeta?.Asset?.Tags is { } modTags)
                    foreach (var message in SpriteTagWriter.RefusedTagFindings(gameMetaPath, modTags))
                        SpriteTagWriter.LogFinding(mod.GetId(), message);
                gameMeta.Merge(modMeta);
            }
            
            gameMeta.Asset.Atlas = Atlas.CanonicalType(gameMeta.Asset.Atlas);

            byte[] pngBytes;
            using (var src = mod.ReadFileAsStream(pngPath))
            using (var buffer = new MemoryStream())
            {
                src.CopyTo(buffer);
                pngBytes = buffer.ToArray();
            }

            // LUT columns are merged only when the mod opts in with lut_merge = true in the replacement's meta. Otherwise the LUT replaces like any other sprite, so a mod can still recolour or shrink the vanilla LUT.
            if (baseName.EndsWith("_lut", StringComparison.OrdinalIgnoreCase) &&
                gameMeta.Meta?.LutMerge == true &&
                TryMergeLut(spriteName, baseName, pngBytes, gameMeta, gameMetaPath, reportStatus))
            {
                continue;
            }

            var pngInfo = Image.Identify(new MemoryStream(pngBytes));
            if (pngInfo.Width != gameMeta.Asset.FrameWidth * gameMeta.Asset.FrameCount || pngInfo.Height != gameMeta.Asset.FrameHeight)
            {
                if (pngInfo.Width % gameMeta.Asset.FrameCount != 0)
                {
                    reportStatus($"Skipping replacement {spriteName}: image width {pngInfo.Width} " +
                                 $"is not divisible by frame count {gameMeta.Asset.FrameCount}.", "");
                    continue;
                }

                gameMeta.Asset.FrameWidth  = pngInfo.Width / (gameMeta.Asset.FrameCount ?? 1);
                gameMeta.Asset.FrameHeight = pngInfo.Height;

                gameMeta.Asset.Dimensions = [gameMeta.Asset.FrameWidth * (gameMeta.Asset.FrameCount ?? 1), gameMeta.Asset.FrameHeight];
                reportStatus($"{spriteName}: resized to {gameMeta.Asset.FrameWidth}×{gameMeta.Asset.FrameHeight} ({gameMeta.Asset.FrameCount} frame(s))", "");
            }

            fileModifier.Write(gameMetaPath, TomlSerializer.Serialize(gameMeta));
            
            FileNameUIDMapping[baseName] = gameMeta.Meta.ReplaceId ?? gameMeta.Meta.Id;
            IDManager.RegisterId(gameMeta.Meta.ReplaceId ?? gameMeta.Meta.Id);
            atlasUtils.RemoveById(gameMeta.Meta.ReplaceId ?? gameMeta.Meta.Id);

            if (gameMeta.Asset.Atlas is null)
            {
                // Atlas-less animations (wrapping textures, tiled layer assets) render from
                // their standalone PNG, so overwrite that file in place. The meta rewrite
                // above already recorded any resize.
                var gamePngPath = gameMetaPath[..^".meta.toml".Length] + ".png";
                fileModifier.Write(gamePngPath, pngBytes);

                reportStatus($"Replaced {spriteName} → standalone PNG (id {gameMeta.Meta.ReplaceId ?? gameMeta.Meta.Id})", "");
                continue;
            }

            // The game draws a manual-load sprite from its own PNG at boot, before any atlas exists,
            // so that PNG is replaced along with the atlas frames.
            if (gameMeta.Asset.Tags?.Any(tag => string.Equals(tag, "manual-load", StringComparison.OrdinalIgnoreCase)) == true)
            {
                fileModifier.Write(gameMetaPath[..^".meta.toml".Length] + ".png", pngBytes);
                reportStatus($"Also replaced the standalone PNG of {spriteName} (manual-load)", "");
            }

            using var pngStream = new MemoryStream(pngBytes);
            var id = atlasUtils.AddStrip(
                gameMeta.Asset.Atlas!, 
                gameMeta.Asset.FrameWidth, 
                gameMeta.Asset.FrameHeight, 
                gameMeta.Asset.FrameCount ?? 1,
                pngStream, 
                FileNameUIDMapping, 
                baseName
            );

            reportStatus($"Replaced {spriteName} → {gameMeta.Asset.Atlas} atlas (id {id})", "");
        }
    }

    // Gets the current LUT in the atlas and merge the incoming LUT into it (if possible).
    private bool TryMergeLut(
        string spriteName, string baseName, byte[] pngBytes,
        SpriteMetaFile gameMeta, string gameMetaPath,
        Action<string, string> reportStatus)
    {
        if (gameMeta.Asset?.Atlas is null || gameMeta.Meta is null) return false;

        var id = gameMeta.Meta.ReplaceId ?? gameMeta.Meta.Id;
        if (string.IsNullOrEmpty(id)) return false;

        using var incoming = Image.Load<Rgba32>(new MemoryStream(pngBytes));
        using var existing = atlasUtils.ExtractFrame(id);
        using var merged   = LutMerger.Merge(existing, incoming);

        if (merged is null)
        {
            reportStatus($"LUT {spriteName}: couldn't merge (size mismatch), replacing instead.", "");
            return false;
        }

        gameMeta.Asset.FrameWidth  = merged.Width;
        gameMeta.Asset.FrameHeight = merged.Height;
        gameMeta.Asset.FrameCount  = 1;
        gameMeta.Asset.Dimensions  = [merged.Width, merged.Height];
        fileModifier.Write(gameMetaPath, TomlSerializer.Serialize(gameMeta));

        FileNameUIDMapping[baseName] = id;
        IDManager.RegisterId(id);
        atlasUtils.RemoveById(id);

        using var mergedStream = new MemoryStream();
        merged.Save(mergedStream, new PngEncoder());
        mergedStream.Position = 0;

        var packed = atlasUtils.AddStrip(gameMeta.Asset.Atlas!, merged.Width, merged.Height, 1,
            mergedStream, FileNameUIDMapping, baseName);

        reportStatus($"Merged LUT {spriteName} → {merged.Width} colour columns (id {packed})", "");
        return true;
    }

    // The id of the meta already at a sprite's install path, if any.
    private string? ExistingMetaId(string relPath)
    {
        var dest = DestinationPath(relPath).Replace(Path.DirectorySeparatorChar, '/');
        if (!fileModifier.Exists(dest)) return null;

        try
        {
            var existing = TomlSerializer.Deserialize<SpriteMetaFile>(fileModifier.Read(dest));
            return string.IsNullOrEmpty(existing?.Meta?.Id) ? null : existing.Meta.Id;
        }
        catch (Exception)
        {
            return null;
        }
    }

    // This searches animations/ in the archive recursively for a meta.toml matching the sprite name.
    private string? FindGameAnimationMetaPath(string spriteName)
    {
        var animationsDir = DestinationPath("animations");
        if (!fileModifier.Exists(animationsDir)) return null;

        return fileModifier.FindFiles(animationsDir, $"{spriteName}.meta.toml").FirstOrDefault();
    }

    private static bool IsUnderReplaceFolder(string relPath) =>
        relPath.Replace('\\', '/').Contains("/replace/", StringComparison.OrdinalIgnoreCase) ||
        relPath.StartsWith("replace/", StringComparison.OrdinalIgnoreCase);
}
