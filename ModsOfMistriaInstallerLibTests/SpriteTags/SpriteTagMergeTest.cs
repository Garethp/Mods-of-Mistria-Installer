using Garethp.ModsOfMistriaInstallerLib.SpriteTags;

namespace ModsOfMistriaInstallerLibTests.SpriteTags;

[TestFixture]
public class SpriteTagMergeTest
{
    [TestCase("outline=917b4a664db61", "outline")]
    [TestCase("tool=sword_copper,tool,combo1,east", "tool")]
    [TestCase("manual-load", null)]
    public void ShouldReadTheKindBeforeTheEqualsSign(string tag, string? kind)
    {
        Assert.That(SpriteTagMerge.KindOf(tag), Is.EqualTo(kind));
    }

    [TestCase("outline")]
    [TestCase("shadow")]
    public void ShouldReplaceATagOfTheSameOutlineOrShadowKind(string kind)
    {
        var tags = new List<string> { $"{kind}=1000000000000001", "manual-load" };

        var changed = SpriteTagMerge.Add(tags, $"{kind}=1000000000000002");

        Assert.Multiple(() =>
        {
            Assert.That(changed, Is.True);
            Assert.That(tags, Is.EquivalentTo(new[] { "manual-load", $"{kind}=1000000000000002" }));
        });
    }

    [Test]
    public void ShouldKeepAnOutlineAndAShadowSideBySide()
    {
        var tags = new List<string> { "shadow=1000000000000001" };

        var changed = SpriteTagMerge.Add(tags, "outline=1000000000000002");

        Assert.Multiple(() =>
        {
            Assert.That(changed, Is.True);
            Assert.That(tags, Is.EquivalentTo(new[] { "shadow=1000000000000001", "outline=1000000000000002" }));
        });
    }

    [Test]
    public void ShouldLeaveOneOutlineWhenTheListHoldsSeveral()
    {
        var tags = new List<string> { "outline=1000000000000001", "outline=1000000000000003" };

        SpriteTagMerge.Add(tags, "outline=1000000000000002");

        Assert.That(tags, Is.EqualTo(new[] { "outline=1000000000000002" }));
    }

    [TestCase("outline=1000000000000001")]
    [TestCase("outfit=test_outfit,torso")]
    [TestCase("tool=sword_copper,tool,combo1,east")]
    [TestCase("manual-load")]
    [TestCase("bogus=1")]
    public void ShouldNotAddATagTheListHolds(string tag)
    {
        var tags = new List<string> { "shadow=1000000000000009", tag };

        var changed = SpriteTagMerge.Add(tags, tag);

        Assert.Multiple(() =>
        {
            Assert.That(changed, Is.False);
            Assert.That(tags, Is.EqualTo(new[] { "shadow=1000000000000009", tag }));
        });
    }

    [TestCase("outfit=second_outfit,legs")]
    [TestCase("tool=hoe_copper,tool,till,south")]
    [TestCase("keep_texture_cpu")]
    [TestCase("bogus=1")]
    public void ShouldAddAnyOtherTagBesideTheTagsOfItsKind(string tag)
    {
        var existing = new[] { "outfit=first_outfit,torso", "tool=hoe_copper,tool,till,north", "manual-load", "bogus=2" };
        var tags = new List<string>(existing);

        var changed = SpriteTagMerge.Add(tags, tag);

        Assert.Multiple(() =>
        {
            Assert.That(changed, Is.True);
            Assert.That(tags, Is.EqualTo(existing.Append(tag)));
        });
    }

    [Test]
    public void ShouldReturnTheExistingTagsForANullIncomingList()
    {
        var existing = new List<string> { "outline=1000000000000001", "manual-load" };

        Assert.Multiple(() =>
        {
            Assert.That(SpriteTagMerge.Merge(existing, null),
                Is.EqualTo(new[] { "outline=1000000000000001", "manual-load" }));
            Assert.That(SpriteTagMerge.Merge(null, null), Is.Null);
        });
    }

    [Test]
    public void ShouldKeepTheExistingTagsForAnEmptyIncomingList()
    {
        var existing = new List<string> { "outline=1000000000000001", "manual-load" };

        Assert.That(SpriteTagMerge.Merge(existing, []),
            Is.EqualTo(new[] { "outline=1000000000000001", "manual-load" }));
    }

    [Test]
    public void ShouldTakeTheIncomingTagsWhenThereAreNoneExisting()
    {
        var merged = SpriteTagMerge.Merge(null, ["outfit=test_outfit,torso", "shadow=1000000000000001"]);

        Assert.That(merged, Is.EqualTo(new[] { "outfit=test_outfit,torso", "shadow=1000000000000001" }));
    }

    [Test]
    public void ShouldMergeTheIncomingTagsByKind()
    {
        var merged = SpriteTagMerge.Merge(
            ["manual-load", "outline=1000000000000001", "outfit=first_outfit,torso"],
            ["outline=1000000000000002", "outfit=second_outfit,legs", "outfit=first_outfit,torso"]);

        Assert.That(merged, Is.EquivalentTo(new[]
        {
            "manual-load",
            "outfit=first_outfit,torso",
            "outline=1000000000000002",
            "outfit=second_outfit,legs",
        }));
    }

    [Test]
    public void ShouldAddTheIncomingTagsInOrder()
    {
        var merged = SpriteTagMerge.Merge(
            ["outfit=first_outfit,torso"],
            ["tool=hoe_copper,tool,till,south", "outfit=second_outfit,legs", "tool=hoe_copper,tool,till,north"]);

        Assert.That(merged, Is.EqualTo(new[]
        {
            "outfit=first_outfit,torso",
            "tool=hoe_copper,tool,till,south",
            "outfit=second_outfit,legs",
            "tool=hoe_copper,tool,till,north",
        }));
    }

    [Test]
    public void ShouldLetTheLastIncomingOutlineWin()
    {
        var merged = SpriteTagMerge.Merge(
            ["outline=1000000000000001"],
            ["outline=1000000000000002", "outline=1000000000000003"]);

        Assert.That(merged, Is.EqualTo(new[] { "outline=1000000000000003" }));
    }
}
