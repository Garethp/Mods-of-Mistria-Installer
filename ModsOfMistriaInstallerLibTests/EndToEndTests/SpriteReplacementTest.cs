using System.IO.Compression;
using System.Text;
using Garethp.ModsOfMistriaInstallerLib;
using Garethp.ModsOfMistriaInstallerLib.Store;
using Garethp.ModsOfMistriaInstallerLib.Tools;
using Garethp.ModsOfMistriaInstallerLib.Utils;
using ModsOfMistriaInstallerLibTests.Fixtures;
using ModsOfMistriaInstallerLibTests.TestUtils;
using SixLabors.ImageSharp;
using SixLabors.ImageSharp.PixelFormats;
using Tomlyn.Model;

namespace ModsOfMistriaInstallerLibTests.EndToEndTests;

// Each route that replaces a vanilla sprite leaves one meta on its id, with its tags.
[TestFixture]
public class SpriteReplacementTest
{
    private const string LampPath = "animations/Placeables/Test/spr_test_lamp.meta.toml";
    private const string LampId = "a1a1a1a1a1a1a1a1";
    private static readonly string[] LampTags = ["outline=1000000000000001", "keep_texture_cpu"];

    // Seeded frames trim to 4x4 and opaque mod frames keep 8x8, wherever they are packed.
    private const string ModFrameShape = "8,8,8,8,0,0";

    private const string LampMeta = $"""
        [meta_properties]
        id = "{LampId}"
        asset_kind = "Animation"

        [asset_properties]
        frame_size = [8, 8]
        atlas = "Default"
        frame_len = 2
        duration = [0.1, 0.1]
        tags = ["outline=1000000000000001", "keep_texture_cpu"]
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
        texture_ids = ["{LampId}::0"]
        placement = [1, 1, 4, 4, 8, 8, 2, 2]

        [[asset_properties.animations]]
        texture_ids = ["{LampId}::1"]
        placement = [5, 1, 4, 4, 8, 8, 2, 2]
        """;

    private string _fom = "";

    [SetUp]
    public void CreateSyntheticInstall()
    {
        _fom = Path.Combine(Path.GetTempPath(), "momi_sprite_replacement_" + Path.GetRandomFileName());
        var configDir = Path.Combine(_fom, "config");
        Directory.CreateDirectory(configDir);

        using (var archive = ZipFile.Open(Path.Combine(_fom, "assets.zip"), ZipArchiveMode.Create))
        {
            WriteEntry(archive, "gml/objects/Game.gml", SyntheticLayer.PristineGame);
            WriteEntry(archive, "gml/objects/Other.gml", SyntheticLayer.PristineOther);
            WriteEntry(archive, "fiddle/locations.toml", "");
            archive.CreateEntry("atlases/");
            archive.CreateEntry("animations/");
            WriteEntry(archive, "atlases/DefaultAtlas_0.meta.toml", AtlasPage);
            using (var stream = archive.CreateEntry("atlases/DefaultAtlas_0.png").Open())
            using (var image = new Image<Rgba32>(64, 64))
                image.SaveAsPng(stream);
            WriteEntry(archive, LampPath, LampMeta);
        }

        var catalogPath = Path.Combine(_fom, "catalog.toml");
        File.WriteAllText(catalogPath, SyntheticLayer.CatalogToml);
        Environment.SetEnvironmentVariable("MOMI_SEAM_CATALOG", catalogPath);
        Environment.SetEnvironmentVariable("MOMI_GAME_CONFIG_DIR", configDir);
    }

    [TearDown]
    public void RemoveSyntheticInstall()
    {
        Environment.SetEnvironmentVariable("MOMI_SEAM_CATALOG", null);
        Environment.SetEnvironmentVariable("MOMI_GAME_CONFIG_DIR", null);
        Directory.Delete(_fom, true);
    }

