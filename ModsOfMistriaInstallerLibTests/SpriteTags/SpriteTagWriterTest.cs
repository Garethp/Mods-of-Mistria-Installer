using Garethp.ModsOfMistriaInstallerLib.SpriteTags;
using Garethp.ModsOfMistriaInstallerLib.Utils;
using ModsOfMistriaInstallerLibTests.TestUtils;
using Tomlyn;
using Tomlyn.Model;

namespace ModsOfMistriaInstallerLibTests.SpriteTags;

// The writer turns sprite links into tags on the source sprites' meta files in
// the archive. Each case builds a small archive of meta files and reads the
// tags back from what the writer left there.
[TestFixture]
public class SpriteTagWriterTest
{
    private const string Icon = "spr_ui_item_test_icon";
    private const string IconPath = "animations/Items/spr_ui_item_test_icon.meta.toml";
    private const string IconId = "1000000000000001";

    private const string IconOutline = "spr_ui_item_test_icon_outline";
    private const string IconOutlinePath = "animations/Items/Outlines/spr_ui_item_test_icon_outline.meta.toml";
    private const string IconOutlineId = "1000000000000002";

    private const string AltOutline = "spr_ui_item_test_icon_outline_alt";
    private const string AltOutlinePath = "animations/Items/Outlines/spr_ui_item_test_icon_outline_alt.meta.toml";
    private const string AltOutlineId = "1000000000000003";

    private const string Shadow = "spr_test_shadow";
    private const string ShadowPath = "animations/Shadows/spr_test_shadow.meta.toml";
    private const string ShadowId = "1000000000000004";

    private const string Body = "spr_player_test_torso";
    private const string BodyPath = "animations/Player/Torso/spr_player_test_torso.meta.toml";
    private const string BodyId = "1000000000000005";

    private const string SecondIcon = "spr_ui_item_test_icon_second";
    private const string SecondIconPath = "animations/Items/spr_ui_item_test_icon_second.meta.toml";
    private const string SecondIconId = "1000000000000006";

    // In the move cases the holder carries an outfit or tool key in the archive,
    // and the taker is the sprite a link gives that key to. The holder has the
    // smaller id, so the game would keep the holder if both carried the key.
    private const string Holder = "spr_player_test_holder";
    private const string HolderPath = "animations/Player/Test/spr_player_test_holder.meta.toml";
    private const string HolderId = "1000000000000007";

    private const string Taker = "spr_player_test_taker";
    private const string TakerPath = "animations/Player/Test/spr_player_test_taker.meta.toml";
    private const string TakerId = "1000000000000008";

    private const string BrokenMeta = "[meta_properties\nid = = \"unclosed\n";

    private const string First = "mod.first";
    private const string Second = "mod.second";

    public enum Side
    {
        Source,
        Target,
    }

    public enum Fault
    {
        Missing,
        OtherKind,
        Unparsed,
    }

    [Test]
    public void ShouldWriteTheTargetIdAsAnOutlineTagOnTheSource()
    {
        var files = Archive((IconPath, Meta(IconId)), (IconOutlinePath, Meta(IconOutlineId)));

        var report = Write(files, new SpriteLinkEntry(First, SpriteLink.Outline(Icon, IconOutline)));

        Assert.Multiple(() =>
        {
            Assert.That(TagsOf(files, IconPath), Is.EqualTo(new[] { $"outline={IconOutlineId}" }));
            Assert.That(files.Written, Is.EqualTo(new[] { IconPath }), "only the source meta is rewritten");
            Assert.That(report.Findings, Is.Empty);
        });
    }

    [Test]
    public void ShouldWriteTheTargetIdAsAShadowTagOnTheSource()
    {
        var files = Archive((BodyPath, Meta(BodyId)), (ShadowPath, Meta(ShadowId)));

        var report = Write(files, new SpriteLinkEntry(First, SpriteLink.Shadow(Body, Shadow)));

        Assert.Multiple(() =>
        {
            Assert.That(TagsOf(files, BodyPath), Is.EqualTo(new[] { $"shadow={ShadowId}" }));
            Assert.That(files.Written, Is.EqualTo(new[] { BodyPath }), "only the source meta is rewritten");
            Assert.That(report.Findings, Is.Empty);
        });
    }

    [Test]
    public void ShouldKeepTheTagsTheSourceCarries()
    {
        var files = Archive(
            (IconPath, Meta(IconId, "manual-load", $"shadow={ShadowId}")),
            (IconOutlinePath, Meta(IconOutlineId)));

        Write(files, new SpriteLinkEntry(First, SpriteLink.Outline(Icon, IconOutline)));

        Assert.That(TagsOf(files, IconPath),
            Is.EquivalentTo(new[] { "manual-load", $"shadow={ShadowId}", $"outline={IconOutlineId}" }));
    }

    [Test]
    public void ShouldReplaceAnOutlineTagTheSourceCarries()
    {
        var files = Archive(
            (IconPath, Meta(IconId, "outline=2000000000000009", "manual-load")),
            (IconOutlinePath, Meta(IconOutlineId)));

        Write(files, new SpriteLinkEntry(First, SpriteLink.Outline(Icon, IconOutline)));

        Assert.That(TagsOf(files, IconPath), Is.EquivalentTo(new[] { "manual-load", $"outline={IconOutlineId}" }));
    }

