using ModsOfMistriaInstallerLibTests.TestUtils;

namespace ModsOfMistriaInstallerLibTests.Mmapi;

// mmapi's debug agent, tested by running its helpers on the pinned VM.
//
// This suite is the floor and not the authority. The agent's two files and the
// engine's pause flag are stand-ins here, and only the game has the real ones.
[TestFixture]
public class DebugAgentRuntimeTest
{
    private static void AssertBodyPasses(string name)
    {
        var result = GmlProbe.RunWithFramework(
        [
            GmlProbe.Fixture("gml_prelude.gml"),
            GmlProbe.Fixture(Path.Combine("debug_runtime", name)),
        ]);

        GmlProbe.AssertAllPass(result, name);
    }

    [Test]
    public void ShouldPreviewValuesWithinABudget()
    {
        // The bounded encoder agrees with the full one within the budget, cuts
        // at the budget with a marker beyond it, and caps depth the same way.
        // A display shows the encoder's own words without their quotes.
        AssertBodyPasses("json_preview.gml");
    }

    [Test]
    public void ShouldQuoteAVeryLongTextInTimeThatGrowsWithItsLength()
    {
        // The engine walks to a character from the start of its text, so a
        // quote that reads a long text one character at a time takes time that
        // grows with the square of the text's length. The quote searches a
        // long text instead. The body quotes a text of over two million
        // characters twice. That takes about a second when the time grows
        // with the length and minutes when it grows with the square, and the
        // bound sits far from both.
        var watch = System.Diagnostics.Stopwatch.StartNew();
        AssertBodyPasses("quote_cost.gml");
        watch.Stop();

        Assert.That(watch.Elapsed, Is.LessThan(TimeSpan.FromSeconds(30)));
    }

    [Test]
    public void ShouldWriteACallMadeByHandToTheLogFileAtOnce()
    {
        // The stand-in filesystem goes first, ahead of the prelude, so the
        // flush has a file surface to write to and the body can read it back.
        var result = GmlProbe.RunWithFramework(
        [
            GmlProbe.Fixture(Path.Combine("modsave_runtime", "_files.gml")),
            GmlProbe.Fixture("gml_prelude.gml"),
            GmlProbe.Fixture(Path.Combine("debug_runtime", "call_log.gml")),
        ]);

        GmlProbe.AssertAllPass(result, "call_log.gml");
    }

    [Test]
    public void ShouldLogABreakOncePerPause()
    {
        // A level breakpoint fires on every frame its condition holds. It is
        // logged when it pauses the agent and when its condition comes to hold
        // during a pause, and never once per frame while the agent sits at it.
        // The console stand-in goes first, since it supplies the split the
        // path resolver needs and the pinned VM lacks.
        var result = GmlProbe.RunWithFramework(
        [
            GmlProbe.Fixture(Path.Combine("console_runtime", "_bugger.gml")),
            GmlProbe.Fixture("gml_prelude.gml"),
            GmlProbe.Fixture(Path.Combine("debug_runtime", "break_log.gml")),
        ]);

        GmlProbe.AssertAllPass(result, "break_log.gml");
    }

    [Test]
    public void ShouldCallAMethodByPathWithItsStructAsSelf()
    {
        // A method the agent reaches by path runs with the struct in the path
        // as its self, as a call written in game code gives it. A static and a
        // plain function held in a field carry no struct of their own, a
        // function bound to another struct is bound over, and a command that
        // carries bind false runs the function as it is. The console stand-in
        // goes first, since it supplies the split the path resolver needs and
        // the pinned VM lacks.
        var result = GmlProbe.RunWithFramework(
        [
            GmlProbe.Fixture(Path.Combine("console_runtime", "_bugger.gml")),
            GmlProbe.Fixture("gml_prelude.gml"),
            GmlProbe.Fixture(Path.Combine("debug_runtime", "path_call.gml")),
        ]);

        GmlProbe.AssertAllPass(result, "path_call.gml");
    }

    [Test]
    public void ShouldWriteTheSnapshotWhenItChanged()
    {
        // The function catalog reads the same until a function is registered,
        // and carries the functions of a mod that excluded itself. Asked for
        // changes only, the snapshot is written when something besides the
        // frame counter moved, and a cadence or forced write always goes out.
        // A watch whose encoding reaches the limit is written as a word in its
        // place, and so are a call's arguments, its result, and the value a
        // breakpoint caught. The filesystem stand-in holds the file, and the
        // console's supplies the pause flag the snapshot reads.
        var result = GmlProbe.RunWithFramework(
        [
            GmlProbe.Fixture(Path.Combine("modsave_runtime", "_files.gml")),
            GmlProbe.Fixture(Path.Combine("console_runtime", "_bugger.gml")),
            GmlProbe.Fixture("gml_prelude.gml"),
            GmlProbe.Fixture(Path.Combine("debug_runtime", "snapshot.gml")),
        ]);

        GmlProbe.AssertAllPass(result, "snapshot.gml");
    }

    [Test]
    public void ShouldPublishTheHookStatisticsWhenTheyChanged()
    {
        // The published statistics are built again after a registration that
        // lands and after a handler failure, and at no other time. A duplicate
        // registration and a dispatch that succeeds leave the published copy
        // alone, and the public function returns a new struct on every call.
        AssertBodyPasses("stats_cache.gml");
    }