    [Test]
    public void ShouldReplaceASpriteThroughTheReplaceFolder()
    {
        Install(Mod("images/replace/spr_test_lamp.meta.toml"));

        AssertTheLampWasReplaced();
    }

    [Test]
    public void ShouldReplaceASpriteThroughAReplaceId()
    {
        Install(Mod("animations/Placeables/Mod/spr_mod_lamp.meta.toml", $"replace_id = \"{LampId}\""));

        AssertTheLampWasReplaced();
    }

    [Test]
    public void ShouldReplaceASpriteThroughAMetaAtItsPath()
    {
        Install(Mod(LampPath));

        AssertTheLampWasReplaced();
    }

    [Test]
    public void ShouldReplaceASpriteThroughAMetaAtItsPathNamingItsId()
    {
        Install(Mod(LampPath, $"id = \"{LampId}\""));

        AssertTheLampWasReplaced();
    }

    private void AssertTheLampWasReplaced()
    {
        using var live = ZipFile.OpenRead(new AssetsStore(_fom).LivePath);
        var lamp = Meta(live, LampPath);

        Assert.Multiple(() =>
        {
            Assert.That(MetasHolding(live, LampId), Is.EqualTo(new[] { LampPath }));
            Assert.That(ValueAt(lamp, "asset_properties.tags"), Is.EqualTo(LampTags));
            Assert.That(ValueAt(lamp, "asset_properties.duration"), Is.EqualTo(new[] { 0.2, 0.2 }));
            Assert.That(FrameShapes(live, LampId), Is.EqualTo(new[] { ModFrameShape, ModFrameShape }));
        });
    }

    private void Install(MockMod mod)
    {
        var result = new ModInstaller(_fom, "").InstallMods([mod], (_, _) => { },
            gateMode: CompileGateMode.Off);
        Assert.That(result.Skipped, Is.Empty);
        Assert.That(result.Installed, Has.Count.EqualTo(1));
    }

    private static MockMod Mod(string metaPath, string metaLine = "")
    {
        using var image = new Image<Rgba32>(16, 8, new Rgba32(18, 1, 0, 255));
        using var stream = new MemoryStream();
        image.SaveAsPng(stream);

        return new MockMod(new Dictionary<string, object>
        {
            [metaPath] = $"""
                [meta_properties]
                asset_kind = "Animation"
                {metaLine}

                [asset_properties]
                atlas = "Default"
                frame_size = [8, 8]
                frame_len = 2
                duration = [0.2, 0.2]
                """,
            [metaPath[..^".meta.toml".Length] + ".png"] = stream.ToArray(),
        });
    }

    private static List<string> MetasHolding(ZipArchive live, string id) =>
        live.Entries
            .Where(entry => entry.FullName.EndsWith(".meta.toml", StringComparison.OrdinalIgnoreCase))
            .Where(entry => ValueAt(Meta(live, entry.FullName), "meta_properties.id") as string == id)
            .Select(entry => entry.FullName)
            .ToList();

    private static List<string> FrameShapes(ZipArchive live, string id) =>
        live.Entries
            .Where(entry => entry.FullName.StartsWith("atlases/") && entry.FullName.EndsWith(".meta.toml"))
            .SelectMany(entry => ValueAt(Meta(live, entry.FullName), "asset_properties.animations") as TomlTableArray
                                 ?? [])
            .SelectMany(frame => ((TomlArray)frame["texture_ids"]).OfType<string>()
                .Where(texture => texture.StartsWith(id + "::", StringComparison.Ordinal))
                .Select(_ => string.Join(",", ((TomlArray)frame["placement"]).Skip(2))))
            .ToList();

    private static TomlTable Meta(ZipArchive live, string path)
    {
        var entry = live.GetEntry(path);
        Assert.That(entry, Is.Not.Null, $"the archive has no '{path}'");
        using var reader = new StreamReader(entry!.Open());
        return Toml.ParseDocument(reader.ReadToEnd());
    }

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
