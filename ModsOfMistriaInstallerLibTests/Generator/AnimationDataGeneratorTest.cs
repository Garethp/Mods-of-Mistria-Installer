using Garethp.ModsOfMistriaInstallerLib;
using Garethp.ModsOfMistriaInstallerLib.Generator;
using Garethp.ModsOfMistriaInstallerLib.Lang;
using Garethp.ModsOfMistriaInstallerLib.ModTypes;
using Garethp.ModsOfMistriaInstallerLib.SpriteTags;
using ModsOfMistriaInstallerLibTests.Fixtures;

namespace ModsOfMistriaInstallerLibTests.Generator;

// The animation data files a mod ships become sprite links, one for each entry
// that names a sprite.
[TestFixture]
public class AnimationDataGeneratorTest
{
    private const string Outlines = "data_files/animation/outlines.json";
    private const string Shadows = "data_files/animation/shadow_manifest.json";
    private const string OutfitParts = "data_files/animation/player_asset_parts.json";
    private const string Tools = "data_files/animation/player_tools.json";

    private static MockMod Mod(Dictionary<string, object> files) => new(files);

    private static List<string> Links(IMod mod) =>
        new AnimationDataGenerator().Generate(mod).SpriteLinks.Select(Describe).ToList();

    private static string Describe(SpriteLink link) =>
        $"{link.KindName} {link.Source} [{string.Join(", ", link.Parts)}]";

    [Test]
    public void ShouldLinkEachOutlineEntryFromTheSourceToTheTarget()
    {
        var mod = Mod(new Dictionary<string, object>
        {
            [Outlines] = """
                         {
                           "spr_ui_item_apple": "spr_ui_item_apple_outline",
                           "spr_ui_item_pear": "spr_ui_item_pear_outline"
                         }
                         """,
        });

        Assert.That(Links(mod), Is.EqualTo(new[]
        {
            "outline spr_ui_item_apple [spr_ui_item_apple_outline]",
            "outline spr_ui_item_pear [spr_ui_item_pear_outline]",
        }));
    }

    [Test]
    public void ShouldLinkEachShadowEntryFromTheSourceToTheTarget()
    {
        var mod = Mod(new Dictionary<string, object>
        {
            [Shadows] = """{ "spr_tree_oak": "spr_tree_oak_shadow" }""",
        });

        Assert.That(Links(mod), Is.EqualTo(new[] { "shadow spr_tree_oak [spr_tree_oak_shadow]" }));
    }

    [Test]
    public void ShouldLinkEachOutfitSlotSpriteToItsOutfitAndSlot()
    {
        var mod = Mod(new Dictionary<string, object>
        {
            [OutfitParts] = """
                            {
                              "farmer_top": {
                                "torso": "spr_player_farmer_top_torso",
                                "sleeve_left": "spr_player_farmer_top_sleeve_left"
                              },
                              "farmer_hat": { "head_gear": "spr_player_farmer_hat_head_gear" }
                            }
                            """,
        });

        Assert.That(Links(mod), Is.EqualTo(new[]
        {
            "outfit spr_player_farmer_top_torso [farmer_top, torso]",
            "outfit spr_player_farmer_top_sleeve_left [farmer_top, sleeve_left]",
            "outfit spr_player_farmer_hat_head_gear [farmer_hat, head_gear]",
        }));
    }

    [Test]
    public void ShouldLinkEachToolFrameWithTheAttachmentBeforeTheAnimation()
    {
        var mod = Mod(new Dictionary<string, object>
        {
            [Tools] = """
                      {
                        "hoe_copper": {
                          "till": {
                            "tool": { "east": "spr_hoe_copper_till_east", "north": "spr_hoe_copper_till_north" },
                            "tool_effect": { "south": "spr_hoe_copper_till_effect_south" }
                          }
                        },
                        "axe_copper": {
                          "axe": { "tool": { "south": "spr_axe_copper_axe_south" } }
                        }
                      }
                      """,
        });

        Assert.That(Links(mod), Is.EqualTo(new[]
        {
            "tool spr_hoe_copper_till_east [hoe_copper, tool, till, east]",
            "tool spr_hoe_copper_till_north [hoe_copper, tool, till, north]",
            "tool spr_hoe_copper_till_effect_south [hoe_copper, tool_effect, till, south]",
            "tool spr_axe_copper_axe_south [axe_copper, tool, axe, south]",
        }));
    }