    [Test]
    public void ShouldKeepACallStackAsRowsOnTheBreakItBelongsTo()
    {
        // The engine gives a call stack as texts. The agent keeps one as rows
        // of a path, a line, and whose code it is, with the framework's own
        // frames at the top and the native callbacks left out, a try as one
        // row, no row for the function a traced call goes through, and an
        // excluded mod's frames blanked. A break made from mod code carries
        // its stack, and none is captured in a session where an excluded
        // mod's folder could not be read.
        AssertBodyPasses("stack_rows.gml");
    }

    [Test]
    public void ShouldBreakOnAHookAndKeepTheStackOfItsDispatch()
    {
        // A dispatch of a hook on the agent's list pauses the game and keeps
        // the call stack. A hit changes nothing while the agent sits at a
        // break, an entry can be off or fire once, every kind of dispatch is
        // covered, and the list travels in the control file and the snapshot.
        // The stand-in filesystem holds the two files, and the console's
        // supplies the pause flag the snapshot reads.
        var result = GmlProbe.RunWithFramework(
        [
            GmlProbe.Fixture(Path.Combine("modsave_runtime", "_files.gml")),
            GmlProbe.Fixture(Path.Combine("console_runtime", "_bugger.gml")),
            GmlProbe.Fixture("gml_prelude.gml"),
            GmlProbe.Fixture(Path.Combine("debug_runtime", "hook_breaks.gml")),
        ]);

        GmlProbe.AssertAllPass(result, "hook_breaks.gml");
    }

    [Test]
    public void ShouldRunWholeFramesAndCountEachOnce()
    {
        // The agent's pass, run whole. It holds a paused frame, lets one
        // through for a step, and counts the frames whose logic ran. A resume
        // asked for from inside the game, by the pause key, the debug window,
        // or the console, is made by the pass that follows, so each resume at
        // a level breakpoint or at a hook that is dispatched on every frame
        // moves the game one frame, and a break waits while a resume is asked
        // for in a held frame. A label that is reached on every paused frame fires once
        // for the pause and leaves a step to take its frame. Switched off,
        // the agent lets go of the game. The stand-in filesystem holds the
        // control file, and the console's supplies the pause flag.
        var result = GmlProbe.RunWithFramework(
        [
            GmlProbe.Fixture(Path.Combine("modsave_runtime", "_files.gml")),
            GmlProbe.Fixture(Path.Combine("console_runtime", "_bugger.gml")),
            GmlProbe.Fixture("gml_prelude.gml"),
            GmlProbe.Fixture(Path.Combine("debug_runtime", "pause_drive.gml")),
        ]);

        GmlProbe.AssertAllPass(result, "pause_drive.gml");
    }

    [Test]
    public void ShouldBreakOnAModsErrorAndKeepTheStackOfTheThrow()
    {
        // With the switch on, a mod's code that throws inside a call the
        // framework made pauses the game. The handler is called through the
        // native, so the error's text carries the engine's backtrace, and the
        // rows read from it start at the line that threw. Every kind of
        // dispatch behaves the same with the switch on, a second error at a
        // break changes nothing, and the switch travels in the control file
        // and the snapshot. The stand-in filesystem holds the two files and
        // lets the install drain run, and the console's supplies the pause
        // flag.
        var result = GmlProbe.RunWithFramework(
        [
            GmlProbe.Fixture(Path.Combine("modsave_runtime", "_files.gml")),
            GmlProbe.Fixture(Path.Combine("console_runtime", "_bugger.gml")),
            GmlProbe.Fixture("gml_prelude.gml"),
            GmlProbe.Fixture(Path.Combine("debug_runtime", "error_break.gml")),
        ]);

        GmlProbe.AssertAllPass(result, "error_break.gml");
    }

    [Test]
    public void ShouldReadPathsThroughLiveInstances()
    {
        // A path may start at a live instance of a game object. An object is
        // found by its name and read through its instance, a number picks one
        // by position, a parent reads the instances of the objects under it,
        // and a pinned path names one instance by its id until it is gone. A
        // parent is listed when the list the installer left names it. An
        // instance's variables are found by trying the names the installer
        // left, the variables before the methods. The console's stand-in
        // supplies the path splitter, and the instances' own supplies the
        // engine's object and instance calls.
        var result = GmlProbe.RunWithFramework(
        [
            GmlProbe.Fixture(Path.Combine("console_runtime", "_bugger.gml")),
            GmlProbe.Fixture(Path.Combine("debug_runtime", "_instances.gml")),
            GmlProbe.Fixture("gml_prelude.gml"),
            GmlProbe.Fixture(Path.Combine("debug_runtime", "instances.gml")),
        ]);

        GmlProbe.AssertAllPass(result, "instances.gml");
    }

    [Test]
    public void ShouldKeepAnExcludedModOutOfTheListings()
    {
        // An excluded mod's functions leave the registry the in-game listings
        // read, stay callable by name, and stay in the published catalog. Its
        // globals are kept out of a listing by name, and a second mod with a
        // longer name does not bring one back. The call is accepted during
        // top-level boot alone and refused once the first drain has run. The
        // stand-in filesystem lets that drain run.
        var result = GmlProbe.RunWithFramework(
        [
            GmlProbe.Fixture(Path.Combine("modsave_runtime", "_files.gml")),
            GmlProbe.Fixture("gml_prelude.gml"),
            GmlProbe.Fixture(Path.Combine("debug_runtime", "exclude.gml")),
        ]);

        GmlProbe.AssertAllPass(result, "exclude.gml");
    }
}
