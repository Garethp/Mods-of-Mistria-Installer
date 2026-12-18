using System.IO.Compression;
using System.Text;
using Garethp.ModsOfMistriaInstallerLib;
using Garethp.ModsOfMistriaInstallerLib.Collector;
using Garethp.ModsOfMistriaInstallerLib.Installer;
using Garethp.ModsOfMistriaInstallerLib.Utils;
using ModsOfMistriaInstallerLibTests.Fixtures;
using SixLabors.ImageSharp;
using SixLabors.ImageSharp.PixelFormats;
using Tomlyn.Model;

namespace ModsOfMistriaInstallerLibTests.Installer;

// A mod meta landing on a sprite the archive holds keeps that sprite's id, and two
// metas never hold one id. Each case runs the image and TOML installers in order.
[TestFixture]
public class ExistingSpriteMetaTest
{
    private const string MetaPath = "animations/Placeables/Test/spr_test_lamp.meta.toml";
    private const string NewMetaPath = "animations/Placeables/Test/spr_test_new_lamp.meta.toml";
    private const string ReplacementMetaPath = "images/replace/spr_test_lamp.meta.toml";
    private const string AtlasMetaPath = "atlases/DefaultAtlas_0.meta.toml";
    private const string AtlasPngPath = "atlases/DefaultAtlas_0.png";

    // The sprite meta at MetaPath carries this id.
    private const string ArchiveId = "a1a1a1a1a1a1a1a1";

    // Another sprite has its frames on the same atlas page.
    private const string OtherId = "b2b2b2b2b2b2b2b2";

    private const string ModId = "c3c3c3c3c3c3c3c3";

    private const string OutlineA = "outline=1000000000000001";
    private const string OutlineB = "outline=1000000000000002";

    // Seeded frames trim to 4x4 and opaque mod frames keep 8x8, wherever they are packed.
    private const string ModFrameShape = "8,8,8,8,0,0";

    private const string ArchiveMeta = $"""
        [meta_properties]
        id = "{ArchiveId}"
        asset_kind = "Animation"

        [asset_properties]
        frame_size = [8, 8]
        atlas = "Default"
        frame_len = 2
        duration = [0.1, 0.1]
        tags = ["{OutlineA}", "keep_texture_cpu"]

        [asset_properties.offset]
        horizontal = 4.0
        vertical = 7.0
        """;

    private const string AtlasPage = $"""
        [meta_properties]
        id = "feedfeedfeedfeed"
        asset_kind = "TextureAtlas"

        [asset_properties]
        dimensions = [64, 64]
        filter_kind = "Nearest"
        texture_wrap = "Repeat"
        mipmap_filter_kind = "Nearest"
        srgb = false

        [[asset_properties.animations]]
        texture_ids = ["{ArchiveId}::0"]
        placement = [1, 1, 4, 4, 8, 8, 2, 2]

        [[asset_properties.animations]]
        texture_ids = ["{ArchiveId}::1"]
        placement = [5, 1, 4, 4, 8, 8, 2, 2]

        [[asset_properties.animations]]
        texture_ids = ["{OtherId}::0"]
        placement = [9, 1, 4, 4, 8, 8, 2, 2]
        """;

    private static readonly string[] SeededFrames =
    [
        $"{ArchiveId}::0 at 1,1,4,4,8,8,2,2",
        $"{ArchiveId}::1 at 5,1,4,4,8,8,2,2",
        $"{OtherId}::0 at 9,1,4,4,8,8,2,2",
    ];

    private static readonly string[] SeededIds = [$"{ArchiveId}::0", $"{ArchiveId}::1", $"{OtherId}::0"];

    private string _root = "";
    private string _zipPath = "";

    [SetUp]
    public void SeedArchive()
    {
        _root = Path.Combine(Path.GetTempPath(), "momi_existing_sprite_" + Path.GetRandomFileName());
        Directory.CreateDirectory(_root);
        _zipPath = Path.Combine(_root, "assets.zip");
        IDManager.Reset();

        using var archive = ZipFile.Open(_zipPath, ZipArchiveMode.Create);

        // The game's archive carries directory entries, and atlas and sprite lookups key on them.
        archive.CreateEntry("atlases/");
        archive.CreateEntry("animations/");
        WriteEntry(archive, AtlasMetaPath, AtlasPage);
        using (var stream = archive.CreateEntry(AtlasPngPath).Open())
        using (var image = new Image<Rgba32>(64, 64))
            image.SaveAsPng(stream);
        WriteEntry(archive, MetaPath, ArchiveMeta);
    }

