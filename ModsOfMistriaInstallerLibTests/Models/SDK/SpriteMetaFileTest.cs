using Garethp.ModsOfMistriaInstallerLib.Models.SDK;
using Tomlyn;

namespace ModsOfMistriaInstallerLibTests.Models.SDK;

// A sprite meta merged over another keeps the tags the incoming meta does not
// mention, and the incoming tags merge by kind.
[TestFixture]
public class SpriteMetaFileTest
{
    private const string GameMeta = """
        [meta_properties]
        id = "1839f783440ff002"
        asset_kind = "Animation"

        [asset_properties]
        frame_size = [32, 24]
        atlas = "Default"
        tags = ["shadow=fa3c5451f9fcc54b", "outline=917b4a664db61", "manual-load"]
        """;

    [Test]
    public void ShouldMergeIncomingTagsByKind()
    {
        var meta = Parse(GameMeta);

        meta.Merge(Parse("""
            [asset_properties]
            tags = ["outline=1000000000000002", "outfit=test_outfit,torso"]
            """));

        Assert.That(meta.Asset?.Tags, Is.EquivalentTo(new[]
        {
            "shadow=fa3c5451f9fcc54b",
            "manual-load",
            "outline=1000000000000002",
            "outfit=test_outfit,torso",
        }));
    }

    [Test]
    public void ShouldKeepTheTagsWhenTheIncomingMetaHasNone()
    {
        var meta = Parse(GameMeta);

        meta.Merge(Parse("""
            [asset_properties]
            frame_len = 4
            """));

        Assert.Multiple(() =>
        {
            Assert.That(meta.Asset?.Tags, Is.EqualTo(new[]
            {
                "shadow=fa3c5451f9fcc54b", "outline=917b4a664db61", "manual-load",
            }));
            Assert.That(meta.Asset?.FrameCount, Is.EqualTo(4));
        });
    }

    [Test]
    public void ShouldReplaceTheOutlineAndKeepEveryOtherExistingTag()
    {
        var asset = new SpriteMetaFileAssetProperties
        {
            Tags = ["outline=917b4a664db61", "shadow=fa3c5451f9fcc54b", "outfit=test_outfit,torso", "manual-load"],
        };

        asset.Merge(new SpriteMetaFileAssetProperties { Tags = ["outline=1000000000000002"] });

        Assert.That(asset.Tags, Is.EquivalentTo(new[]
        {
            "outline=1000000000000002", "shadow=fa3c5451f9fcc54b", "outfit=test_outfit,torso", "manual-load",
        }));
    }

    [Test]
    public void ShouldKeepTheTagsForANullIncomingList()
    {
        var asset = new SpriteMetaFileAssetProperties { Tags = ["outline=917b4a664db61", "manual-load"] };

        asset.Merge(new SpriteMetaFileAssetProperties { Tags = null });

        Assert.That(asset.Tags, Is.EqualTo(new[] { "outline=917b4a664db61", "manual-load" }));
    }

    [Test]
    public void ShouldTakeTheIncomingTagsWhenThereAreNoneExisting()
    {
        var asset = new SpriteMetaFileAssetProperties();

        asset.Merge(new SpriteMetaFileAssetProperties { Tags = ["outfit=test_outfit,torso"] });

        Assert.That(asset.Tags, Is.EqualTo(new[] { "outfit=test_outfit,torso" }));
    }

    private static SpriteMetaFile Parse(string toml) => TomlSerializer.Deserialize<SpriteMetaFile>(toml)!;
}
