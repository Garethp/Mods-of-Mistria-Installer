using ModsOfMistriaInstallerLibTests.TestUtils;

namespace ModsOfMistriaInstallerLibTests.Mmapi;

// mmapi's hotkey registry, tested by running its poll. The keyboard is
// engine-only, so a stand-in answers the two reads the poll makes from lists a
// body fills by hotkey name, and records which callback ran.
//
// This suite is the floor and not the authority. The real key codes and the
// engine's own input frame run only in the game.
[TestFixture]
public class HotkeyRuntimeTest
{
    private static void AssertBodyPasses(string name)
    {
        var result = GmlProbe.RunWithFramework(
        [
            GmlProbe.Fixture(Path.Combine("hotkey_runtime", "_keys.gml")),
            GmlProbe.Fixture("gml_prelude.gml"),
            GmlProbe.Fixture(Path.Combine("hotkey_runtime", name)),
        ]);

        GmlProbe.AssertAllPass(result, name);
    }

    [Test]
    public void ShouldLetAChordSilenceTheBareBindingOnItsTrigger()
    {
        // A single-part binding is a bare bind for the precedence rule. It is
        // quiet when a chord on its trigger fires, fires alone otherwise, in
        // either registration order, and is untouched by a chord on another key.
        AssertBodyPasses("chord_precedence.gml");
    }

    [Test]
    public void ShouldHoldAHotkeyOnATypedKeyWhileATextFieldHasTheKeyboard()
    {
        // While a text field has the keyboard, a letter or a digit is text.
        // A hotkey on one stays quiet, alone or as a chord's trigger, and
        // fires again once the field lets go. A key that types nothing, such
        // as a function key, goes on working. The anchor here is a stand-in
        // that holds the one node the engine lets take typed text.
        AssertBodyPasses("typing.gml");
    }

    [Test]
    public void ShouldWarnWhenOneKeyIsRegisteredThroughBothLists()
    {
        // One key or one pad button can be registered by its code, or as a
        // binding of one part, and the two are kept in separate lists. Both
        // fire on the press, so the second registration is warned, in either
        // order. A chord on the key is no conflict.
        AssertBodyPasses("conflicts.gml");
    }

    [Test]
    public void ShouldTurnAwayABindingThatIsNotShapedLikeOne()
    {
        // A binding is a struct whose parts each carry a device and a code,
        // which is what the name resolver makes. The poll reads both of every
        // part on every frame, so a value that lacks either, or a name that
        // was never resolved, is turned away at registration with a warning
        // and is never polled.
        AssertBodyPasses("binding_shape.gml");
    }
}