    [Test]
    public void ShouldLinkTheEntriesOfEveryFileAModShips()
    {
        var mod = Mod(new Dictionary<string, object>
        {
            [Outlines] = """{ "spr_ui_item_apple": "spr_ui_item_apple_outline" }""",
            [Shadows] = """{ "spr_tree_oak": "spr_tree_oak_shadow" }""",
            [OutfitParts] = """{ "farmer_top": { "torso": "spr_player_farmer_top_torso" } }""",
            [Tools] = """{ "hoe_copper": { "till": { "tool": { "east": "spr_hoe_copper_till_east" } } } }""",
            ["data_files/other.json"] = """{ "spr_unrelated": "spr_unrelated_outline" }""",
        });

        Assert.That(Links(mod), Is.EquivalentTo(new[]
        {
            "outline spr_ui_item_apple [spr_ui_item_apple_outline]",
            "shadow spr_tree_oak [spr_tree_oak_shadow]",
            "outfit spr_player_farmer_top_torso [farmer_top, torso]",
            "tool spr_hoe_copper_till_east [hoe_copper, tool, till, east]",
        }));
    }

    [Test]
    public void ShouldProduceSpriteLinksAndNoFiles()
    {
        var mod = Mod(new Dictionary<string, object>
        {
            [Outlines] = """{ "spr_ui_item_apple": "spr_ui_item_apple_outline" }""",
            [Shadows] = """{ "spr_tree_oak": "spr_tree_oak_shadow" }""",
            [OutfitParts] = """{ "farmer_top": { "torso": "spr_player_farmer_top_torso" } }""",
            [Tools] = """{ "hoe_copper": { "till": { "tool": { "east": "spr_hoe_copper_till_east" } } } }""",
        });

        var information = new AnimationDataGenerator().Generate(mod);

        Assert.That(information.SpriteLinks, Has.Count.EqualTo(4));
        Assert.That(information.Json, Is.Empty);
        Assert.That(information.Toml, Is.Empty);
        Assert.That(information.Mist, Is.Empty);
        Assert.That(information.AnimationGroups, Is.Empty);
    }

    [Test]
    public void ShouldSkipAnEmptySpriteNameWithoutAWarning()
    {
        var mod = Mod(new Dictionary<string, object>
        {
            [Outlines] = """{ "spr_ui_item_apple": "", "spr_ui_item_pear": "spr_ui_item_pear_outline" }""",
            [Shadows] = """{ "spr_tree_oak": "" }""",
            [OutfitParts] = """{ "farmer_top": { "torso": "", "waist": "spr_player_farmer_top_waist" } }""",
            [Tools] = """{ "hoe_copper": { "till": { "tool": { "east": "", "north": "" } } } }""",
        });

        Assert.That(Links(mod), Is.EquivalentTo(new[]
        {
            "outline spr_ui_item_pear [spr_ui_item_pear_outline]",
            "outfit spr_player_farmer_top_waist [farmer_top, waist]",
        }));

        var validation = new AnimationDataGenerator().Validate(mod);
        Assert.That(validation.Status, Is.EqualTo(ValidationStatus.Valid));
    }

