using ModsOfMistriaInstallerLibTests.TestUtils;

namespace ModsOfMistriaInstallerLibTests.Mmapi;

// mmapi's on-screen debug bar, tested by running it. The draw surface is
// engine-only, so a stand-in records every draw call, and the bodies read the
// boxes and the text back from that record. The console stand-in goes first
// because the bar borrows its anchor and the console's `mmapi bar` subcommand
// is exercised through the console's parser.
//
// This suite is the floor and not the authority. The real camera override,
// font, and draw calls run only in the game, where a live look proves the bar
// renders.
[TestFixture]
public class DebugBarRuntimeTest
{
    private static void AssertBodyPasses(string name)
    {
        var result = GmlProbe.RunWithFramework(
        [
            GmlProbe.Fixture(Path.Combine("console_runtime", "_bugger.gml")),
            GmlProbe.Fixture(Path.Combine("bar_runtime", "_draw.gml")),
            GmlProbe.Fixture("gml_prelude.gml"),
            GmlProbe.Fixture(Path.Combine("bar_runtime", name)),
        ]);

        GmlProbe.AssertAllPass(result, name);
    }

    [Test]
    public void ShouldInstallOncePerSessionWhenTheAgentIsEnabled()
    {
        // A disabled agent installs nothing. An enabled one registers the
        // toggle and the draw handler once and starts shown. The configured
        // key resolves with a fallback, and the hotkey and the console's
        // `mmapi bar` subcommand show and hide the bar.
        AssertBodyPasses("bar_install.gml");
    }

    [Test]
    public void ShouldDrawOneLineOfTheAgentState()
    {
        // Nothing while hidden. When shown, one backing across the top and one
        // line of text in the anchor's space. Emit, the state, the frame, and
        // the failure count follow the agent, and a value with a meaning sits
        // on a colored box. A long break condition is cut to the room left,
        // and the kinds of failure take a shorter form when the full one has
        // no room. The bar steps aside for the debug window, for the hide-UI
        // toggle under the launch flag, for a disabled agent, and for an agent
        // that is not ticking, and a draw that throws hands the palette and
        // the camera back.
        AssertBodyPasses("bar_draw.gml");
    }
}