    [Test]
    public void ShouldReplaceAShadowTagTheSourceCarries()
    {
        var files = Archive(
            (BodyPath, Meta(BodyId, "shadow=2000000000000009", "outfit=test_outfit,torso")),
            (ShadowPath, Meta(ShadowId)));

        Write(files, new SpriteLinkEntry(First, SpriteLink.Shadow(Body, Shadow)));

        Assert.That(TagsOf(files, BodyPath),
            Is.EquivalentTo(new[] { "outfit=test_outfit,torso", $"shadow={ShadowId}" }));
    }

    [Test]
    public void ShouldNotAddATagTheSourceCarries()
    {
        var files = Archive((BodyPath, Meta(BodyId, "outfit=test_outfit,torso")));

        var report = Write(files,
            new SpriteLinkEntry(First, SpriteLink.Outfit(Body, "test_outfit", "torso")),
            new SpriteLinkEntry(First, SpriteLink.Outfit(Body, "second_outfit", "legs")));

        Assert.Multiple(() =>
        {
            Assert.That(TagsOf(files, BodyPath),
                Is.EquivalentTo(new[] { "outfit=test_outfit,torso", "outfit=second_outfit,legs" }));
            Assert.That(report.TagsWritten, Is.EqualTo(1));
        });
    }

    [Test]
    public void ShouldAddAnIdenticalTagFromTwoLinksOnce()
    {
        var files = Archive((BodyPath, Meta(BodyId)));

        var report = Write(files,
            new SpriteLinkEntry(First, SpriteLink.Outfit(Body, "test_outfit", "torso")),
            new SpriteLinkEntry(Second, SpriteLink.Outfit(Body, "test_outfit", "torso")));

        Assert.Multiple(() =>
        {
            Assert.That(TagsOf(files, BodyPath), Is.EqualTo(new[] { "outfit=test_outfit,torso" }));
            Assert.That(report.TagsWritten, Is.EqualTo(1));
        });
    }

    [Test]
    public void ShouldKeepTheSourceMetasOtherKeys()
    {
        var files = Archive(
            (IconPath, """
                [meta_properties]
                id = "1000000000000001"
                asset_kind = "Animation"

                [asset_properties]
                frame_size = [56, 48]
                frame_len = 3
                duration = [0.05, 0.15, 0.05]
                atlas = "Default"
                tags = ["manual-load"]

                [asset_properties.offset]
                horizontal = 28.0
                vertical = "Middle"
                """),
            (IconOutlinePath, Meta(IconOutlineId)));

        Write(files, new SpriteLinkEntry(First, SpriteLink.Outline(Icon, IconOutline)));

        var meta = TomlSerializer.Deserialize<TomlTable>(files.Get(IconPath))!;
        var properties = (TomlTable)meta["meta_properties"];
        var asset = (TomlTable)meta["asset_properties"];
        var offset = (TomlTable)asset["offset"];
        Assert.Multiple(() =>
        {
            Assert.That(properties["id"], Is.EqualTo(IconId));
            Assert.That(properties["asset_kind"], Is.EqualTo("Animation"));
            Assert.That(asset["frame_size"], Is.EqualTo(new object[] { 56L, 48L }));
            Assert.That(asset["frame_len"], Is.EqualTo(3L));
            Assert.That(asset["duration"], Is.EqualTo(new object[] { 0.05d, 0.15d, 0.05d }));
            Assert.That(asset["atlas"], Is.EqualTo("Default"));
            Assert.That(offset["horizontal"], Is.EqualTo(28.0d));
            Assert.That(offset["vertical"], Is.EqualTo("Middle"));
            Assert.That(TagsOf(files, IconPath),
                Is.EquivalentTo(new[] { "manual-load", $"outline={IconOutlineId}" }));
        });
    }

    [Test]
    public void ShouldJoinAnOutfitLinksPartsWithACommaInTagOrder()
    {
        var files = Archive((BodyPath, Meta(BodyId)));

        Write(files, new SpriteLinkEntry(First, SpriteLink.Outfit(Body, "test_outfit", "torso")));

        Assert.That(TagsOf(files, BodyPath), Is.EqualTo(new[] { "outfit=test_outfit,torso" }));
    }

    [Test]
    public void ShouldWriteAToolTagAsToolAttachmentAnimationDirection()
    {
        var files = Archive((BodyPath, Meta(BodyId)));

        Write(files, new SpriteLinkEntry(First,
            SpriteLink.Tool(Body, "sword_copper", "tool_effect_fire", "combo1", "east")));

        Assert.That(TagsOf(files, BodyPath), Is.EqualTo(new[] { "tool=sword_copper,tool_effect_fire,combo1,east" }));
    }

