using Garethp.ModsOfMistriaInstallerLib.Seam;

namespace ModsOfMistriaInstallerLibTests.Seam;

// The objects that other objects sit under, collected from the real pristine
// engine source, read-only. Skipped where no pristine archive exists (CI).
// Where one does, this shows the collector finds the parents the engine is
// known to have, and takes no object for a parent that nothing sits under.
[TestFixture]
public class ObjectParentsLocalTest
{
    private static string PristineZipPath()
    {
        var path = Environment.GetEnvironmentVariable("MOMI_PRISTINE_ZIP");
        if (string.IsNullOrEmpty(path) || !File.Exists(path))
            Assert.Ignore("no pristine archive (set MOMI_PRISTINE_ZIP to a disposable copy's assets zip)");
        return path!;
    }

    [Test]
    public void ShouldCollectTheParentsTheEngineCreatesItsObjectsUnder()
    {
        using var pristine = new ZipPristineSource(PristineZipPath());

        var names = ObjectParentCollector.Collect(pristine);

        // The parents of the townsfolk, the monsters, and whatever the player
        // can interact with, and one parent whose name does not say it is one.
        Assert.That(names, Is.SupersetOf(new[] { "par_NPC", "par_monster", "par_interactable", "obj_cameo" }));
        Assert.That(names, Does.Not.Contain("obj_ari"), "the player's object has nothing under it");
        Assert.That(names, Is.Ordered.Using((IComparer<string>)StringComparer.Ordinal));
        Assert.That(names, Is.Unique);
        Assert.That(names.Count, Is.InRange(4, 60), "a handful of parents, far fewer than there are objects");

        TestContext.Out.WriteLine($"{names.Count} parents: {string.Join(", ", names)}");
    }
}
