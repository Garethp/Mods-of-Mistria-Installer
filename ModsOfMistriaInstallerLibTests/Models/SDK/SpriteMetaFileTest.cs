using Garethp.ModsOfMistriaInstallerLib.Models.SDK;
using Tomlyn;

namespace ModsOfMistriaInstallerLibTests.Models.SDK;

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

    private static SpriteMetaFile Parse(string toml) => TomlSerializer.Deserialize<SpriteMetaFile>(toml)!;
}
