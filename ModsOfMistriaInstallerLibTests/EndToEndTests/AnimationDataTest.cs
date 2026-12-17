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

// A mod's animation data files install through the whole installer over a
// synthetic store. Each entry lands as a tag on its source sprite's meta, and
// these cases read the installed metas to pin that.
[TestFixture]
public class AnimationDataTest
{
    private const string Icons = "animations/Item Icons/Test";
    private const string Objects = "animations/Placeables/Test";
    private const string Player = "animations/Player/Test";

    private static readonly string[] AnimationDataFiles =
    [
        "data_files/animation/outlines.json",
        "data_files/animation/shadow_manifest.json",
        "data_files/animation/player_asset_parts.json",
        "data_files/animation/player_tools.json",
    ];

    private string _fom = "";

    [SetUp]
    public void CreateSyntheticInstall()
    {
        _fom = Path.Combine(Path.GetTempPath(), "momi_animation_data_" + Path.GetRandomFileName());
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
    public void ShouldTagTheSpritesEveryAnimationDataFileNames()
    {
        var files = new Dictionary<string, object>
        {
            ["data_files/animation/outlines.json"] =
                """{ "spr_ui_item_test_gem": "spr_ui_item_test_gem_outline" }""",
            ["data_files/animation/shadow_manifest.json"] =
                """{ "spr_test_tree": "spr_test_tree_shadow" }""",
            ["data_files/animation/player_asset_parts.json"] =
                """{ "test_top": { "torso": "spr_player_test_top_torso" } }""",
            ["data_files/animation/player_tools.json"] =
                """{ "test_axe": { "axe": { "tool": { "east": "spr_player_test_axe_tool_east" } } } }""",
        };
        AddSprite(files, Icons, "spr_ui_item_test_gem");
        AddSprite(files, Icons, "spr_ui_item_test_gem_outline");
        AddSprite(files, Objects, "spr_test_tree");
        AddSprite(files, Objects, "spr_test_tree_shadow");
        AddSprite(files, Player, "spr_player_test_top_torso");
        AddSprite(files, Player, "spr_player_test_axe_tool_east");

        Install(new MockMod(files));

        using var live = ZipFile.OpenRead(new AssetsStore(_fom).LivePath);
        Assert.That(Tags(live, $"{Icons}/spr_ui_item_test_gem.meta.toml"),
            Is.EqualTo(new[] { "outline=" + Id(live, $"{Icons}/spr_ui_item_test_gem_outline.meta.toml") }));
        Assert.That(Tags(live, $"{Objects}/spr_test_tree.meta.toml"),
            Is.EqualTo(new[] { "shadow=" + Id(live, $"{Objects}/spr_test_tree_shadow.meta.toml") }));
        Assert.That(Tags(live, $"{Player}/spr_player_test_top_torso.meta.toml"),
            Is.EqualTo(new[] { "outfit=test_top,torso" }));
        Assert.That(Tags(live, $"{Player}/spr_player_test_axe_tool_east.meta.toml"),
            Is.EqualTo(new[] { "tool=test_axe,tool,axe,east" }));

        Assert.That(AnimationDataFiles.Where(file => live.GetEntry(file) is not null), Is.Empty);
    }

    [Test]
    public void ShouldTagALinkWhoseTargetALaterModAdds()
    {
        var firstFiles = new Dictionary<string, object>
        {
            ["data_files/animation/outlines.json"] =
                """{ "spr_ui_item_test_gem": "spr_ui_item_test_gem_outline" }""",
        };
        AddSprite(firstFiles, Icons, "spr_ui_item_test_gem");

        var secondFiles = new Dictionary<string, object>();
        AddSprite(secondFiles, Icons, "spr_ui_item_test_gem_outline");

        Install(
            new MockMod(firstFiles) { Id = "test.first", DirName = "test_first" },
            new MockMod(secondFiles) { Id = "test.second", DirName = "test_second" });

        using var live = ZipFile.OpenRead(new AssetsStore(_fom).LivePath);
        Assert.That(Tags(live, $"{Icons}/spr_ui_item_test_gem.meta.toml"),
            Is.EqualTo(new[] { "outline=" + Id(live, $"{Icons}/spr_ui_item_test_gem_outline.meta.toml") }));
    }

    [Test]
    public void ShouldWriteTheOtherTagsWhenALinkIsRefused()
    {
        var files = new Dictionary<string, object>
        {
            ["data_files/animation/player_tools.json"] = """
                {
                  "test_axe": {
                    "axe": {
                      "tool": {
                        "east": "spr_player_test_axe_tool_east",
                        "west": "spr_player_test_axe_tool_west"
                      }
                    }
                  }
                }
                """,
        };
        AddSprite(files, Player, "spr_player_test_axe_tool_east");
        AddSprite(files, Player, "spr_player_test_axe_tool_west");

        Install(new MockMod(files));

        using var live = ZipFile.OpenRead(new AssetsStore(_fom).LivePath);
        Assert.That(Tags(live, $"{Player}/spr_player_test_axe_tool_east.meta.toml"),
            Is.EqualTo(new[] { "tool=test_axe,tool,axe,east" }));
        Assert.That(Tags(live, $"{Player}/spr_player_test_axe_tool_west.meta.toml"), Is.Empty);
    }

    private void Install(params MockMod[] mods)
    {
        var result = new ModInstaller(_fom, "").InstallMods([.. mods], (_, _) => { },
            gateMode: CompileGateMode.Off);
        Assert.That(result.Skipped, Is.Empty);
        Assert.That(result.Installed, Has.Count.EqualTo(mods.Length));
    }

    // Adds a single frame sprite with its meta, as a mod ships one.
    private static void AddSprite(Dictionary<string, object> files, string folder, string name)
    {
        files[$"{folder}/{name}.png"] = FixtureHandler.ReadAllBytes("OutfitMod/ui.png");
        files[$"{folder}/{name}.meta.toml"] = """
            [meta_properties]
            asset_kind = "Animation"

            [asset_properties]
            atlas = "UI"
            frame_size = [18, 18]
            """;
    }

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
