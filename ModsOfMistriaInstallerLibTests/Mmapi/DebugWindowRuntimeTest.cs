using ModsOfMistriaInstallerLibTests.TestUtils;

namespace ModsOfMistriaInstallerLibTests.Mmapi;

// mmapi's debug window, tested by running the parts that need no engine node.
// The window itself is one of the game's popups, built from the anchor's nodes,
// so its build throws here and the bodies cover what stands apart from it,
// which is the install and its gates, the console subcommand, the logic
// behind the tabs, and the fields' hold on the engine's text slot.
//
// This suite is the floor and not the authority. The popup, its nodes, the
// text input, and the scrollers run only in the game, where the live pass
// proves the window works.
[TestFixture]
public class DebugWindowRuntimeTest
{
    private static void AssertBodyPasses(string name)
    {
        // The console stand-in supplies the world room and the console's
        // parser, the instances' supplies the engine's instance calls, the
        // bar's supplies the key codes and the binding count, and the
        // window's own adds the one key code neither has.
        var result = GmlProbe.RunWithFramework(
        [
            GmlProbe.Fixture(Path.Combine("console_runtime", "_bugger.gml")),
            GmlProbe.Fixture(Path.Combine("debug_runtime", "_instances.gml")),
            GmlProbe.Fixture(Path.Combine("bar_runtime", "_draw.gml")),
            GmlProbe.Fixture(Path.Combine("window_runtime", "_keys.gml")),
            GmlProbe.Fixture("gml_prelude.gml"),
            GmlProbe.Fixture(Path.Combine("window_runtime", name)),
        ]);

        GmlProbe.AssertAllPass(result, name);
    }

    [Test]
    public void ShouldInstallOncePerSessionAndGateTheOpen()
    {
        // A disabled agent installs nothing. An enabled one registers the
        // toggle once, the configured key resolves with a fallback, the open is
        // refused without the agent or a world room, a refused build leaves no
        // window, a rebuilt anchor forgets the window, and the console's
        // `mmapi window` subcommand reports and drives it.
        AssertBodyPasses("window_install.gml");
    }

    [Test]
    public void ShouldRunTheLogicBehindTheTabs()
    {
        // The argument line splits and reads its values, declared arguments
        // pick the form, text is cut and wrapped by measure, Browse finds its
        // parent path, rows in view, starting list, and the keys its filter
        // keeps, the Watches and Breaks actions edit the agent's lists, and
        // the Stack tab reads a break's stack and starts a run to a hook. The
        // Breaks tab's third kind turns the break on an error on and off. The
        // Breaks list is built again when its rows would show something else,
        // and a loaded entry is found again by itself when the lists change
        // under the window. A list built while its tab is hidden has its
        // scroll bar taken out of the drawing.
        AssertBodyPasses("window_helpers.gml");
    }

    [Test]
    public void ShouldListLiveInstancesInBrowse()
    {
        // The globals list is led by a row for the live instances, which
        // opens the objects that have one, and an object opens its instances
        // by position. An instance is selected by its pinned path and opens
        // the list of its variables. Watch and Set are refused for an object,
        // an instance, and a variable that holds an instance.
        AssertBodyPasses("window_instances.gml");
    }

    [Test]
    public void ShouldHoldTheTextSlotForOneNodeAtATime()
    {
        // The engine has one text slot and tells no node that another took
        // it. A field is focused only while the slot is its own, the window
        // drops a field whose slot the console took and leaves the slot with
        // the console, and a tap on a field tells the console to let go. So
        // an Enter typed into one never runs the other's action. The nodes
        // here are stand-ins that take the slot the way the engine's do.
        AssertBodyPasses("window_focus.gml");
    }
}
