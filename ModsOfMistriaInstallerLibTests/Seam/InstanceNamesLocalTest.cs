using Garethp.ModsOfMistriaInstallerLib.Seam;

namespace ModsOfMistriaInstallerLibTests.Seam;

// The names an instance variable could have, collected from the real pristine
// engine source, read-only. Skipped where no pristine archive exists (CI).
// Where one does, this shows the collector finds the variables the engine's
// instances are known to hold, and that the generated file stays a size the
// engine loads without notice.
[TestFixture]
public class InstanceNamesLocalTest
{
    private static string PristineZipPath()
    {
        var path = Environment.GetEnvironmentVariable("MOMI_PRISTINE_ZIP");
        if (string.IsNullOrEmpty(path) || !File.Exists(path))
            Assert.Ignore("no pristine archive (set MOMI_PRISTINE_ZIP to a disposable copy's assets zip)");
        return path!;
    }

    [Test]
    public void ShouldCollectTheVariablesTheEngineGivesItsInstances()
    {
        using var pristine = new ZipPristineSource(PristineZipPath());

        var names = InstanceNameCollector.Collect(pristine);

        // A monster's health, a field of the game object, and the engine's own
        // position and drawing variables, each read by the engine's GML.
        Assert.That(names, Is.SupersetOf(new[] { "hit_points", "last_serde_path", "x", "y", "depth", "image_alpha" }));
        Assert.That(names, Is.Ordered.Using((IComparer<string>)StringComparer.Ordinal));
        Assert.That(names, Is.Unique);
        Assert.That(names.Count, Is.InRange(4000, 30000),
            "thousands of names, since the engine's GML spells that many, and not so many that trying them all is slow");

        var rendered = InstanceNamesRenderer.Render(names);
        Assert.That(rendered.Length, Is.LessThan(1_000_000), "the generated file stays well under a megabyte");
        TestContext.Out.WriteLine($"{names.Count} names, {rendered.Length} characters rendered");
    }
}