    [TearDown]
    public void RemoveArchive()
    {
        Directory.Delete(_root, true);
    }

    [Test]
    public void ShouldPackAModSpriteUnderTheIdOfTheMetaItLandsOn()
    {
        Install(Mod(MetaPath, ModMeta(), shipsPng: true));

        var frames = AtlasFrames();
        Assert.Multiple(() =>
        {
            Assert.That(IdOf(InstalledMeta(MetaPath)), Is.EqualTo(ArchiveId));
            Assert.That(frames.Select(f => f.Id), Is.EquivalentTo(SeededIds));
            Assert.That(ShapesOf(frames, ArchiveId), Has.All.EqualTo(ModFrameShape));
        });
    }

    [Test]
    public void ShouldKeepTheIdOfTheMetaAModMetaWithoutAPngLandsOn()
    {
        Install(Mod(MetaPath, ModMeta(), shipsPng: false));

        Assert.Multiple(() =>
        {
            Assert.That(IdOf(InstalledMeta(MetaPath)), Is.EqualTo(ArchiveId));
            Assert.That(Describe(AtlasFrames()), Is.EquivalentTo(SeededFrames));
        });
    }

    [Test]
    public void ShouldKeepTheModMetasOwnIdOverTheIdOfTheMetaItLandsOn()
    {
        Install(Mod(MetaPath, ModMeta(metaLine: $"id = \"{ModId}\""), shipsPng: true));

        Assert.Multiple(() =>
        {
            Assert.That(IdOf(InstalledMeta(MetaPath)), Is.EqualTo(ModId));
            Assert.That(ShapesOf(AtlasFrames(), ModId), Is.EqualTo(new[] { ModFrameShape, ModFrameShape }));
        });
    }

    [Test]
    public void ShouldPackUnderTheReplaceIdOverTheIdOfTheMetaItLandsOn()
    {
        Install(Mod(MetaPath, ModMeta(metaLine: $"replace_id = \"{OtherId}\""), shipsPng: true));

        var frames = AtlasFrames();
        Assert.Multiple(() =>
        {
            Assert.That(IdOf(InstalledMeta(MetaPath)), Is.EqualTo(OtherId));
            Assert.That(frames.Select(f => f.Id), Is.EquivalentTo(new[]
            {
                $"{ArchiveId}::0", $"{ArchiveId}::1", $"{OtherId}::0", $"{OtherId}::1",
            }));
            Assert.That(ShapesOf(frames, OtherId), Has.All.EqualTo(ModFrameShape));
        });
    }

    [Test]
    public void ShouldMergeTheModMetasTagsByKindIntoTheMetaItLandsOn()
    {
        Install(Mod(MetaPath, ModMeta(assetLine: $"tags = [\"{OutlineB}\", \"manual-load\"]"), shipsPng: true));

        Assert.That(TagsOf(InstalledMeta(MetaPath)),
            Is.EquivalentTo(new[] { OutlineB, "keep_texture_cpu", "manual-load" }));
    }

    [Test]
    public void ShouldKeepTheTagsOfTheMetaItLandsOnWhenTheModMetaHasNone()
    {
        Install(Mod(MetaPath, ModMeta(), shipsPng: true));

        Assert.That(TagsOf(InstalledMeta(MetaPath)), Is.EquivalentTo(new[] { OutlineA, "keep_texture_cpu" }));
    }

    [Test]
    public void ShouldKeepTheKeysOfTheMetaItLandsOnThatTheModMetaDoesNotName()
    {
        Install(Mod(MetaPath, ModMeta(), shipsPng: true));

        var installed = InstalledMeta(MetaPath);
        Assert.Multiple(() =>
        {
            Assert.That(ValueAt(installed, "asset_properties.offset.horizontal"), Is.EqualTo(4.0));
            Assert.That(ValueAt(installed, "asset_properties.offset.vertical"), Is.EqualTo(7.0));
            Assert.That(ValueAt(installed, "asset_properties.duration"), Is.EqualTo(new[] { 0.1, 0.1 }));
        });
    }