    [Test]
    public void ShouldAccumulateSeveralOutfitAndToolTagsOnOneSprite()
    {
        var files = Archive((BodyPath, Meta(BodyId, "outfit=first_outfit,torso")));

        var report = Write(files,
            new SpriteLinkEntry(First, SpriteLink.Outfit(Body, "second_outfit", "torso")),
            new SpriteLinkEntry(Second, SpriteLink.Outfit(Body, "third_outfit", "legs")),
            new SpriteLinkEntry(First, SpriteLink.Tool(Body, "hoe_copper", "tool", "till", "south")),
            new SpriteLinkEntry(Second, SpriteLink.Tool(Body, "hoe_copper", "tool", "till", "north")));

        Assert.Multiple(() =>
        {
            Assert.That(TagsOf(files, BodyPath), Is.EquivalentTo(new[]
            {
                "outfit=first_outfit,torso",
                "outfit=second_outfit,torso",
                "outfit=third_outfit,legs",
                "tool=hoe_copper,tool,till,south",
                "tool=hoe_copper,tool,till,north",
            }));
            Assert.That(report.Findings, Is.Empty);
        });
    }

    [Test]
    public void ShouldResolveASpriteNameWhateverItsCase()
    {
        const string sourcePath = "animations/Items/spr_UI_Item_Test_Icon.meta.toml";
        var files = Archive(
            (sourcePath, Meta(IconId)),
            ("animations/Items/Outlines/SPR_ui_item_test_icon_outline.meta.toml", Meta(IconOutlineId)));

        var report = Write(files,
            new SpriteLinkEntry(First, SpriteLink.Outline("spr_ui_item_test_icon", "Spr_Ui_Item_Test_Icon_Outline")));

        Assert.Multiple(() =>
        {
            Assert.That(TagsOf(files, sourcePath), Is.EqualTo(new[] { $"outline={IconOutlineId}" }));
            Assert.That(report.Findings, Is.Empty);
        });
    }

    [Test]
    public void ShouldResolveASpriteNameInAnyFolder()
    {
        const string sourcePath = "animations/Deep/Nested Folder/More/spr_ui_item_test_icon.meta.toml";
        var files = Archive(
            (sourcePath, Meta(IconId)),
            ("extra sprites/spr_ui_item_test_icon_outline.meta.toml", Meta(IconOutlineId)));

        var report = Write(files, new SpriteLinkEntry(First, SpriteLink.Outline(Icon, IconOutline)));

        Assert.Multiple(() =>
        {
            Assert.That(TagsOf(files, sourcePath), Is.EqualTo(new[] { $"outline={IconOutlineId}" }));
            Assert.That(report.Findings, Is.Empty);
        });
    }

    [Test]
    public void ShouldPreferTheMetaUnderAnimationsOverASameNamedMetaElsewhere()
    {
        // The copies outside animations/ sit both before and after it, in the
        // archive and by path, so no ordering alone would pick the animations one.
        var files = Archive(
            ("Backup/spr_ui_item_test_icon.meta.toml", Meta("3000000000000001")),
            ("Backup/spr_ui_item_test_icon_outline.meta.toml", Meta("3000000000000002")),
            (IconPath, Meta(IconId)),
            (IconOutlinePath, Meta(IconOutlineId)),
            ("mods extra/spr_ui_item_test_icon.meta.toml", Meta("4000000000000001")),
            ("mods extra/spr_ui_item_test_icon_outline.meta.toml", Meta("4000000000000002")));

        Write(files, new SpriteLinkEntry(First, SpriteLink.Outline(Icon, IconOutline)));

        Assert.Multiple(() =>
        {
            Assert.That(TagsOf(files, IconPath), Is.EqualTo(new[] { $"outline={IconOutlineId}" }));
            Assert.That(files.Written, Is.EqualTo(new[] { IconPath }));
        });
    }

    [Test]
    public void ShouldSkipALinkWhoseSourceIsMissing()
    {
        var files = Archive((IconOutlinePath, Meta(IconOutlineId)));

        var report = Write(files, new SpriteLinkEntry(Second, SpriteLink.Outline(Icon, IconOutline)));

        AssertSkipped(files, report, Second);
    }

    [Test]
    public void ShouldSkipAToolLinkWhoseSourceIsMissing()
    {
        var files = Archive((IconPath, Meta(IconId)));

        var report = Write(files,
            new SpriteLinkEntry(Second, SpriteLink.Tool("spr_test_missing", "sword_copper", "tool", "combo1", "east")));

        AssertSkipped(files, report, Second);
    }

    [Test]
    public void ShouldSkipALinkWhoseTargetIsMissing()
    {
        var files = Archive((IconPath, Meta(IconId)));

        var report = Write(files, new SpriteLinkEntry(Second, SpriteLink.Outline(Icon, IconOutline)));

        AssertSkipped(files, report, Second);
    }

    [TestCase(null)]
    [TestCase("")]
    public void ShouldSkipALinkWhoseTargetHasNoId(string? id)
    {
        var files = Archive((IconPath, Meta(IconId)), (IconOutlinePath, Meta(id)));

        var report = Write(files, new SpriteLinkEntry(Second, SpriteLink.Outline(Icon, IconOutline)));

        AssertSkipped(files, report, Second);
    }

