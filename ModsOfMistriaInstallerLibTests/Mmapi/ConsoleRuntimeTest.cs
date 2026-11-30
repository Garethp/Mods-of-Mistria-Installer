using ModsOfMistriaInstallerLibTests.TestUtils;

namespace ModsOfMistriaInstallerLibTests.Mmapi;

// mmapi's bridge into the game's debug console, tested by running it. The
// console itself is engine GML (Debug/Bugger.gml), so a stand-in with the same
// builder surface and parsing rules goes ahead of the prelude, and every body
// drives the bridge through that stand-in's execute_command, the way a typed
// line reaches the real one.
//
// This suite is the floor and not the authority. The real console's parser and
// menu run only in the game, where the bridge leans on two facts this suite
// cannot show, the per-instance rebuild and the text-input release.
[TestFixture]
public class ConsoleRuntimeTest
{
    private static void AssertBodyPasses(string name)
    {
        var result = GmlProbe.RunWithFramework(
        [
            GmlProbe.Fixture(Path.Combine("console_runtime", "_bugger.gml")),
            GmlProbe.Fixture("gml_prelude.gml"),
            GmlProbe.Fixture(Path.Combine("console_runtime", name)),
        ]);

        GmlProbe.AssertAllPass(result, name);
    }

    [Test]
    public void ShouldBridgeOncePerConsoleInstance()
    {
        // A disabled agent or mode off leaves the console alone. Mode auto
        // installs the mmapi tree once per instance, releases text input once
        // per instance, and bridges a rebuilt console again.
        AssertBodyPasses("console_bridge.gml");
    }

    [Test]
    public void ShouldDriveTheAgentFromTheConsole()
    {
        // These mmapi subcommands reach the agent through the console's
        // parser. They are pause, step, resume, status, hooks, errors, mods,
        // log, emit, and agent. The bar's and the window's own suites drive
        // the other two, bar and window. The literal parser is public, and
        // reads a number, a Boolean, null, text, and an @path. A line longer
        // than the console's width is wrapped, one the game echoes included.
        AssertBodyPasses("console_commands.gml");
    }

    [Test]
    public void ShouldInstallModRegisteredCommands()
    {
        // One descriptor feeds the console and the agent's function catalog, a dotted name
        // becomes a mod head with subcommands, arguments coerce by type, late
        // and repeated registrations behave, the game's own commands are never
        // replaced, and a rebuilt console carries every mod command again. A
        // value on a console line is encoded only as far as the line shows.
        AssertBodyPasses("console_register.gml");
    }

    [Test]
    public void ShouldHostTheConsoleWithoutTheLaunchFlag()
    {
        // With the console key set to host and the launch flag off, the bridge
        // builds the game's console from the first world frame, ticks it,
        // leaves the save's menu counter untouched, builds again after the game
        // rebuilt its UI, bridges the game's own console when the flag is on,
        // and turns host mode off for the session when a build throws. A
        // console that is built is ticked in a scene with no player and with
        // the agent off, and an update that throws is not raised.
        AssertBodyPasses("console_host.gml");
    }
}
