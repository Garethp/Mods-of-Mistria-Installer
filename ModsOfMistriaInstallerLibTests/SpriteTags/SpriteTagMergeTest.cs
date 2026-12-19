using Garethp.ModsOfMistriaInstallerLib.SpriteTags;

namespace ModsOfMistriaInstallerLibTests.SpriteTags;

[TestFixture]
public class SpriteTagMergeTest
{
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
    public void ShouldLeaveOneOutlineWhenTheListHoldsSeveral()
    {
        var tags = new List<string> { "outline=1000000000000001", "outline=1000000000000003" };

        SpriteTagMerge.Add(tags, "outline=1000000000000002");

        Assert.That(tags, Is.EqualTo(new[] { "outline=1000000000000002" }));
    }

    [TestCase("outfit=test_outfit,torso")]
    [TestCase("manual-load")]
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

    [Test]
    public void ShouldAddAnyOtherTagBesideTheTagsOfItsKind()
    {
        const string tag = "outfit=second_outfit,legs";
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
    public void ShouldLetTheLastIncomingOutlineWin()
    {
        var merged = SpriteTagMerge.Merge(
            ["outline=1000000000000001"],
            ["outline=1000000000000002", "outline=1000000000000003"]);

        Assert.That(merged, Is.EqualTo(new[] { "outline=1000000000000003" }));
    }
}