    [TestCase(Side.Source)]
    [TestCase(Side.Target)]
    public void ShouldSkipALinkWhoseMetaIsNotAnAnimation(Side side)
    {
        var files = Archive(
            (IconPath, side == Side.Source ? MetaOfKind(IconId, "Font") : Meta(IconId)),
            (IconOutlinePath, side == Side.Target ? MetaOfKind(IconOutlineId, "Font") : Meta(IconOutlineId)));

        var report = Write(files, new SpriteLinkEntry(Second, SpriteLink.Outline(Icon, IconOutline)));

        AssertSkipped(files, report, Second);
    }

    [TestCase(Side.Source)]
    [TestCase(Side.Target)]
    public void ShouldSkipALinkWhoseMetaDoesNotParse(Side side)
    {
        var files = Archive(
            (IconPath, side == Side.Source ? BrokenMeta : Meta(IconId)),
            (IconOutlinePath, side == Side.Target ? BrokenMeta : Meta(IconOutlineId)));

        var report = Write(files, new SpriteLinkEntry(Second, SpriteLink.Outline(Icon, IconOutline)));

        AssertSkipped(files, report, Second);
    }

    private static IEnumerable<TestCaseData> RefusedLinks()
    {
        yield return Refused("an unknown slot", SpriteLink.Outfit(Body, "test_outfit", "hat"));
        yield return Refused("an unknown attachment", SpriteLink.Tool(Body, "sword_copper", "blade", "combo1", "east"));
        yield return Refused("an unknown animation", SpriteLink.Tool(Body, "sword_copper", "tool", "dance", "east"));
        yield return Refused("an unknown direction", SpriteLink.Tool(Body, "sword_copper", "tool", "combo1", "up"));
        yield return Refused("the direction west", SpriteLink.Tool(Body, "sword_copper", "tool", "combo1", "west"));
        yield return Refused("a comma in an outfit name", SpriteLink.Outfit(Body, "test,outfit", "torso"));
        yield return Refused("an equals sign in an outfit name", SpriteLink.Outfit(Body, "test=outfit", "torso"));
        yield return Refused("a comma in a tool name", SpriteLink.Tool(Body, "sword,copper", "tool", "combo1", "east"));
        yield return Refused("an equals sign in a tool name",
            SpriteLink.Tool(Body, "sword=copper", "tool", "combo1", "east"));
    }

    private static TestCaseData Refused(string what, SpriteLink link) =>
        new TestCaseData(link).SetArgDisplayNames(what);

    [TestCaseSource(nameof(RefusedLinks))]
    public void ShouldSkipALinkWithANameTheGameRefuses(SpriteLink link)
    {
        var files = Archive((BodyPath, Meta(BodyId)));

        var report = Write(files, new SpriteLinkEntry(Second, link));

        AssertSkipped(files, report, Second);
    }

    [TestCase("bogus=1")]
    [TestCase("tool=sword_copper,tool,combo1")]
    [TestCase("outfit=test_outfit,hat")]
    public void ShouldReportARefusedTagOnTheSourceToEachOwnerThatWroteToIt(string refused)
    {
        var files = Archive((BodyPath, Meta(BodyId, refused)));

        var report = Write(files,
            new SpriteLinkEntry(First, SpriteLink.Outfit(Body, "first_outfit", "torso")),
            new SpriteLinkEntry(First, SpriteLink.Outfit(Body, "second_outfit", "legs")),
            new SpriteLinkEntry(Second, SpriteLink.Tool(Body, "hoe_copper", "tool", "till", "south")));

        var naming = report.Findings.Where(f => f.Message.Contains(refused)).Select(f => f.Owner);
        Assert.That(naming, Is.EquivalentTo(new[] { First, Second }));
    }

    [TestCase("manual-load")]
    [TestCase("keep_texture_cpu")]
    public void ShouldNotReportABareTagOnTheSource(string bare)
    {
        var files = Archive((BodyPath, Meta(BodyId, bare)));

        var report = Write(files, new SpriteLinkEntry(First, SpriteLink.Outfit(Body, "test_outfit", "torso")));

        Assert.Multiple(() =>
        {
            Assert.That(report.Findings, Is.Empty);
            Assert.That(TagsOf(files, BodyPath), Is.EquivalentTo(new[] { bare, "outfit=test_outfit,torso" }));
        });
    }

    [Test]
    public void ShouldNotRewriteAMetaWhenNothingChanges()
    {
        var files = Archive(
            (IconPath, Meta(IconId, $"outline={IconOutlineId}")),
            (IconOutlinePath, Meta(IconOutlineId)),
            (BodyPath, Meta(BodyId, "outfit=test_outfit,torso", "tool=hoe_copper,tool,till,south")));

        var report = Write(files,
            new SpriteLinkEntry(First, SpriteLink.Outline(Icon, IconOutline)),
            new SpriteLinkEntry(First, SpriteLink.Outfit(Body, "test_outfit", "torso")),
            new SpriteLinkEntry(Second, SpriteLink.Tool(Body, "hoe_copper", "tool", "till", "south")));

        Assert.Multiple(() =>
        {
            Assert.That(files.Written, Is.Empty);
            Assert.That(report.TagsWritten, Is.Zero);
            Assert.That(report.SpritesWritten, Is.Zero);
            Assert.That(report.Findings, Is.Empty);
        });
    }

