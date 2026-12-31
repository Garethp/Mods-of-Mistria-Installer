using Garethp.ModsOfMistriaInstallerLib.Seam;
using ModsOfMistriaInstallerLibTests.TestUtils;

namespace ModsOfMistriaInstallerLibTests.Mmapi;

// These tests run the framework's extension lookups and vacancy query against
// the generated registry on the pinned fabricator VM. The registry is rendered
// here, so the GML under test is the text an install writes.
[TestFixture]
public class ExtensionRegistryRuntimeTest
{
    private static string Body(string name) =>
        File.ReadAllText(GmlProbe.Fixture(Path.Combine("ext_runtime", name)));

    private static string Prelude() => File.ReadAllText(GmlProbe.Fixture("gml_prelude.gml"));

    // The registry holds one live registrant and one vacancy on the same point.
    private static string Registry() => ExtensionRegistryRenderer.Render(
        [new ExtensionRegistryEntry("status_effect", "moda_tired", 18)],
        [new ExtensionRegistryEntry("status_effect", "modx_gone", 17)]);

    [Test]
    public void ShouldAnswerFromTheRegistryOnEitherSideOfItsFile()
    {
        // A mod's file can run ahead of the framework's files and the generated
        // registry file, or after them. The three lookups and the vacancy query
        // give the same answers on both sides.
        var result = GmlProbe.RunAroundFramework(
            [Body("ahead_lookups.gml")],
            [Prelude(), Registry(), Body("after_registry.gml")]);

        GmlProbe.AssertAllPass(result, "the registry on either side of its file");
    }

    [Test]
    public void ShouldAnswerAsAnEmptyRegistryWithNoRegistryFile()
    {
        // The registry file is written only when a registration or a vacancy
        // exists. The lookups and the vacancy query are the framework's, so
        // they are safe to call without it and answer as an empty registry.
        var result = GmlProbe.RunAroundFramework([], [Prelude(), Body("no_registry.gml")]);

        GmlProbe.AssertAllPass(result, "the lookups with no registry file");
    }
}
