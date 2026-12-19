using Garethp.ModsOfMistriaInstallerLib;
using Garethp.ModsOfMistriaInstallerLib.Installer;
using Garethp.ModsOfMistriaInstallerLib.Models.SDK;
using Garethp.ModsOfMistriaInstallerLib.Utils;
using ModsOfMistriaInstallerLibTests.Fixtures;
using ModsOfMistriaInstallerLibTests.TestUtils;
using SixLabors.ImageSharp;
using SixLabors.ImageSharp.PixelFormats;
using Tomlyn;

namespace ModsOfMistriaInstallerLibTests.Installer;

// Tests the images/replace/ path for atlas-less game sprites. Wrapping textures such as
// the title screen clouds have no `atlas` key and render from their standalone PNG.
[TestFixture]
public class ImageInstallerTest
{
    private const string GameMetaPath = "animations/Title Screen/spr_test_clouds.meta.toml";
    private const string GamePngPath  = "animations/Title Screen/spr_test_clouds.png";

    private const string AtlasLessMeta = """
        [meta_properties]
        id = "19f4c499cafbf498"
        asset_kind = "Animation"

        [asset_properties]
        frame_size = [8, 8]
        """;

    [Test]
    public void ShouldWriteAnAtlasLessReplacementOverTheStandalonePng()
    {
        var pngBytes = MakePng(8, 8);
        var (modifier, statuses) = InstallReplacement(pngBytes, AtlasLessMeta);

        Assert.Multiple(() =>
        {
            Assert.That(modifier.HasBinaryFile(GamePngPath), Is.True,
                "the standalone PNG next to the game meta should be overwritten");
            Assert.That(modifier.GetBinaryFile(GamePngPath), Is.EqualTo(pngBytes),
                "the PNG must land byte-exact");
            Assert.That(statuses, Has.Some.Contains("standalone PNG"),
                "the direct write should be reported, not silent");
        });

        // The rewritten game meta keeps its identity and never gains an atlas.
        var meta = TomlSerializer.Deserialize<SpriteMetaFile>(modifier.GetFile(GameMetaPath));
        Assert.Multiple(() =>
        {
            Assert.That(meta.Meta?.Id, Is.EqualTo("19f4c499cafbf498"));
            Assert.That(meta.Asset?.Atlas, Is.Null);
        });
    }

    [Test]
    public void ShouldResizeTheMetaWhenTheReplacementDiffersAndStillWriteThePng()
    {
        var pngBytes = MakePng(16, 16);
        var (modifier, _) = InstallReplacement(pngBytes, AtlasLessMeta);

        var meta = TomlSerializer.Deserialize<SpriteMetaFile>(modifier.GetFile(GameMetaPath));
        Assert.Multiple(() =>
        {
            Assert.That(modifier.GetBinaryFile(GamePngPath), Is.EqualTo(pngBytes));
            Assert.That(meta.Asset?.FrameWidth, Is.EqualTo(16));
            Assert.That(meta.Asset?.FrameHeight, Is.EqualTo(16));
        });
    }

    [Test]
    public void ShouldStillSkipWhenTheWidthDoesNotDivideByTheFrameCount()
    {
        // A 9px strip with frame_len = 2 still fails the divisibility guard.
        var pngBytes = MakePng(9, 8);
        var (modifier, statuses) = InstallReplacement(pngBytes, """
            [meta_properties]
            id = "19f4c499cafbf498"
            asset_kind = "Animation"

            [asset_properties]
            frame_size = [8, 8]
            frame_len = 2
            """);

        Assert.Multiple(() =>
        {
            Assert.That(modifier.HasBinaryFile(GamePngPath), Is.False);
            Assert.That(statuses, Has.Some.Contains("not divisible"));
        });
    }

    [Test]
    public void ShouldMergeTheReplacementMetasTagsByKindIntoTheGameMeta()
    {
        var (modifier, _) = InstallReplacement(MakePng(8, 8), """
            [meta_properties]
            id = "19f4c499cafbf498"
            asset_kind = "Animation"

            [asset_properties]
            frame_size = [8, 8]
            tags = ["shadow=fa3c5451f9fcc54b", "outline=917b4a664db61", "manual-load"]
            """, """
            [asset_properties]
            tags = ["outline=1000000000000002", "outfit=test_outfit,torso"]
            """);

        var meta = TomlSerializer.Deserialize<SpriteMetaFile>(modifier.GetFile(GameMetaPath))!;
        Assert.That(meta.Asset?.Tags, Is.EquivalentTo(new[]
        {
            "shadow=fa3c5451f9fcc54b", "manual-load", "outline=1000000000000002", "outfit=test_outfit,torso",
        }));
    }

    // The game draws a manual-load sprite from its own PNG at boot, before any atlas exists.
    [Test]
    public void ShouldAlsoWriteTheStandalonePngForAManualLoadSprite()
    {
        var pngBytes = MakePng(8, 8);
        var (modifier, statuses) = InstallReplacement(pngBytes, """
            [meta_properties]
            id = "19f4c499cafbf498"
            asset_kind = "Animation"

            [asset_properties]
            frame_size = [8, 8]
            atlas = "UI"
            tags = ["manual-load"]
            """);

        Assert.Multiple(() =>
        {
            Assert.That(modifier.GetBinaryFile(GamePngPath), Is.EqualTo(pngBytes));
            Assert.That(statuses, Has.Some.Contains("manual-load"));
        });
    }

    [Test]
    public void ShouldNotWriteTheStandalonePngForAnOrdinaryAtlasSprite()
    {
        var (modifier, _) = InstallReplacement(MakePng(8, 8), """
            [meta_properties]
            id = "19f4c499cafbf498"
            asset_kind = "Animation"

            [asset_properties]
            frame_size = [8, 8]
            atlas = "UI"
            """);

        Assert.That(modifier.HasBinaryFile(GamePngPath), Is.False);
    }

    // Installs one images/replace/ mod against a game tree holding a single sprite.
    // A mod meta, when given, sits next to the replacement PNG.
    private static (MockFileModifier, List<string>) InstallReplacement(byte[] pngBytes, string gameMeta,
        string? modMeta = null)
    {
        var mod = new MockMod(new Dictionary<string, object>
        {
            { "images/replace/spr_test_clouds.png", pngBytes },
        });
        if (modMeta is not null) mod.SetFile("images/replace/spr_test_clouds.meta.toml", modMeta);
        var modifier = new MockFileModifier(new Dictionary<string, string>
        {
            { GameMetaPath, gameMeta },
        });

        var statuses = new List<string>();
        new ImageInstaller(
                new Dictionary<string, string>(StringComparer.OrdinalIgnoreCase),
                new AtlasUtilities("", modifier),
                modifier)
            .Install(mod, new GeneratedInformation(), (status, _) => statuses.Add(status));

        return (modifier, statuses);
    }

    private static byte[] MakePng(int width, int height)
    {
        using var image = new Image<Rgba32>(width, height);
        image[0, 0] = new Rgba32(18, 1, 0, 255);   // A distinctive pixel makes byte equality meaningful.

        using var stream = new MemoryStream();
        image.SaveAsPng(stream);
        return stream.ToArray();
    }
}