    [Test]
    public void ShouldNotRewriteAMetaWhoseTagsEndAsTheyStarted()
    {
        var files = Archive(
            (IconPath, Meta(IconId, $"outline={IconOutlineId}")),
            (IconOutlinePath, Meta(IconOutlineId)),
            (AltOutlinePath, Meta(AltOutlineId)));

        var report = Write(files,
            new SpriteLinkEntry(First, SpriteLink.Outline(Icon, AltOutline)),
            new SpriteLinkEntry(Second, SpriteLink.Outline(Icon, IconOutline)));

        Assert.Multiple(() =>
        {
            Assert.That(files.Written, Is.Empty);
            Assert.That(report.TagsWritten, Is.Zero);
            Assert.That(report.SpritesWritten, Is.Zero);
        });
    }

    [Test]
    public void ShouldCountOneTagForTwoOutlineLinksOnOneSource()
    {
        var files = Archive(
            (IconPath, Meta(IconId)),
            (IconOutlinePath, Meta(IconOutlineId)),
            (AltOutlinePath, Meta(AltOutlineId)));

        var report = Write(files,
            new SpriteLinkEntry(First, SpriteLink.Outline(Icon, IconOutline)),
            new SpriteLinkEntry(Second, SpriteLink.Outline(Icon, AltOutline)));

        Assert.Multiple(() =>
        {
            Assert.That(report.TagsWritten, Is.EqualTo(1));
            Assert.That(report.SpritesWritten, Is.EqualTo(1));
        });
    }

    [Test]
    public void ShouldCountTheTagsAndSpritesWritten()
    {
        var files = Archive(
            (IconPath, Meta(IconId)),
            (IconOutlinePath, Meta(IconOutlineId)),
            (ShadowPath, Meta(ShadowId)),
            (BodyPath, Meta(BodyId, "outfit=test_outfit,torso")));

        var report = Write(files,
            new SpriteLinkEntry(First, SpriteLink.Outline(Icon, IconOutline)),
            new SpriteLinkEntry(First, SpriteLink.Shadow(Icon, Shadow)),
            new SpriteLinkEntry(Second, SpriteLink.Outfit(Body, "test_outfit", "torso")),
            new SpriteLinkEntry(Second, SpriteLink.Outfit(Body, "second_outfit", "legs")),
            new SpriteLinkEntry(Second, SpriteLink.Outfit(Body, "third_outfit", "hat")),
            new SpriteLinkEntry(Second, SpriteLink.Outline("spr_test_missing", IconOutline)));

        Assert.Multiple(() =>
        {
            Assert.That(report.TagsWritten, Is.EqualTo(3));
            Assert.That(report.SpritesWritten, Is.EqualTo(2));
            Assert.That(files.Written, Is.EquivalentTo(new[] { IconPath, BodyPath }));
        });
    }

    [TestCase(false, AltOutlineId)]
    [TestCase(true, IconOutlineId)]
    public void ShouldLetTheLaterOfTwoOutlineLinksOnOneSourceWin(bool altFirst, string expectedId)
    {
        var files = Archive(
            (IconPath, Meta(IconId)),
            (IconOutlinePath, Meta(IconOutlineId)),
            (AltOutlinePath, Meta(AltOutlineId)));

        var links = new[]
        {
            new SpriteLinkEntry(First, SpriteLink.Outline(Icon, IconOutline)),
            new SpriteLinkEntry(Second, SpriteLink.Outline(Icon, AltOutline)),
        };
        if (altFirst) Array.Reverse(links);

        Write(files, links);

        Assert.That(TagsOf(files, IconPath), Is.EqualTo(new[] { $"outline={expectedId}" }));
    }

    [TestCase(SpriteLinkKind.Outfit)]
    [TestCase(SpriteLinkKind.Tool)]
    public void ShouldMoveAKeyFromTheSpriteThatCarriesItToTheSpriteTheLinkNames(SpriteLinkKind kind)
    {
        var files = Archive(
            (HolderPath, Meta(HolderId,
                "manual-load", "outfit=other_outfit,torso", "tool=hoe_copper,tool,till,south", KeyTag(kind))),
            (TakerPath, Meta(TakerId)));

        var report = Write(files, new SpriteLinkEntry(Second, KeyLink(kind, Taker)));

        Assert.Multiple(() =>
        {
            Assert.That(TagsOf(files, TakerPath), Is.EqualTo(new[] { KeyTag(kind) }));
            Assert.That(TagsOf(files, HolderPath), Is.EquivalentTo(new[]
            {
                "manual-load", "outfit=other_outfit,torso", "tool=hoe_copper,tool,till,south",
            }));
            Assert.That(files.Written, Is.EquivalentTo(new[] { HolderPath, TakerPath }));
            Assert.That(report.SpritesWritten, Is.EqualTo(2));
            Assert.That(report.Findings, Is.Empty);
            AssertOneMove(report, HolderPath, TakerPath, KeyTag(kind), Second);
        });
    }