    [Test]
    public void ShouldMergeAReplacementMetaIntoTheSpriteWithoutCopyingIt()
    {
        Install(Mod(ReplacementMetaPath,
            ModMeta(assetLine: "offset = { horizontal = 2.0, vertical = 3.0 }"), shipsPng: true));

        var installed = InstalledMeta(MetaPath);
        Assert.Multiple(() =>
        {
            Assert.That(HasEntry(ReplacementMetaPath), Is.False);
            Assert.That(TagsOf(installed), Is.EqualTo(new[] { OutlineA, "keep_texture_cpu" }));
            Assert.That(ValueAt(installed, "asset_properties.offset.horizontal"), Is.EqualTo(2.0));
        });
    }

    [Test]
    public void ShouldNotDoubleTagsAReplacementMetaCopies()
    {
        Install(Mod(ReplacementMetaPath,
            ModMeta(assetLine: $"tags = [\"{OutlineA}\", \"keep_texture_cpu\"]"), shipsPng: true));

        Assert.That(TagsOf(InstalledMeta(MetaPath)), Is.EqualTo(new[] { OutlineA, "keep_texture_cpu" }));
    }

    [Test]
    public void ShouldNotInstallAReplacementMetaWithoutItsPng()
    {
        Install(Mod(ReplacementMetaPath, ModMeta(), shipsPng: false));

        Assert.That(HasEntry(ReplacementMetaPath), Is.False);
    }

    [Test]
    public void ShouldMergeAReplaceIdUnderAnimationsIntoTheSpriteThatHoldsIt()
    {
        const string modMetaPath = "animations/Placeables/Mod/spr_mod_lamp.meta.toml";
        Install(Mod(modMetaPath,
            ModMeta(metaLine: $"replace_id = \"{ArchiveId}\"", assetLine: "duration = [0.2, 0.2]"), shipsPng: true));

        var installed = InstalledMeta(MetaPath);
        Assert.Multiple(() =>
        {
            Assert.That(HasEntry(modMetaPath), Is.False);
            Assert.That(IdOf(installed), Is.EqualTo(ArchiveId));
            Assert.That(TagsOf(installed), Is.EqualTo(new[] { OutlineA, "keep_texture_cpu" }));
            Assert.That(ValueAt(installed, "asset_properties.duration"), Is.EqualTo(new[] { 0.2, 0.2 }));
            Assert.That(ValueAt(installed, "meta_properties.replace_id"), Is.Null);
        });
    }

    [Test]
    public void ShouldMergeAReplaceIdUnderImagesIntoTheSpriteThatHoldsIt()
    {
        const string modMetaPath = "images/mod/spr_mod_lamp.meta.toml";
        Install(Mod(modMetaPath,
            ModMeta(metaLine: $"replace_id = \"{ArchiveId}\"", assetLine: "duration = [0.2, 0.2]"), shipsPng: true));

        var installed = InstalledMeta(MetaPath);
        Assert.Multiple(() =>
        {
            Assert.That(HasEntry(modMetaPath), Is.False);
            Assert.That(IdOf(installed), Is.EqualTo(ArchiveId));
            Assert.That(TagsOf(installed), Is.EqualTo(new[] { OutlineA, "keep_texture_cpu" }));
            Assert.That(ValueAt(installed, "asset_properties.duration"), Is.EqualTo(new[] { 0.2, 0.2 }));
            Assert.That(ValueAt(installed, "meta_properties.replace_id"), Is.Null);
        });
    }

    [Test]
    public void ShouldMergeAHeldIdIntoTheSpriteThatHoldsIt()
    {
        const string modMetaPath = "animations/Placeables/Mod/spr_mod_lamp.meta.toml";
        Install(Mod(modMetaPath,
            ModMeta(metaLine: $"id = \"{ArchiveId}\"", assetLine: "duration = [0.2, 0.2]"), shipsPng: true));

        var installed = InstalledMeta(MetaPath);
        Assert.Multiple(() =>
        {
            Assert.That(HasEntry(modMetaPath), Is.False);
            Assert.That(IdOf(installed), Is.EqualTo(ArchiveId));
            Assert.That(TagsOf(installed), Is.EqualTo(new[] { OutlineA, "keep_texture_cpu" }));
            Assert.That(ValueAt(installed, "asset_properties.duration"), Is.EqualTo(new[] { 0.2, 0.2 }));
            Assert.That(ShapesOf(AtlasFrames(), ArchiveId), Is.EqualTo(new[] { ModFrameShape, ModFrameShape }));
        });
    }

