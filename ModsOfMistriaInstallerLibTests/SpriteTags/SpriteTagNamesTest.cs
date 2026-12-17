using Garethp.ModsOfMistriaInstallerLib.SpriteTags;

namespace ModsOfMistriaInstallerLibTests.SpriteTags;

[TestFixture]
public class SpriteTagNamesTest
{
    [Test]
    public void ShouldListTwentySevenSlots()
    {
        Assert.That(SpriteTagNames.Slots, Has.Count.EqualTo(27));
        Assert.That(SpriteTagNames.Slots, Is.Unique);
    }

    [Test]
    public void ShouldListNineAttachments()
    {
        Assert.That(SpriteTagNames.Attachments, Has.Count.EqualTo(9));
        Assert.That(SpriteTagNames.Attachments, Is.Unique);
    }

    [Test]
    public void ShouldListFiftyTwoAnimations()
    {
        Assert.That(SpriteTagNames.Animations, Has.Count.EqualTo(52));
        Assert.That(SpriteTagNames.Animations, Is.Unique);
    }

    [Test]
    public void ShouldListEastNorthAndSouthAsTheDirections()
    {
        Assert.That(SpriteTagNames.Directions, Is.EquivalentTo(new[] { "east", "north", "south" }));
    }

    [Test]
    public void ShouldAcceptOutlineAndShadowLinks()
    {
        Assert.Multiple(() =>
        {
            Assert.That(SpriteTagNames.Problem(SpriteLink.Outline("spr_test_icon", "spr_test_icon_outline")), Is.Null);
            Assert.That(SpriteTagNames.Problem(SpriteLink.Shadow("spr_test_body", "spr_test_shadow")), Is.Null);
        });
    }

    [Test]
    public void ShouldAcceptAnOutfitLinkForEverySlot()
    {
        Assert.Multiple(() =>
        {
            foreach (var slot in SpriteTagNames.Slots)
                Assert.That(SpriteTagNames.Problem(SpriteLink.Outfit("spr_test_body", "test_outfit", slot)), Is.Null,
                    slot);
        });
    }

    [Test]
    public void ShouldAcceptAToolLinkForEveryAttachmentAnimationAndDirection()
    {
        Assert.Multiple(() =>
        {
            foreach (var attachment in SpriteTagNames.Attachments)
                Assert.That(ToolProblem(attachment, "combo1", "east"), Is.Null, attachment);
            foreach (var animation in SpriteTagNames.Animations)
                Assert.That(ToolProblem("tool", animation, "east"), Is.Null, animation);
            foreach (var direction in SpriteTagNames.Directions)
                Assert.That(ToolProblem("tool", "combo1", direction), Is.Null, direction);
        });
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
    [TestCase("keep_texture_cpu")]
    [TestCase("outline=917b4a664db61")]
    [TestCase("shadow=1946f34627358b83")]
    [TestCase("outfit=baby_back_astrid_darker,baby_back")]
    [TestCase("tool=sword_copper,tool_effect_fire,combo1,east")]
    public void ShouldAcceptATagTheGameReads(string tag)
    {
        Assert.That(SpriteTagNames.TagProblem(tag), Is.Null);
    }

    [TestCase("bogus=1")]
    [TestCase("outline=")]
    [TestCase("shadow=")]
    [TestCase("outfit=test_outfit")]
    [TestCase("outfit=test_outfit,hat")]
    [TestCase("outfit=test_outfit,torso,legs")]
    [TestCase("outfit=,torso")]
    [TestCase("tool=sword_copper,tool,combo1")]
    [TestCase("tool=sword_copper,tool,combo1,east,extra")]
    [TestCase("tool=sword_copper,blade,combo1,east")]
    [TestCase("tool=sword_copper,tool,dance,east")]
    [TestCase("tool=sword_copper,tool,combo1,up")]
    [TestCase("tool=sword_copper,tool,combo1,west")]
    public void ShouldRefuseATagTheGameWouldNotRead(string tag)
    {
        Assert.That(SpriteTagNames.TagProblem(tag), Is.Not.Null);
    }

    private static TestCaseData Case(string what, SpriteLink link) =>
        new TestCaseData(link).SetArgDisplayNames(what);

    private static string? ToolProblem(string attachment, string animation, string direction) =>
        SpriteTagNames.Problem(SpriteLink.Tool("spr_test_tool", "sword_copper", attachment, animation, direction));
}