    [Test]
    public void ShouldPassNamesThroughForTheTagWriterToJudge()
    {
        var mod = Mod(new Dictionary<string, object>
        {
            [OutfitParts] = """{ "farmer_top": { "not_a_slot": "spr_player_farmer_top_extra" } }""",
            [Tools] = """{ "hoe_copper": { "not_an_animation": { "tool": { "west": "spr_hoe_copper_west" } } } }""",
        });

        Assert.That(Links(mod), Is.EquivalentTo(new[]
        {
            "outfit spr_player_farmer_top_extra [farmer_top, not_a_slot]",
            "tool spr_hoe_copper_west [hoe_copper, tool, not_an_animation, west]",
        }));
        Assert.That(new AnimationDataGenerator().Validate(mod).Status, Is.EqualTo(ValidationStatus.Valid));
    }

    [Test]
    public void ShouldSkipAndWarnAboutAnEntryThatIsNotASpriteName()
    {
        var mod = Mod(new Dictionary<string, object>
        {
            [Outlines] = """
                         {
                           "spr_number": 5,
                           "spr_nothing": null,
                           "spr_list": ["spr_list_outline"],
                           "spr_ui_item_pear": "spr_ui_item_pear_outline"
                         }
                         """,
        });

        Assert.That(Links(mod), Is.EqualTo(new[] { "outline spr_ui_item_pear [spr_ui_item_pear_outline]" }));

        var validation = new AnimationDataGenerator().Validate(mod);
        Assert.That(validation.Errors, Is.Empty);
        Assert.That(validation.Warnings, Has.Count.EqualTo(3));
        Assert.That(validation.Warnings.Select(w => w.FileName), Is.All.EqualTo(Outlines));
        Assert.That(validation.Warnings[0].Message, Does.Contain("'spr_number'"));
        Assert.That(validation.Warnings[1].Message, Does.Contain("'spr_nothing'"));
        Assert.That(validation.Warnings[2].Message, Does.Contain("'spr_list'"));
    }

    [Test]
    public void ShouldSkipAndWarnAboutAnOutfitEntryOfTheWrongShape()
    {
        var mod = Mod(new Dictionary<string, object>
        {
            [OutfitParts] = """
                            {
                              "flat_outfit": "spr_player_flat_outfit",
                              "farmer_top": { "torso": 7, "waist": "spr_player_farmer_top_waist" }
                            }
                            """,
        });

        Assert.That(Links(mod), Is.EqualTo(new[] { "outfit spr_player_farmer_top_waist [farmer_top, waist]" }));

        var validation = new AnimationDataGenerator().Validate(mod);
        Assert.That(validation.Errors, Is.Empty);
        Assert.That(validation.Warnings, Has.Count.EqualTo(2));
        Assert.That(validation.Warnings.Select(w => w.FileName), Is.All.EqualTo(OutfitParts));

        var messages = validation.Warnings.Select(w => w.Message).ToList();
        Assert.That(messages, Has.Some.Contains("'flat_outfit'"));
        Assert.That(messages, Has.Some.Contains("'farmer_top.torso'"));
    }

    [Test]
    public void ShouldSkipAndWarnAboutAToolEntryOfTheWrongShapeAtEachLevel()
    {
        var mod = Mod(new Dictionary<string, object>
        {
            [Tools] = """
                      {
                        "flat_tool": "spr_flat_tool",
                        "hoe_copper": {
                          "flat_animation": ["spr_flat_animation"],
                          "till": {
                            "flat_attachment": 3,
                            "tool": { "east": false, "north": "spr_hoe_copper_till_north" }
                          }
                        }
                      }
                      """,
        });

        Assert.That(Links(mod), Is.EqualTo(new[] { "tool spr_hoe_copper_till_north [hoe_copper, tool, till, north]" }));

        var validation = new AnimationDataGenerator().Validate(mod);
        Assert.That(validation.Errors, Is.Empty);
        Assert.That(validation.Warnings, Has.Count.EqualTo(4));
        Assert.That(validation.Warnings.Select(w => w.FileName), Is.All.EqualTo(Tools));

        var messages = validation.Warnings.Select(w => w.Message).ToList();
        Assert.That(messages, Has.Some.Contains("'flat_tool'"));
        Assert.That(messages, Has.Some.Contains("'hoe_copper.flat_animation'"));
        Assert.That(messages, Has.Some.Contains("'hoe_copper.till.flat_attachment'"));
        Assert.That(messages, Has.Some.Contains("'hoe_copper.till.tool.east'"));
    }

