using System.IO.Compression;
using System.Text;
using Garethp.ModsOfMistriaInstallerLib.Seam;

namespace ModsOfMistriaInstallerLibTests.Seam;

[TestFixture]
public class ZipPristineSourceTest
{
    private string _root = "";
    private string _zipPath = "";

    [SetUp]
    public void CreateTempDir()
    {
        _root = Path.Combine(Path.GetTempPath(), "momi_pristine_" + Path.GetRandomFileName());
        Directory.CreateDirectory(_root);
        _zipPath = Path.Combine(_root, "assets.zip");
    }

    [TearDown]
    public void RemoveTempDir()
    {
        Directory.Delete(_root, true);
    }

    private void WriteZip(params string[] names)
    {
        if (File.Exists(_zipPath)) File.Delete(_zipPath);
        using var archive = ZipFile.Open(_zipPath, ZipArchiveMode.Create);
        foreach (var name in names)
        {
            using var stream = archive.CreateEntry(name).Open();
            stream.Write(Encoding.UTF8.GetBytes("// x\n"));
        }
    }

    [Test]
    public void ShouldAnswerMembershipFromTheCachedSet()
    {
        WriteZip("a.gml", "b.gml");

        using var pristine = new ZipPristineSource(_zipPath);

        Assert.That(pristine.Has("a.gml"), Is.True);
        Assert.That(pristine.Has("b.gml"), Is.True);
        Assert.That(pristine.Has("ghost.gml"), Is.False);
        Assert.That(pristine.Read("a.gml"), Is.EqualTo(Encoding.UTF8.GetBytes("// x\n")));
        Assert.That(pristine.Read("ghost.gml"), Is.Null);
    }

    [Test]
    public void ShouldAnswerForTheNewArchiveAfterReopen()
    {
        // a game update swaps the zip: a fresh accessor must answer for the
        // NEW archive, never the old name set
        WriteZip("a.gml");
        var first = new ZipPristineSource(_zipPath);
        Assert.That(first.Has("a.gml"), Is.True);
        first.Dispose();

        WriteZip("b.gml");

        using var second = new ZipPristineSource(_zipPath);
        Assert.That(second.Has("a.gml"), Is.False);
        Assert.That(second.Has("b.gml"), Is.True);
    }

    [Test]
    public void ShouldThrowWhenTheArchiveIsMissing()
    {
        Assert.Throws<FileNotFoundException>(() => new ZipPristineSource(_zipPath));
    }

    [Test]
    public void ShouldInventoryAssetIdentifiers()
    {
        WriteZip(
            "animations/UI/spr_backplate.meta.toml",
            "animations/UI/spr_backplate.png",
            "animations/UI/readme.meta.toml",
            "tiled/rooms/Farm/rm_barn.meta.toml",
            "gml/objects/things/obj_crate.gml",
            "gml/scripts/Helper.gml");

        using var pristine = new ZipPristineSource(_zipPath);

        var names = pristine.AssetNames();
        Assert.That(names, Is.EquivalentTo(new[] { "spr_backplate", "rm_barn", "obj_crate" }));
    }

    [Test]
    public void ShouldListGmlFilesSorted()
    {
        WriteZip("gml/objects/B.gml", "gml/objects/A.gml", "sprites/x.png",
            "gml/notes.txt");

        using var pristine = new ZipPristineSource(_zipPath);

        Assert.That(pristine.GmlFiles(), Is.EqualTo(new[]
        {
            "gml/objects/A.gml",
            "gml/objects/B.gml",
        }));
    }
}
