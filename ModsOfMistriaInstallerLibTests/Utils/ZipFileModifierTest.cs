using System.IO.Compression;
using Garethp.ModsOfMistriaInstallerLib.Utils;

namespace ModsOfMistriaInstallerLibTests.Utils;

[TestFixture]
public class ZipFileModifierTest
{
    [TestCase("assets/")]
    [TestCase("")]
    public void ShouldKeepTheArchiveLayoutWhileTakingAssetsPrefixedNames(string root)
    {
        using var memory = new MemoryStream();
        using (var seed = new ZipArchive(memory, ZipArchiveMode.Create, true))
        using (var writer = new StreamWriter(seed.CreateEntry(root + "fiddle/a.toml").Open()))
            writer.Write("old");

        using var archive = new ZipArchive(memory, ZipArchiveMode.Update, true);
        var modifier = new ZipFileModifier(archive);

        Assert.That(modifier.Exists("assets/fiddle/a.toml"), Is.True);
        Assert.That(modifier.Read("assets/fiddle/a.toml"), Is.EqualTo("old"));
        Assert.That(modifier.FindFiles("assets/fiddle", ".toml"), Is.EqualTo(new[] { "assets/fiddle/a.toml" }));

        modifier.Write("assets/fiddle/new.toml", "new");
        modifier.Write("manifest.toml", "");

        Assert.That(archive.GetEntry(root + "fiddle/new.toml"), Is.Not.Null);
        Assert.That(archive.GetEntry("manifest.toml"), Is.Not.Null);
        Assert.That(archive.Entries.Count, Is.EqualTo(3));
    }
}
