using System.Text;
using Garethp.ModsOfMistriaInstallerLib.Seam;
using ModsOfMistriaInstallerLibTests.TestUtils;

namespace ModsOfMistriaInstallerLibTests.Mmapi;

// The player_tool_attachment seam, tested by running it. The shipped seam is
// staged onto a stand-in for the engine's runtime, which holds the engine's
// own lines of the method the seam anchors into. The staged text then runs on
// the pinned fabricator VM with the whole framework and one test body.
//
// The floor, not the authority. The seam check holds the anchor against the
// real game, and a tool use in the game is what shows the stored name
// reaching the draw. These bodies hold what the seam's own lines decide,
// which is the name a runtime ends up storing and what reaches the log.
[TestFixture]
public class ToolAttachmentRuntimeTest
{
    private static string Fixture(string name) =>
        GmlProbe.Fixture(Path.Combine("tool_attachment_runtime", name));

    // The engine stand-in with the shipped seam applied. ApplySeam fails
    // closed, so an anchor that does not match the stand-in exactly once
    // throws here.
    private static string StagedEngine()
    {
        var (name, bytes) = PayloadResolver.SeamCatalog();
        var seam = SeamCatalogLoader.Load(bytes, name).Entries
            .Single(entry => entry.Id == "player_tool_attachment");
        var pristine = File.ReadAllText(Fixture("_engine.gml")).ReplaceLineEndings("\n");
        return SeamStager.ApplySeam(seam, pristine);
    }

    private static void AssertBodyPasses(string name)
    {
        // The staged engine goes first, ahead of the prelude, because the
        // bodies build their runtimes from it.
        var staged = Path.Combine(Path.GetTempPath(), $"momi_staged_{Guid.NewGuid():N}.gml");
        try
        {
            File.WriteAllText(staged, StagedEngine(), new UTF8Encoding(false));
            var result = GmlProbe.RunWithFramework(
            [
                staged,
                GmlProbe.Fixture("gml_prelude.gml"),
                Fixture(name),
            ]);

            GmlProbe.AssertAllPass(result, name);
        }
        finally
        {
            if (File.Exists(staged)) File.Delete(staged);
        }
    }

    [Test]
    public void ShouldDispatchAheadOfTheEnginesStore()
    {
        // The seam lands inside set_attachment() and leaves the engine's own
        // store line in place below the dispatch, so the name the filter
        // settles on is the one that line stores.
        var staged = StagedEngine();

        var dispatch = staged.IndexOf(
            "mmapi_apply_filters(\"player.tool_attachment\"", StringComparison.Ordinal);
        var store = staged.IndexOf("self.attachment = attachment_name;", StringComparison.Ordinal);
        Assert.That(dispatch, Is.GreaterThan(-1));
        Assert.That(store, Is.GreaterThan(dispatch));
    }

    [Test]
    public void ShouldStoreTheNameAHandlerReturns()
    {
        // A handler's name is the one the runtime stores. The handler is
        // given the caller's name and the runtime as ctx, a call on another
        // runtime dispatches with that runtime, and a later handler receives
        // the earlier handler's name.
        AssertBodyPasses("rewrite.gml");
    }

    [Test]
    public void ShouldStoreTheCallersValueWithNoHandler()
    {
        // With no handler the method stores what the caller passed, a value
        // that is not a string included, and logs nothing.
        AssertBodyPasses("no_handler.gml");
    }

    [Test]
    public void ShouldKeepTheCallersNameWhenAHandlerFails()
    {
        // A handler that throws and a handler that returns a value that is
        // not a string both leave the caller's name in the runtime. The throw
        // is logged against the mod that threw, and the discarded value is
        // logged as a warning.
        AssertBodyPasses("bad_handler.gml");
    }
}
