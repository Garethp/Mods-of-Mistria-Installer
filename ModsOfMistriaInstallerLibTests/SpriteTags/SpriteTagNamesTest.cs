using Garethp.ModsOfMistriaInstallerLib.SpriteTags;

namespace ModsOfMistriaInstallerLibTests.SpriteTags;

[TestFixture]
public class SpriteTagNamesTest
{
    [Test]
    public void ShouldListEastNorthAndSouthAsTheDirections()
    {
        Assert.That(SpriteTagNames.Directions, Is.EquivalentTo(new[] { "east", "north", "south" }));
    }

    private static IEnumerable<TestCaseData> RefusedLinks()
    {
        yield return Case("no source", SpriteLink.Outline("", "spr_test_icon_outline"));
        yield return Case("no outline target", SpriteLink.Outline("spr_test_icon", ""));
        yield return Case("no shadow target", SpriteLink.Shadow("spr_test_body", " "));
        yield return Case("an unknown slot", SpriteLink.Outfit("spr_test_body", "test_outfit", "hat"));
        yield return Case("no outfit name", SpriteLink.Outfit("spr_test_body", "", "torso"));
        yield return Case("a comma in an outfit name", SpriteLink.Outfit("spr_test_body", "test,outfit", "torso"));
        yield return Case("an equals sign in an outfit name",
            SpriteLink.Outfit("spr_test_body", "test=outfit", "torso"));
        yield return Case("no tool name", SpriteLink.Tool("spr_test_tool", "", "tool", "combo1", "east"));
        yield return Case("a comma in a tool name",
            SpriteLink.Tool("spr_test_tool", "sword,copper", "tool", "combo1", "east"));
        yield return Case("an equals sign in a tool name",
            SpriteLink.Tool("spr_test_tool", "sword=copper", "tool", "combo1", "east"));
        yield return Case("an unknown attachment",
            SpriteLink.Tool("spr_test_tool", "sword_copper", "blade", "combo1", "east"));
        yield return Case("an unknown animation",
            SpriteLink.Tool("spr_test_tool", "sword_copper", "tool", "dance", "east"));
        yield return Case("an unknown direction",
            SpriteLink.Tool("spr_test_tool", "sword_copper", "tool", "combo1", "up"));
        yield return Case("the direction west",
            SpriteLink.Tool("spr_test_tool", "sword_copper", "tool", "combo1", "west"));
    }

    [TestCaseSource(nameof(RefusedLinks))]
    public void ShouldRefuseALinkTheGameWouldNotRead(SpriteLink link)
    {
        Assert.That(SpriteTagNames.Problem(link), Is.Not.Null);
    }

    [TestCase("manual-load")]
    [TestCase("tool=sword_copper,tool_effect_fire,combo1,east")]
    public void ShouldAcceptATagTheGameReads(string tag)
    {
        Assert.That(SpriteTagNames.TagProblem(tag), Is.Null);
    }

    [TestCase("bogus=1")]
    [TestCase("outfit=test_outfit,hat")]
    [TestCase("outfit=test_outfit,torso,legs")]
    [TestCase("tool=sword_copper,blade,combo1,east")]
    [TestCase("tool=sword_copper,tool,dance,east")]
    [TestCase("tool=sword_copper,tool,combo1,west")]
    public void ShouldRefuseATagTheGameWouldNotRead(string tag)
    {
        Assert.That(SpriteTagNames.TagProblem(tag), Is.Not.Null);
    }

    private static TestCaseData Case(string what, SpriteLink link) =>
        new TestCaseData(link).SetArgDisplayNames(what);
}