    [Test]
    public void ShouldMergeAReplaceIdWithoutAPngIntoTheSpriteThatHoldsIt()
    {
        const string modMetaPath = "animations/Placeables/Mod/spr_mod_lamp.meta.toml";
        Install(Mod(modMetaPath,
            ModMeta(metaLine: $"replace_id = \"{ArchiveId}\"", assetLine: "duration = [0.2, 0.2]"), shipsPng: false));

        var installed = InstalledMeta(MetaPath);
        Assert.Multiple(() =>
        {
            Assert.That(HasEntry(modMetaPath), Is.False);
            Assert.That(IdOf(installed), Is.EqualTo(ArchiveId));
            Assert.That(TagsOf(installed), Is.EqualTo(new[] { OutlineA, "keep_texture_cpu" }));
            Assert.That(ValueAt(installed, "asset_properties.duration"), Is.EqualTo(new[] { 0.2, 0.2 }));
            Assert.That(ValueAt(installed, "meta_properties.replace_id"), Is.Null);
            Assert.That(Describe(AtlasFrames()), Is.EquivalentTo(SeededFrames));
        });
    }

    [Test]
    public void ShouldGiveASpriteNamedLikeAnArchiveSpriteItsOwnIdAtAnotherPath()
    {
        const string modMetaPath = "animations/Placeables/Mod/spr_test_lamp.meta.toml";
        Install(Mod(modMetaPath, ModMeta(), shipsPng: true));

        var id = IdOf(InstalledMeta(modMetaPath));
        Assert.Multiple(() =>
        {
            Assert.That(id, Is.Not.Null.And.Not.EqualTo(ArchiveId));
            Assert.That(IdOf(InstalledMeta(MetaPath)), Is.EqualTo(ArchiveId));
            Assert.That(Describe(AtlasFrames()), Is.SupersetOf(SeededFrames));
            Assert.That(ShapesOf(AtlasFrames(), id ?? ""), Is.EqualTo(new[] { ModFrameShape, ModFrameShape }));
        });
    }

    [Test]
    public void ShouldMergeAReplaceIdIntoASpriteAnEarlierModWrote()
    {
        const string secondPath = "animations/Placeables/Mod/spr_mod_lamp.meta.toml";
        Install(
            Mod(NewMetaPath, ModMeta(metaLine: $"id = \"{ModId}\""), shipsPng: true),
            Mod(secondPath, ModMeta(metaLine: $"replace_id = \"{ModId}\""), shipsPng: true));

        Assert.Multiple(() =>
        {
            Assert.That(HasEntry(secondPath), Is.False);
            Assert.That(IdOf(InstalledMeta(NewMetaPath)), Is.EqualTo(ModId));
        });
    }

    [Test]
    public void ShouldReportARefusedTagInAReplacementMetaAndKeepIt()
    {
        const string tag = "outfit=base,base_haed";
        var findings = InstallCapturingFindings(Mod(ReplacementMetaPath, ModMeta(assetLine: $"tags = [\"{tag}\"]"), shipsPng: true));

        Assert.Multiple(() =>
        {
            Assert.That(findings, Has.Exactly(1).Contains(MetaPath).And.Contains(tag));
            Assert.That(TagsOf(InstalledMeta(MetaPath)), Does.Contain(tag));
        });
    }

    [Test]
    public void ShouldReportARefusedTagInAMetaAtTheSpritesPathAndKeepIt()
    {
        const string tag = "outfti=base,base_head";
        var findings = InstallCapturingFindings(Mod(MetaPath, ModMeta(assetLine: $"tags = [\"{tag}\"]"), shipsPng: true));

        Assert.Multiple(() =>
        {
            Assert.That(findings, Has.Exactly(1).Contains(MetaPath).And.Contains(tag));
            Assert.That(TagsOf(InstalledMeta(MetaPath)), Does.Contain(tag));
        });
    }

    [Test]
    public void ShouldNotReportTagsTheGameAccepts()
    {
        var findings = InstallCapturingFindings(Mod(ReplacementMetaPath,
            ModMeta(assetLine: $"tags = [\"{OutlineA}\", \"manual-load\", \"outfit=base,base_head\"]"), shipsPng: true));

        Assert.That(findings, Is.Empty);
    }