    [TestCase(SpriteLinkKind.Outfit)]
    [TestCase(SpriteLinkKind.Tool)]
    public void ShouldTakeAKeyOffEverySpriteThatCarriesIt(SpriteLinkKind kind)
    {
        var files = Archive(
            (HolderPath, Meta(HolderId, KeyTag(kind))),
            (BodyPath, Meta(BodyId, KeyTag(kind))),
            (TakerPath, Meta(TakerId)));

        var report = Write(files, new SpriteLinkEntry(Second, KeyLink(kind, Taker)));

        Assert.Multiple(() =>
        {
            Assert.That(TagsOf(files, TakerPath), Is.EqualTo(new[] { KeyTag(kind) }));
            Assert.That(TagsOf(files, HolderPath), Is.Empty);
            Assert.That(TagsOf(files, BodyPath), Is.Empty);
            Assert.That(report.Moves, Has.Count.EqualTo(2));
        });
    }

    [TestCase(false)]
    [TestCase(true)]
    public void ShouldLetTheLaterOfTwoLinksForOneKeyWin(bool takerFirst)
    {
        var files = Archive((HolderPath, Meta(HolderId)), (TakerPath, Meta(TakerId)));

        var links = new[]
        {
            new SpriteLinkEntry(First, KeyLink(SpriteLinkKind.Outfit, Holder)),
            new SpriteLinkEntry(Second, KeyLink(SpriteLinkKind.Outfit, Taker)),
        };
        if (takerFirst) Array.Reverse(links);

        Write(files, links);

        var (earlier, later) = takerFirst ? (TakerPath, HolderPath) : (HolderPath, TakerPath);
        Assert.Multiple(() =>
        {
            Assert.That(TagsOf(files, later), Is.EqualTo(new[] { KeyTag(SpriteLinkKind.Outfit) }));
            Assert.That(TagsOf(files, earlier), Is.Empty);
        });
    }

    [TestCase(SpriteLinkKind.Outfit)]
    [TestCase(SpriteLinkKind.Tool)]
    public void ShouldNotMoveAKeyTheLinkedSpriteCarries(SpriteLinkKind kind)
    {
        var files = Archive((HolderPath, Meta(HolderId, KeyTag(kind))));

        var report = Write(files, new SpriteLinkEntry(Second, KeyLink(kind, Holder)));

        Assert.Multiple(() =>
        {
            Assert.That(TagsOf(files, HolderPath), Is.EqualTo(new[] { KeyTag(kind) }));
            Assert.That(files.Written, Is.Empty);
            Assert.That(report.Moves, Is.Empty);
        });
    }

    // The first path lies outside animations/, and the second spells spr_ in capitals.
    [TestCase("images/x/spr_y.meta.toml")]
    [TestCase("animations/Player/Test/SPR_Test_Holder.meta.toml")]
    public void ShouldTakeAKeyOffASpriteMetaAnywhereInTheArchive(string holderPath)
    {
        var tag = KeyTag(SpriteLinkKind.Outfit);
        var files = Archive((holderPath, Meta(HolderId, "manual-load", tag)), (TakerPath, Meta(TakerId)));

        var report = Write(files, new SpriteLinkEntry(Second, KeyLink(SpriteLinkKind.Outfit, Taker)));

        Assert.Multiple(() =>
        {
            Assert.That(TagsOf(files, TakerPath), Is.EqualTo(new[] { tag }));
            Assert.That(TagsOf(files, holderPath), Is.EqualTo(new[] { "manual-load" }));
            AssertOneMove(report, holderPath, TakerPath, tag, Second);
        });
    }

    // The second path puts spr_ on a folder and not on the file name.
    [TestCase("some/folder/poly_x.meta.toml")]
    [TestCase("animations/spr_folder/poly_x.meta.toml")]
    public void ShouldLeaveAKeyOnAMetaThatIsNotASprite(string path)
    {
        // The meta is an animation, so only its file name keeps the writer from
        // taking the tag off it.
        var text = Meta("1000000000000009", KeyTag(SpriteLinkKind.Outfit));
        var files = Archive((path, text), (TakerPath, Meta(TakerId)));

        var report = Write(files, new SpriteLinkEntry(Second, KeyLink(SpriteLinkKind.Outfit, Taker)));

        Assert.Multiple(() =>
        {
            Assert.That(files.Get(path), Is.EqualTo(text));
            Assert.That(files.Written, Is.EqualTo(new[] { TakerPath }));
            Assert.That(report.Moves, Is.Empty);
        });
    }

