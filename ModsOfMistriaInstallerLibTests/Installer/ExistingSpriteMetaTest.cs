using System.IO.Compression;
using System.Text;
using Garethp.ModsOfMistriaInstallerLib.Collector;
using Garethp.ModsOfMistriaInstallerLib.Installer;
using Garethp.ModsOfMistriaInstallerLib.Utils;
using ModsOfMistriaInstallerLibTests.Fixtures;
using SixLabors.ImageSharp;
using SixLabors.ImageSharp.PixelFormats;
using Tomlyn.Model;

namespace ModsOfMistriaInstallerLibTests.Installer;

// A mod's animation meta that lands on a sprite meta the archive already holds
// keeps that sprite's id, because other sprites and shapes link to a sprite by
// its id. These cases drive the image installer and then the TOML installer,
// the order a real install runs them in, over a zip that holds one sprite meta
// and the atlas page with its frames.
[TestFixture]
public class ExistingSpriteMetaTest
{
    private const string MetaPath = "animations/Placeables/Test/spr_test_lamp.meta.toml";
    private const string NewMetaPath = "animations/Placeables/Test/spr_test_new_lamp.meta.toml";
    private const string AtlasMetaPath = "atlases/DefaultAtlas_0.meta.toml";
    private const string AtlasPngPath = "atlases/DefaultAtlas_0.png";

    // The sprite meta at MetaPath carries this id.
    private const string ArchiveId = "a1a1a1a1a1a1a1a1";

    // Another sprite has its frames on the same atlas page.
    private const string OtherId = "b2b2b2b2b2b2b2b2";

    private const string ModId = "c3c3c3c3c3c3c3c3";

    private const string OutlineA = "outline=1000000000000001";
    private const string OutlineB = "outline=1000000000000002";

    // A seeded placement trims its 8x8 frame to the middle 4x4, and a mod
    // frame is opaque whole, so its placement keeps the full 8x8. A placement
    // without its position on the page tells the two apart wherever the packer
    // puts a mod frame.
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

