using ModsOfMistriaInstallerLibTests.TestUtils;

namespace ModsOfMistriaInstallerLibTests.Mmapi;

// The engine behaviors the mmapi framework is built on, each run as a probe on
// the VM at the rev the checker pins. They are the floor and not the authority,
// since the shipped game runs its own engine build.
//
// A failure here is a finding about the pinned VM, not a broken test. Each test
// says what the framework would lose.
[TestFixture]
public class EngineClaimsTest
{
    // The probes run bare, with no framework: they test the VM, not mmapi.
    private static void AssertProbePasses(string name)
    {
        var probe = GmlProbe.Fixture(Path.Combine("engine_claims", name));

        GmlProbe.AssertAllPass(GmlProbe.RunGml(probe), name);
    }

    [Test]
    public void ShouldCatchInAFunctionCalledWithArguments()
    {
        // A try/catch inside a function that was called with arguments catches
        // what its callees throw, in all 10 shapes, the dispatcher's own
        // structure among them. If this fails, a throwing handler escapes the
        // dispatcher that called it.
        AssertProbePasses("try_catch_in_called_function.gml");
    }

    [Test]
    public void ShouldNotCompareUndefinedEqualToFalse()
    {
        // An undefined returned through a call frame compares equal to
        // undefined and not to false. If this fails, an absent option reads
        // as one that was set to false.
        AssertProbePasses("undefined_is_not_false.gml");
    }

    [Test]
    public void ShouldDecideUndefinedIdenticallyByLooseAndTypeofTests()
    {
        // `v != undefined` and `typeof(v) != "undefined"` decide identically
        // for every value shape on every data path a dispatch result travels,
        // so a seam can use either form. If this fails, the two forms diverge
        // on the pinned VM, and each seam's choice of form matters.
        AssertProbePasses("undefined_typeof_equivalence.gml");
    }

    [Test]
    public void ShouldKeepABooleanABooleanInALocal()
    {
        // A boolean bound to a local keeps the type bool, whether it came from
        // a literal, a call, a struct field, an argument, or parsed JSON. If
        // this fails, no guard vetoes and every boolean setting reads as its
        // default.
        AssertProbePasses("boolean_in_a_local.gml");
    }

    [Test]
    public void ShouldReadAConditionOfAnyTypeByOneRule()
    {
        // A condition that is not a boolean is read by its type. undefined is
        // false, an int64 is true above 0, a number is true above 0.5, and a
        // value of any other type is true, in an `if`, a `!`, and an `&&` or
        // `||` chain alike. If this fails, a bare `if` on a filtered boolean
        // decides differently for a handler that answered with another type.
        AssertProbePasses("non_boolean_condition.gml");
    }

    [Test]
    public void ShouldGiveAnUnboundFunctionItsCallersSelfThroughMethodCall()
    {
        // A function bound to no struct runs with its caller's self and other
        // through method_call, as it does when called by its bare name, and
        // with the struct it is called on when called as a field. If this
        // fails, an engine function the framework calls through method_call
        // runs with another self than the engine's own call gives it, and a
        // handler's self changes with the debug agent's break on an error.
        AssertProbePasses("self_through_method_call.gml");
    }
}