    [TestCase(SpriteLinkKind.Outline)]
    [TestCase(SpriteLinkKind.Shadow)]
    public void ShouldLetTwoSpritesShareOneTarget(SpriteLinkKind kind)
    {
        var (link, tag) = kind == SpriteLinkKind.Outline
            ? (SpriteLink.Outline(SecondIcon, IconOutline), $"outline={IconOutlineId}")
            : (SpriteLink.Shadow(SecondIcon, Shadow), $"shadow={ShadowId}");
        var files = Archive(
            (IconPath, Meta(IconId, tag)),
            (SecondIconPath, Meta(SecondIconId)),
            (IconOutlinePath, Meta(IconOutlineId)),
            (ShadowPath, Meta(ShadowId)));

        var report = Write(files, new SpriteLinkEntry(Second, link));

        Assert.Multiple(() =>
        {
            Assert.That(TagsOf(files, SecondIconPath), Is.EqualTo(new[] { tag }));
            Assert.That(TagsOf(files, IconPath), Is.EqualTo(new[] { tag }));
            Assert.That(files.Written, Is.EqualTo(new[] { SecondIconPath }));
            Assert.That(report.Moves, Is.Empty);
        });
    }

    private static IEnumerable<TestCaseData> SelfLinks()
    {
        yield return new TestCaseData(SpriteLink.Outline(Icon, Icon)).SetArgDisplayNames("an outline");
        yield return new TestCaseData(SpriteLink.Shadow(Icon, Icon)).SetArgDisplayNames("a shadow");
        yield return new TestCaseData(SpriteLink.Outline(Icon, Icon.ToUpperInvariant()))
            .SetArgDisplayNames("an outline that names the target in another case");
    }

    [TestCaseSource(nameof(SelfLinks))]
    public void ShouldSkipALinkFromASpriteToItself(SpriteLink link)
    {
        var files = Archive((IconPath, Meta(IconId)));

        var report = Write(files, new SpriteLinkEntry(Second, link));

        AssertSkipped(files, report, Second);
        Assert.That(MessagesOf(report), Does.Contain("to itself"));
    }

    [TestCase(Side.Source)]
    [TestCase(Side.Target)]
    public void ShouldAcceptAMetaThatNamesNoAssetKind(Side side)
    {
        var files = Archive(
            (IconPath, side == Side.Source ? MetaOfKind(IconId, null) : Meta(IconId)),
            (IconOutlinePath, side == Side.Target ? MetaOfKind(IconOutlineId, null) : Meta(IconOutlineId)));

        var report = Write(files, new SpriteLinkEntry(First, SpriteLink.Outline(Icon, IconOutline)));

        Assert.Multiple(() =>
        {
            Assert.That(TagsOf(files, IconPath), Is.EqualTo(new[] { $"outline={IconOutlineId}" }));
            Assert.That(report.Findings, Is.Empty);
        });
    }

    [TestCase(Side.Source, Fault.Missing)]
    [TestCase(Side.Target, Fault.Missing)]
    [TestCase(Side.Source, Fault.OtherKind)]
    [TestCase(Side.Target, Fault.OtherKind)]
    [TestCase(Side.Source, Fault.Unparsed)]
    [TestCase(Side.Target, Fault.Unparsed)]
    public void ShouldTellApartWhyALinkWasSkipped(Side side, Fault fault)
    {
        string Faulty(string id) => fault == Fault.OtherKind ? MetaOfKind(id, "Shape") : BrokenMeta;

        var metas = new List<(string Path, string Text)>();
        if (side != Side.Source || fault != Fault.Missing)
            metas.Add((IconPath, side == Side.Source ? Faulty(IconId) : Meta(IconId)));
        if (side != Side.Target || fault != Fault.Missing)
            metas.Add((IconOutlinePath, side == Side.Target ? Faulty(IconOutlineId) : Meta(IconOutlineId)));
        var files = Archive(metas.ToArray());

        var report = Write(files, new SpriteLinkEntry(Second, SpriteLink.Outline(Icon, IconOutline)));

        var words = new Dictionary<Fault, string>
        {
            [Fault.Missing] = $"no sprite '{(side == Side.Source ? Icon : IconOutline)}'",
            [Fault.OtherKind] = "Shape",
            [Fault.Unparsed] = "does not parse",
        };
        AssertSkipped(files, report, Second);
        var messages = MessagesOf(report);
        Assert.Multiple(() =>
        {
            foreach (var (each, text) in words)
                Assert.That(messages, each == fault ? Does.Contain(text) : Does.Not.Contain(text));
        });
    }

    [Test]
    public void ShouldKeepTagsEntriesThatAreNotStrings()
    {
        var files = Archive(
            (IconPath, """
                [meta_properties]
                id = "1000000000000001"
                asset_kind = "Animation"

                [asset_properties]
                tags = ["manual-load", 7, true]
                """),
            (IconOutlinePath, Meta(IconOutlineId)));

        Write(files, new SpriteLinkEntry(First, SpriteLink.Outline(Icon, IconOutline)));

        Assert.That(TagEntriesOf(files, IconPath),
            Is.EquivalentTo(new object[] { "manual-load", 7L, true, $"outline={IconOutlineId}" }));
    }

    [Test]
    public void ShouldTurnATagsStringIntoAnArrayThatKeepsIt()
    {
        var files = Archive(
            (IconPath, """
                [meta_properties]
                id = "1000000000000001"
                asset_kind = "Animation"

                [asset_properties]
                tags = "manual-load"
                """),
            (IconOutlinePath, Meta(IconOutlineId)));

        Write(files, new SpriteLinkEntry(First, SpriteLink.Outline(Icon, IconOutline)));

        Assert.That(TagEntriesOf(files, IconPath),
            Is.EquivalentTo(new object[] { "manual-load", $"outline={IconOutlineId}" }));
    }

