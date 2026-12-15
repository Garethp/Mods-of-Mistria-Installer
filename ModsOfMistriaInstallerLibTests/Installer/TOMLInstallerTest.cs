using ModsOfMistriaInstallerLibTests.Fixtures;
using ModsOfMistriaInstallerLibTests.TestUtils;

namespace ModsOfMistriaInstallerLibTests.Installer;

[TestFixture]
public class TOMLInstallerTest
{
    [Test]
    public void ShouldFoldARetiredAtlasCategoryInTheInstalledMeta()
    {
        var installed = InstallAnimationMeta("""
            [asset_properties]
            frame_size = [8, 8]
            atlas = "Shadow"
            """);

        Assert.That(installed, Does.Contain("atlas = \"Default\""));
        Assert.That(installed, Does.Not.Contain("Shadow"));
    }

    [Test]
    public void ShouldKeepACustomAtlasCategory()
    {
        var installed = InstallAnimationMeta("""
            [asset_properties]
            frame_size = [8, 8]
            atlas = "MossCavernWorld"
            """);

        Assert.That(installed, Does.Contain("atlas = \"MossCavernWorld\""));
    }

    // This installs one animation meta and returns the text written at its path in the archive.
    private static string InstallAnimationMeta(string metaToml)
    {
        var mod = new MockMod(new Dictionary<string, object>
        {
            { "animations/Modded/spr_test_thing.meta.toml", metaToml },
        });
        var modifier = new MockFileModifier(new Dictionary<string, string>());

        new MockInstaller().InstallMod(mod, modifier);

        return modifier.GetFile(Path.Combine("animations", "Modded", "spr_test_thing.meta.toml"));
    }
}