    [Test]
    public void ShouldReportAFileThatDoesNotParseAsAnError()
    {
        var mod = Mod(new Dictionary<string, object>
        {
            [Outlines] = """{ "spr_ui_item_apple": """,
            [Shadows] = """{ "spr_tree_oak": "spr_tree_oak_shadow" }""",
        });

        var validation = new AnimationDataGenerator().Validate(mod);
        Assert.That(validation.Status, Is.EqualTo(ValidationStatus.Invalid));
        Assert.That(validation.Errors, Has.Count.EqualTo(1));
        Assert.That(validation.Errors[0].FileName, Is.EqualTo(Outlines));
        Assert.That(validation.Errors[0].Message,
            Does.StartWith(string.Format(Resources.CoreCouldNotParseFile, "")));

        Assert.That(Links(mod), Is.EqualTo(new[] { "shadow spr_tree_oak [spr_tree_oak_shadow]" }));
    }

    [TestCase("data_files/animation/outlines.json")]
    [TestCase("Data_Files/Animation/Outlines.json")]
    [TestCase("DATA_FILES/ANIMATION/OUTLINES.JSON")]
    [TestCase("data_files\\animation\\outlines.json")]
    [TestCase("Data_Files\\Animation/OUTLINES.json")]
    public void ShouldFindTheFileWhateverTheCaseAndSlashes(string path)
    {
        var mod = Mod(new Dictionary<string, object>
        {
            [path] = """{ "spr_ui_item_apple": "spr_ui_item_apple_outline" }""",
        });

        Assert.That(new AnimationDataGenerator().CanGenerate(mod), Is.True);
        Assert.That(Links(mod), Is.EqualTo(new[] { "outline spr_ui_item_apple [spr_ui_item_apple_outline]" }));
    }

    [TestCase("data_files/animation/extra/outlines.json")]
    [TestCase("assets/data_files/animation/outlines.json")]
    [TestCase("data_files/outlines.json")]
    [TestCase("data_files/animation/outlines_extra.json")]
    [TestCase("data_files/animation/outlines.toml")]
    public void ShouldReadOnlyTheExactPaths(string path)
    {
        var mod = Mod(new Dictionary<string, object>
        {
            [path] = """{ "spr_ui_item_apple": "spr_ui_item_apple_outline" }""",
        });

        Assert.That(new AnimationDataGenerator().CanGenerate(mod), Is.False);
        Assert.That(Links(mod), Is.Empty);
        Assert.That(new AnimationDataGenerator().Validate(mod).Status, Is.EqualTo(ValidationStatus.Valid));
    }

    [TestCase(Outlines)]
    [TestCase(Shadows)]
    [TestCase(OutfitParts)]
    [TestCase(Tools)]
    public void ShouldGenerateWhenAnyOfTheFilesIsPresent(string path)
    {
        var mod = Mod(new Dictionary<string, object> { [path] = "{}" });

        Assert.That(new AnimationDataGenerator().CanGenerate(mod), Is.True);
    }

    [Test]
    public void ShouldReadTheFilesThroughAGeneratedOverlay()
    {
        var inner = Mod(new Dictionary<string, object>
        {
            [Shadows] = """{ "spr_tree_oak": "spr_tree_oak_shadow" }""",
        });
        var overlay = new GeneratedOverlayMod(inner, new Dictionary<string, string>
        {
            ["animations/Trees/spr_tree_oak.meta.toml"] = "",
        });

        Assert.That(Links(overlay), Is.EqualTo(new[] { "shadow spr_tree_oak [spr_tree_oak_shadow]" }));
    }

    [Test]
    public void ShouldRunForEveryModThroughTheInstallersGenerators()
    {
        Assert.That(ModInstaller.GetGenerators().OfType<AnimationDataGenerator>().Count(), Is.EqualTo(1));
    }
}