        // The game's archive carries the directory entry, and atlas discovery keys on it.
        archive.CreateEntry("atlases/");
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
            Assert.That(frames.Select(f => f.Id), Is.EquivalentTo(SeededIds),
                "the mod's frames take the archive's id and no other id is created");
            Assert.That(ShapesOf(frames, ArchiveId), Has.All.EqualTo(ModFrameShape),
                "the archive's id holds the mod's frames and the seeded frames leave the page");
        });
    }

    [Test]
    public void ShouldKeepTheIdOfTheMetaAModMetaWithoutAPngLandsOn()
    {
        Install(Mod(MetaPath, ModMeta(), shipsPng: false));

        Assert.Multiple(() =>
        {
            Assert.That(IdOf(InstalledMeta(MetaPath)), Is.EqualTo(ArchiveId));
            Assert.That(Describe(AtlasFrames()), Is.EquivalentTo(SeededFrames),
                "a mod meta without a PNG leaves the sprite's frames on the page");
        });
    }

    [TestCase(true)]
    [TestCase(false)]
    public void ShouldKeepTheModMetasOwnIdOverTheIdOfTheMetaItLandsOn(bool shipsPng)
    {
        Install(Mod(MetaPath, ModMeta(metaLine: $"id = \"{ModId}\""), shipsPng));

        Assert.That(IdOf(InstalledMeta(MetaPath)), Is.EqualTo(ModId));
        if (shipsPng)
            Assert.That(ShapesOf(AtlasFrames(), ModId), Is.EqualTo(new[] { ModFrameShape, ModFrameShape }),
                "the mod's frames are packed under the mod's own id");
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
            }), "replace_id replaces only the frames of the id it names");
            Assert.That(ShapesOf(frames, OtherId), Has.All.EqualTo(ModFrameShape),
                "the frames under the replace_id are the mod's");
        });
    }

    [TestCase(true)]
    [TestCase(false)]
    public void ShouldGenerateANewIdForAPathTheArchiveDoesNotHold(bool shipsPng)
    {
        Install(Mod(NewMetaPath, ModMeta(), shipsPng));

        var id = IdOf(InstalledMeta(NewMetaPath));
        Assert.That(id, Is.Not.Null.And.Not.Empty);

        string[] expectedIds = shipsPng ? [.. SeededIds, $"{id}::0", $"{id}::1"] : SeededIds;
        Assert.Multiple(() =>
        {
            Assert.That(id, Is.Not.EqualTo(ArchiveId).And.Not.EqualTo(OtherId));
            Assert.That(AtlasFrames().Select(f => f.Id), Is.EquivalentTo(expectedIds));
        });
    }

    [TestCase(true)]
    [TestCase(false)]
    public void ShouldMergeTheModMetasTagsByKindIntoTheMetaItLandsOn(bool shipsPng)
    {
        Install(Mod(MetaPath, ModMeta(assetLine: $"tags = [\"{OutlineB}\", \"manual-load\"]"), shipsPng));

        Assert.That(TagsOf(InstalledMeta(MetaPath)),
            Is.EquivalentTo(new[] { OutlineB, "keep_texture_cpu", "manual-load" }));
    }

    [TestCase(true)]
    [TestCase(false)]
    public void ShouldKeepTheTagsOfTheMetaItLandsOnWhenTheModMetaHasNone(bool shipsPng)
    {
        Install(Mod(MetaPath, ModMeta(), shipsPng));

        Assert.That(TagsOf(InstalledMeta(MetaPath)), Is.EquivalentTo(new[] { OutlineA, "keep_texture_cpu" }));
    }

    [TestCase(true)]
    [TestCase(false)]
    public void ShouldKeepTheKeysOfTheMetaItLandsOnThatTheModMetaDoesNotName(bool shipsPng)
    {
        Install(Mod(MetaPath, ModMeta(), shipsPng));

        var installed = InstalledMeta(MetaPath);
        Assert.Multiple(() =>
        {
            Assert.That(ValueAt(installed, "asset_properties.offset.horizontal"), Is.EqualTo(4.0));
            Assert.That(ValueAt(installed, "asset_properties.offset.vertical"), Is.EqualTo(7.0));
            Assert.That(ValueAt(installed, "asset_properties.duration"), Is.EqualTo(new[] { 0.1, 0.1 }));
        });
    }

    // Runs the image installer and then the TOML installer over the archive,
    // with the shared id mapping and atlas a real install hands them, and then
    // saves the atlas pages.
    private void Install(MockMod mod)
    {
        using var archive = ZipFile.Open(_zipPath, ZipArchiveMode.Update);
        var modifier = new ZipFileModifier(archive);
        var mapping = new Dictionary<string, string>(StringComparer.OrdinalIgnoreCase);
        var atlasUtils = new AtlasUtilities("atlases", modifier);
        IDManager.CollectUsedIds(atlasUtils.GetAtlases(), modifier);

        var information = new TOMLCollector().Collect(mod);
        new ImageInstaller(mapping, atlasUtils, modifier).Install(mod, information, (_, _) => { });
        new TOMLInstaller(mapping, modifier).Install(mod, information, (_, _) => { });
        atlasUtils.Flush();
    }

    // Builds a mod meta for a two frame strip of 8x8 frames. It names no id and
    // no replace_id unless metaLine does, and assetLine adds a key to its
    // asset_properties.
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

    // Builds a mod that ships one animation meta. When shipsPng is set, a two
    // frame strip that is opaque whole sits beside the meta.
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

    private TomlTable InstalledMeta(string path)
    {
        using var archive = ZipFile.OpenRead(_zipPath);
        var entry = archive.GetEntry(path);
        Assert.That(entry, Is.Not.Null, $"the archive has no '{path}'");
        using var reader = new StreamReader(entry!.Open());
        return Toml.ParseDocument(reader.ReadToEnd());
    }

    // Returns every texture id on the atlas page, paired with the placement of
    // the entry that holds it.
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

    // Returns the placement of each frame under an id, without the frame's
    // position on the page.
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

    // Returns the value at a dotted key path, or null when a step is missing.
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
