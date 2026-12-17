using System.IO.Compression;
using System.Text;
using Garethp.ModsOfMistriaInstallerLib;
using Garethp.ModsOfMistriaInstallerLib.Store;
using Garethp.ModsOfMistriaInstallerLib.Tools;
using ModsOfMistriaInstallerLibTests.Fixtures;
using ModsOfMistriaInstallerLibTests.TestUtils;
using ModsOfMistriaInstallerLibTests.Utils;
using Tomlyn;
using Tomlyn.Model;

namespace ModsOfMistriaInstallerLibTests.EndToEndTests;

// Furniture installs through the whole installer over a synthetic store. The
// game reads an outline or a shadow from a tag on the source sprite's meta,
// whose value is the target sprite's id, so these cases read the installed
// metas and pin that every link lands as such a tag.
[TestFixture]
public class FurnitureTest
{
    private const string OutlinesJson = "data_files/animation/outlines.json";
    private const string ShadowManifestJson = "data_files/animation/shadow_manifest.json";

    private string _fom = "";

    [SetUp]
    public void CreateSyntheticInstall()
    {
        _fom = Path.Combine(Path.GetTempPath(), "momi_furniture_" + Path.GetRandomFileName());
        var configDir = Path.Combine(_fom, "config");
        Directory.CreateDirectory(configDir);

        // The archive holds the synthetic engine and the empty locations table
        // that the location pre-pass reads on every install.
        using (var archive = ZipFile.Open(Path.Combine(_fom, "assets.zip"), ZipArchiveMode.Create))
        {
            WriteEntry(archive, "gml/objects/Game.gml", SyntheticLayer.PristineGame);
            WriteEntry(archive, "gml/objects/Other.gml", SyntheticLayer.PristineOther);
            WriteEntry(archive, "fiddle/locations.toml", "");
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
    public void ShouldTagTheIconAndMaskOfAFurnitureDefinition()
    {
        var mod = new MockMod(new Dictionary<string, object>
        {
            ["momi/furniture/test_set.toml"] = """
                [test_window]
                name = "Test Window"
                description = "A window to test with."
                sprite = "spr_furniture_test_window"
                frame_size = [18, 18]
                size = [1, 1]
                """,
            ["animations/Placeables/Furniture/spr_furniture_test_window_mask.png"] = Png("ui.png"),
            ["animations/Placeables/Furniture/spr_furniture_test_window_shadow.png"] = Png("ui.png"),
        });

        Install(mod);

        using var live = ZipFile.OpenRead(new AssetsStore(_fom).LivePath);
        const string icons = "animations/Item Icons/Placeables/Furniture/Modded";
        const string objects = "animations/Placeables/Furniture";

        Assert.That(Tags(live, $"{icons}/spr_ui_item_furniture_test_window.meta.toml"),
            Is.EqualTo(new[] { "outline=" + Id(live, $"{icons}/spr_ui_item_furniture_test_window_outline.meta.toml") }));
        Assert.That(Tags(live, $"{objects}/spr_furniture_test_window_mask.meta.toml"),
            Is.EqualTo(new[] { "shadow=" + Id(live, $"{objects}/spr_furniture_test_window_shadow.meta.toml") }));

        Assert.That(live.GetEntry(OutlinesJson), Is.Null);
        Assert.That(live.GetEntry(ShadowManifestJson), Is.Null);
    }

    [Test]
    public void ShouldTagTheIconAndObjectOfCompactFurniture()
    {
        var mod = new MockMod(new Dictionary<string, object>
        {
            ["momi/furniture/images/objects/spr_test_lamp.png"] = Png("ui.png"),
            ["momi/furniture/images/objects/spr_test_lamp_shadow.png"] = Png("ui.png"),
            ["momi/furniture/images/ui/spr_ui_item_test_lamp.png"] = Png("ui.png"),
            ["momi/furniture/images/ui/spr_ui_item_test_lamp_outline.png"] = Png("outline.png"),
        });

        Install(mod);

        using var live = ZipFile.OpenRead(new AssetsStore(_fom).LivePath);
        const string icons = "animations/Item Icons/Placeables/Furniture/Modded Furniture";
        const string objects = "animations/Placeables/Furniture/Modded Furniture";

        Assert.That(Tags(live, $"{icons}/spr_ui_item_test_lamp.meta.toml"),
            Is.EqualTo(new[] { "outline=" + Id(live, $"{icons}/spr_ui_item_test_lamp_outline.meta.toml") }));
        Assert.That(Tags(live, $"{objects}/spr_test_lamp.meta.toml"),
            Is.EqualTo(new[] { "shadow=" + Id(live, $"{objects}/spr_test_lamp_shadow.meta.toml") }));

        Assert.That(live.GetEntry(OutlinesJson), Is.Null);
        Assert.That(live.GetEntry(ShadowManifestJson), Is.Null);
    }

    [Test]
    public void ShouldNotMakeACompactSpriteItsOwnShadow()
    {
        var mod = new MockMod(new Dictionary<string, object>
        {
            ["momi/furniture/images/objects/spr_test_lamp_south.png"] = Png("ui.png"),
            ["momi/furniture/images/objects/spr_test_lamp_shadow_south.png"] = Png("ui.png"),
        });

        Install(mod);

        using var live = ZipFile.OpenRead(new AssetsStore(_fom).LivePath);
        const string objects = "animations/Placeables/Furniture/Modded Furniture";

        Assert.That(Tags(live, $"{objects}/spr_test_lamp_shadow_south.meta.toml"), Is.Empty);
    }

    private void Install(MockMod mod)
    {
        var result = new ModInstaller(_fom, "").InstallMods([mod], (_, _) => { },
            gateMode: CompileGateMode.Off);
        Assert.That(result.Skipped, Is.Empty);
    }

    private static byte[] Png(string name) => FixtureHandler.ReadAllBytes($"OutfitMod/{name}");

    private static string[] Tags(ZipArchive live, string path) =>
        Meta(live, path).TryGetValue("asset_properties", out var props) && props is TomlTable properties &&
        properties.TryGetValue("tags", out var tags) && tags is TomlArray array
            ? array.OfType<string>().ToArray()
            : [];

    private static string Id(ZipArchive live, string path)
    {
        var id = Meta(live, path).TryGetValue("meta_properties", out var props) && props is TomlTable properties &&
                 properties.TryGetValue("id", out var value)
            ? value as string
            : null;
        Assert.That(id, Is.Not.Null.And.Not.Empty, $"the meta at '{path}' has no id");
        return id!;
    }

    private static TomlTable Meta(ZipArchive live, string path)
    {
        var entry = live.GetEntry(path);
        Assert.That(entry, Is.Not.Null, $"the archive has no '{path}'");
        using var reader = new StreamReader(entry!.Open());
        return TomlSerializer.Deserialize<TomlTable>(reader.ReadToEnd())!;
    }

    private static void WriteEntry(ZipArchive archive, string name, string content)
    {
        using var stream = archive.CreateEntry(name).Open();
        stream.Write(Encoding.UTF8.GetBytes(content));
    }
}