    private void Install(params MockMod[] mods)
    {
        using var archive = ZipFile.Open(_zipPath, ZipArchiveMode.Update);
        var modifier = new ZipFileModifier(archive);
        var mapping = new Dictionary<string, string>(StringComparer.OrdinalIgnoreCase);
        var atlasUtils = new AtlasUtilities("atlases", modifier);
        var owners = new SpriteMetaOwners(modifier);
        IDManager.CollectUsedIds(atlasUtils.GetAtlases(), modifier);

        foreach (var mod in mods)
        {
            var information = new TOMLCollector().Collect(mod);
            new ImageInstaller(mapping, atlasUtils, modifier).Install(mod, information, (_, _) => { });
            new TOMLInstaller(mapping, modifier, owners).Install(mod, information, (_, _) => { });
        }

        atlasUtils.Flush();
    }

    private List<string> InstallCapturingFindings(MockMod mod)
    {
        var findings = new List<string>();
        void Capture(object? _, LogAddedEventArgs e)
        {
            if (e.Message.Contains("! sprite tags")) findings.Add(e.Message);
        }

        Logger.LogAdded += Capture;
        try
        {
            Install(mod);
        }
        finally
        {
            Logger.LogAdded -= Capture;
        }

        return findings;
    }

    private static string ModMeta(string metaLine = "", string assetLine = "") => $"""
        [meta_properties]
        asset_kind = "Animation"
        {metaLine}

        [asset_properties]
        atlas = "Default"
        frame_size = [8, 8]
        frame_len = 2
        {assetLine}
        """;

    private static MockMod Mod(string metaPath, string meta, bool shipsPng)
    {
        var mod = new MockMod(new Dictionary<string, object> { [metaPath] = meta });
        if (!shipsPng) return mod;

        using var image = new Image<Rgba32>(16, 8, new Rgba32(18, 1, 0, 255));
        using var stream = new MemoryStream();
        image.SaveAsPng(stream);
        mod.SetFile(metaPath[..^".meta.toml".Length] + ".png", stream.ToArray());
        return mod;
    }

    private bool HasEntry(string path)
    {
        using var archive = ZipFile.OpenRead(_zipPath);
        return archive.GetEntry(path) is not null;
    }

    private TomlTable InstalledMeta(string path)
    {
        using var archive = ZipFile.OpenRead(_zipPath);
        var entry = archive.GetEntry(path);
        Assert.That(entry, Is.Not.Null, $"the archive has no '{path}'");
        using var reader = new StreamReader(entry!.Open());
        return Toml.ParseDocument(reader.ReadToEnd());
    }

    private List<(string Id, int[] Placement)> AtlasFrames()
    {
        var entries = ValueAt(InstalledMeta(AtlasMetaPath), "asset_properties.animations") as TomlTableArray
                      ?? new TomlTableArray();

        return entries
            .SelectMany(entry =>
            {
                var placement = ((TomlArray)entry["placement"]).Select(Convert.ToInt32).ToArray();
                return ((TomlArray)entry["texture_ids"]).OfType<string>().Select(id => (id, placement));
            })
            .ToList();
    }

    private static List<string> ShapesOf(List<(string Id, int[] Placement)> frames, string id) =>
        frames
            .Where(f => f.Id.StartsWith(id + "::", StringComparison.Ordinal))
            .Select(f => string.Join(",", f.Placement.Skip(2)))
            .ToList();

    private static List<string> Describe(List<(string Id, int[] Placement)> frames) =>
        frames.Select(f => $"{f.Id} at {string.Join(",", f.Placement)}").ToList();

    private static string? IdOf(TomlTable meta) => ValueAt(meta, "meta_properties.id") as string;

    private static string[] TagsOf(TomlTable meta) =>
        (ValueAt(meta, "asset_properties.tags") as TomlArray)?.OfType<string>().ToArray() ?? [];

    private static object? ValueAt(TomlTable table, string dottedKey)
    {
        object? current = table;
        foreach (var key in dottedKey.Split('.'))
            current = current is TomlTable step && step.TryGetValue(key, out var next) ? next : null;
        return current;
    }

    private static void WriteEntry(ZipArchive archive, string name, string content)
    {
        using var stream = archive.CreateEntry(name).Open();
        stream.Write(Encoding.UTF8.GetBytes(content));
    }
}