    // Builds the link that gives a source the outfit or tool key the move cases
    // share. KeyTag gives the tag that link writes.
    private static SpriteLink KeyLink(SpriteLinkKind kind, string source) => kind == SpriteLinkKind.Outfit
        ? SpriteLink.Outfit(source, "test_outfit", "feet")
        : SpriteLink.Tool(source, "sword_copper", "tool", "combo1", "east");

    private static string KeyTag(SpriteLinkKind kind) => kind == SpriteLinkKind.Outfit
        ? "outfit=test_outfit,feet"
        : "tool=sword_copper,tool,combo1,east";

    private static RecordingFiles Archive(params (string Path, string Text)[] metas) =>
        new(metas.ToDictionary(meta => meta.Path, meta => meta.Text));

    private static SpriteTagReport Write(RecordingFiles files, params SpriteLinkEntry[] entries) =>
        new SpriteTagWriter(files).Write(entries);

    // Builds a sprite meta in the shape the archive uses. A null id leaves the
    // id key out, and a null asset kind leaves the asset_kind key out.
    private static string Meta(string? id, params string[] tags) => MetaOfKind(id, "Animation", tags);

    private static string MetaOfKind(string? id, string? assetKind, params string[] tags)
    {
        var lines = new List<string> { "[meta_properties]" };
        if (id is not null) lines.Add($"id = \"{id}\"");
        if (assetKind is not null) lines.Add($"asset_kind = \"{assetKind}\"");
        lines.Add("");
        lines.Add("[asset_properties]");
        lines.Add("frame_size = [16, 16]");
        lines.Add("atlas = \"Default\"");
        if (tags.Length > 0) lines.Add($"tags = [{string.Join(", ", tags.Select(tag => $"\"{tag}\""))}]");
        return string.Join("\n", lines) + "\n";
    }

    private static List<string> TagsOf(RecordingFiles files, string path)
    {
        var meta = TomlSerializer.Deserialize<TomlTable>(files.Get(path))!;
        var asset = (TomlTable)meta["asset_properties"];
        return asset.TryGetValue("tags", out var tags) ? ((TomlArray)tags!).Cast<string>().ToList() : [];
    }

    // Reads every entry of a meta's tags array, whatever its type.
    private static List<object?> TagEntriesOf(RecordingFiles files, string path)
    {
        var meta = TomlSerializer.Deserialize<TomlTable>(files.Get(path))!;
        var tags = ((TomlTable)meta["asset_properties"])["tags"];
        Assert.That(tags, Is.InstanceOf<TomlArray>(), "the tags value is an array");
        return ((TomlArray)tags!).ToList();
    }

    private static string MessagesOf(SpriteTagReport report) =>
        string.Join("\n", report.Findings.Select(finding => finding.Message));

    // Checks that the report holds one move, and that the move names the sprite
    // the tag left, the sprite it went to, the tag and the mod whose link moved it.
    private static void AssertOneMove(SpriteTagReport report, string from, string to, string tag, string owner)
    {
        var moves = string.Join("\n", report.Moves);
        Assert.Multiple(() =>
        {
            Assert.That(report.Moves, Has.Count.EqualTo(1));
            Assert.That(moves, Does.Contain(from));
            Assert.That(moves, Does.Contain(to));
            Assert.That(moves, Does.Contain(tag));
            Assert.That(moves, Does.Contain(owner));
        });
    }

    private static void AssertSkipped(RecordingFiles files, SpriteTagReport report, string owner)
    {
        Assert.Multiple(() =>
        {
            Assert.That(files.Written, Is.Empty, "nothing is written for a skipped link");
            Assert.That(report.Findings, Has.Count.EqualTo(1));
            Assert.That(report.Findings.Select(finding => finding.Owner), Is.All.EqualTo(owner));
            Assert.That(report.TagsWritten, Is.Zero);
            Assert.That(report.SpritesWritten, Is.Zero);
        });
    }

    // Holds the archive in memory and records every path written, so a case
    // can tell a rewritten meta from one left alone.
    private sealed class RecordingFiles(Dictionary<string, string> files) : IFileModifier
    {
        private readonly MockFileModifier _inner = new(files);

        public List<string> Written { get; } = [];

        public string Get(string path) => _inner.GetFile(path);

        public bool Exists(string file) => _inner.Exists(file);

        public string Read(string file) => _inner.Read(file);

        public Stream GetReadStream(string file) => _inner.GetReadStream(file);

        public void Write(string file, string contents)
        {
            Written.Add(file);
            _inner.Write(file, contents);
        }

        public void Write(string file, byte[] contents)
        {
            Written.Add(file);
            _inner.Write(file, contents);
        }

        public Stream GetWriteStream(string file) => throw new NotSupportedException();

        public string[] FindFiles(string path, string pattern) => _inner.FindFiles(path, pattern);

        public bool ConditionalRestoreBackup(string file, Func<bool> condition) =>
            _inner.ConditionalRestoreBackup(file, condition);
    }
}
