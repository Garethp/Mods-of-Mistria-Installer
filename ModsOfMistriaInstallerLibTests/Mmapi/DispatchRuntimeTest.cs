using System.Text;
using Garethp.ModsOfMistriaInstallerLib.Seam;
using ModsOfMistriaInstallerLibTests.TestUtils;

namespace ModsOfMistriaInstallerLibTests.Mmapi;

// mmapi's hook engine, tested by running it. The whole framework (every .gml
// file, one namespace, the way the boot's global-script compile sees them) is
// concatenated with a prelude of assertion helpers and one test body, then
// executed on the pinned fabricator VM.
//
// The floor, not the authority: the shipped game runs its own engine build, so
// these prove the dispatch logic on the pinned VM and no more.
[TestFixture]
public class DispatchRuntimeTest
{
    private static void AssertBodyPasses(string name)
    {
        var result = GmlProbe.RunWithFramework(
        [
            GmlProbe.Fixture("gml_prelude.gml"),
            GmlProbe.Fixture(Path.Combine("dispatch_runtime", name)),
        ]);

        GmlProbe.AssertAllPass(result, name);
    }

    [Test]
    public void ShouldDispatchEventsToEveryHandler()
    {
        // Every event handler runs, in order, once per emit; the return value
        // is discarded; duplicates from one mod do not compound.
        AssertBodyPasses("dispatch_event.gml");
    }

    [Test]
    public void ShouldChainFilterValues()
    {
        // The value chains; undefined declines and keeps the current value;
        // false and 0 are real values that thread through.
        AssertBodyPasses("dispatch_filter.gml");
    }

    [Test]
    public void ShouldVetoOnlyOnFalseGuards()
    {
        // Only false vetoes, and it short-circuits; a guard that says nothing
        // allows. If this fails, mods silently stop players doing things.
        AssertBodyPasses("dispatch_guard.gml");
    }

    [Test]
    public void ShouldStopAtTheFirstOverrideAnswer()
    {
        // The first non-undefined answer wins and stops the chain; false and 0
        // are answers, not passes.
        AssertBodyPasses("dispatch_override.gml");
    }

    [Test]
    public void ShouldIsolateAThrowingHandler()
    {
        // The framework's central promise: a throwing handler is contained per
        // kind, the chain continues, the error is charged to the mod that threw,
        // and an unguarded seam survives it.
        AssertBodyPasses("dispatch_isolation.gml");
    }

    [Test]
    public void ShouldReportHandlerFailuresRateLimited()
    {
        // The other half of isolation: the failure is counted exactly and
        // logged once per 60, so a handler throwing every frame stays visible
        // without drowning the log. Isolation that loses the error is silence.
        AssertBodyPasses("dispatch_error_reporting.gml");
    }

    [Test]
    public void ShouldIsolateModCallsOutsideTheDispatchers()
    {
        // The two places outside the four dispatchers where mmapi calls into
        // mod code: mmapi_run_installs and mmapi_hotkeys_poll. A throwing
        // installer must not stop the mods behind it from ever registering.
        AssertBodyPasses("mod_call_isolation.gml");
    }

    [Test]
    public void ShouldCallAnInstanceHandlerOnceForEachInstance()
    {
        // The instance.created poll calls a handler once for each watched
        // instance, with the instance as the argument and the registration's
        // record as its self. With the debug agent's break on an error on the
        // call goes through the native, and the handler sees the same self and
        // the same argument. A handler that throws is contained.
        AssertBodyPasses("instance_poll.gml");
    }

    [Test]
    public void ShouldWriteTheOpeningLineOnceWithTheRelease()
    {
        // The framework's opening log line names the installer release, which
        // is known only once every file has run, so it is written at the first
        // install drain and never again.
        AssertBodyPasses("boot_banner.gml");
    }

    [Test]
    public void ShouldTellModCodeByItsScriptFolder()
    {
        // Whether a script folder is a mod's goes by the list the installer
        // wrote. The list comes from a file of its own, so a question asked
        // ahead of that file finds no mod's folder, and the list is read once
        // it is there. The mod that called the framework is the one that
        // declared from the caller's folder. The probe VM runs one file with
        // no script folder, so the current mod stands in for it.
        AssertBodyPasses("mod_folders.gml");
    }

    [Test]
    public void ShouldOrderHandlersDeterministically()
    {
        // Priority (lower first), stable by registration at ties, before/after
        // edges on top, and a contradiction falls back rather than hanging.
        AssertBodyPasses("dispatch_ordering.gml");
    }

    [Test]
    public void ShouldTallyDispatchesWhileDebugIsEnabled()
    {
        // The liveness tally. Every dispatcher counts the dispatch site while
        // debug is enabled, zero-handler dispatches included, and the report
        // names the declared hooks that never fired. A session that never
        // enables debug counts nothing and allocates nothing.
        AssertBodyPasses("dispatch_liveness.gml");
    }

    // The two save hooks are the ones the framework registers for itself.
    private const string EitherSideCatalog = """
        version = 2

        [[hook]]
        name = "rc.current_name"
        kind = "event"
        provider = "runtime"
        aliases = ["rc.old_name"]
        doc  = "An event with an old name."

        [[hook]]
        name = "rc.filter"
        kind = "filter"
        provider = "runtime"
        doc  = "A filter."

        [[hook]]
        name = "rc.take"
        kind = "override"
        contention = "claim-scoped"
        provider = "runtime"
        doc  = "A claim-scoped override."

        [[hook]]
        name = "save.game_saving"
        kind = "event"
        provider = "runtime"
        doc  = "A save is being written."

        [[hook]]
        name = "save.game_loaded"
        kind = "event"
        provider = "runtime"
        doc  = "A save was loaded."
        """;

    [Test]
    public void ShouldReadTheCatalogOnEitherSideOfItsFile()
    {
        // The catalog's tables come from the generated file. A mod's file can
        // run ahead of the framework's files and that file, or after them. On
        // both sides a catalog question gets its answer, a registration meets
        // the alias, name and kind checks as it is made, and a second mod's
        // override on a claim-scoped hook draws the claim-scoped line. The
        // generated file is rendered here.
        var generated = HookCatalogRenderer.Render(
            SeamCatalogLoader.Load(Encoding.UTF8.GetBytes(EitherSideCatalog), "seams.toml"));
        string Read(string name) => File.ReadAllText(GmlProbe.Fixture(name));

        var result = GmlProbe.RunAroundFramework(
            [Read(Path.Combine("dispatch_runtime", "ahead_of_catalog.gml"))],
            [
                Read("gml_prelude.gml"),
                generated,
                Read(Path.Combine("dispatch_runtime", "after_catalog.gml")),
            ]);

        GmlProbe.AssertAllPass(result, "the catalog on either side of its file");
    }

    [Test]
    public void ShouldScopeInstanceCreatedRegistrations()
    {
        // The instance poll's registrations carry the watched object and a
        // marker of their own. An unscoped registration is refused, one handler
        // can watch two objects, the same handler on the same object lands
        // once, and other hooks carry no scope.
        AssertBodyPasses("dispatch_instance_scope.gml");
    }
}
