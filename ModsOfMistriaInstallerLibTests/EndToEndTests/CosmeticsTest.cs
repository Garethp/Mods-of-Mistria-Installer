using ModsOfMistriaInstallerLibTests.Fixtures;
using ModsOfMistriaInstallerLibTests.TestUtils;
using ModsOfMistriaInstallerLibTests.Utils;
using Tomlyn;
using Tomlyn.Model;

namespace ModsOfMistriaInstallerLibTests.EndToEndTests;

[TestFixture]
public class CosmeticsTest
{
    private MockMod GetSimpleMod()
    {
        return new MockMod(new Dictionary<string, object>
        {
            {
                "momi/cosmetics/lryn_celine_cosmetic.toml",
                """
                [lryn_celine_summer_skirt]
                name = "Celine's summer skirt"
                ui_slot = "bottom"
                ui_sub_category = "skirt"

                lut = "images/lut.png"
                ui_sprites = {
                    ui = "images/ui.png",
                    outline = "images/outline.png"
                }
                
                cosmetic_sprites = { waist = "images/skirt.png" }
                """
            },
            {
                "images/skirt.png",
                FixtureHandler.ReadAllBytes("OutfitMod/skirt.png")
            },
            {
                "images/lut.png",
                FixtureHandler.ReadAllBytes("OutfitMod/lut.png")
            },
            {
                "images/outline.png",
                FixtureHandler.ReadAllBytes("OutfitMod/outline.png")
            },
            {
                "images/ui.png",
                FixtureHandler.ReadAllBytes("OutfitMod/ui.png")
            }
        });
    }
    
    [Test]
    public void ShouldInstallACosmetic()
    {
        var fileModifier = new MockFileModifier(new ());
        
        var mod = GetSimpleMod();
        
        new MockInstaller().InstallMod(mod, fileModifier);
        
        // Check that a UI Item .meta.toml and poly file was created
        Assert.That(fileModifier.Exists("animations/mock.mod/lryn_celine_summer_skirt/spr_ui_item_wearable_lryn_celine_summer_skirt.meta.toml"), Is.True);
        Assert.That(
            fileModifier.GetFile("animations/mock.mod/lryn_celine_summer_skirt/spr_ui_item_wearable_lryn_celine_summer_skirt.meta.toml"),
            new ContainsTomlConstraint(FixtureHandler.ReadAllText("OutfitMod/cosmetic_output/ui.meta.toml"))
        );
        
        Assert.That(fileModifier.Exists("shapes/mock.mod/lryn_celine_summer_skirt/poly_ui_item_wearable_lryn_celine_summer_skirt.meta.toml"), Is.True);
        Assert.That(
            fileModifier.GetFile("shapes/mock.mod/lryn_celine_summer_skirt/poly_ui_item_wearable_lryn_celine_summer_skirt.meta.toml"),
            new ContainsTomlConstraint(FixtureHandler.ReadAllText("OutfitMod/cosmetic_output/ui.poly.toml"))    
        );
        
        // Check that a UI Outline .meta.toml and poly file was created
        Assert.That(fileModifier.Exists("animations/mock.mod/lryn_celine_summer_skirt/spr_lryn_celine_summer_skirt_outline.meta.toml"), Is.True);
        Assert.That(
            fileModifier.GetFile("animations/mock.mod/lryn_celine_summer_skirt/spr_lryn_celine_summer_skirt_outline.meta.toml"),
            new ContainsTomlConstraint(FixtureHandler.ReadAllText("OutfitMod/cosmetic_output/outline.meta.toml"))
        );
        
        Assert.That(fileModifier.Exists("shapes/mock.mod/lryn_celine_summer_skirt/poly_lryn_celine_summer_skirt_outline.meta.toml"), Is.True);
        Assert.That(
            fileModifier.GetFile("shapes/mock.mod/lryn_celine_summer_skirt/poly_lryn_celine_summer_skirt_outline.meta.toml"),
            new ContainsTomlConstraint(FixtureHandler.ReadAllText("OutfitMod/cosmetic_output/outline.poly.toml"))
        );
        
        // Check that the Player Item .meta.toml and poly files were created
        Assert.That(fileModifier.Exists("animations/mock.mod/lryn_celine_summer_skirt/spr_lryn_celine_summer_skirt_waist.meta.toml"), Is.True);
        Assert.That(
            fileModifier.GetFile("animations/mock.mod/lryn_celine_summer_skirt/spr_lryn_celine_summer_skirt_waist.meta.toml"),
            new ContainsTomlConstraint(FixtureHandler.ReadAllText("OutfitMod/cosmetic_output/waist.meta.toml"))
        );
        
        Assert.That(fileModifier.Exists("shapes/mock.mod/lryn_celine_summer_skirt/poly_lryn_celine_summer_skirt_waist.meta.toml"), Is.True);
        Assert.That(
            fileModifier.GetFile("shapes/mock.mod/lryn_celine_summer_skirt/poly_lryn_celine_summer_skirt_waist.meta.toml"),
            new ContainsTomlConstraint(FixtureHandler.ReadAllText("OutfitMod/cosmetic_output/waist.poly.toml"))
        );
        
        // Check that it was inserted into player_assets
        Assert.That(fileModifier.Exists("fiddle/player_assets.toml"), Is.True);
        Assert.That(
            fileModifier.GetFile("fiddle/player_assets.toml"),
            new ContainsTomlConstraint(FixtureHandler.ReadAllText("OutfitMod/cosmetic_output/player_assets.toml"))
        );
        
        // Check that the icon is tagged with its outline's id
        var outlineId = MetaId(fileModifier, "animations/mock.mod/lryn_celine_summer_skirt/spr_lryn_celine_summer_skirt_outline.meta.toml");
        Assert.That(
            Tags(fileModifier, "animations/mock.mod/lryn_celine_summer_skirt/spr_ui_item_wearable_lryn_celine_summer_skirt.meta.toml"),
            Is.EqualTo(new[] { $"outline={outlineId}" })
        );

        // Check that the player sprite is tagged with its cosmetic and slot
        Assert.That(
            Tags(fileModifier, "animations/mock.mod/lryn_celine_summer_skirt/spr_lryn_celine_summer_skirt_waist.meta.toml"),
            Is.EqualTo(new[] { "outfit=lryn_celine_summer_skirt,waist" })
        );

        Assert.That(SpriteLinkJsonFiles.Where(fileModifier.Exists), Is.Empty);
    }
    
    [Test]
    public void ShouldIncludeLutIfAvailable()
    {
        var fileModifier = new MockFileModifier(new());

        var mod = GetSimpleMod();
        
        mod.SetFile(
            "momi/cosmetics/lryn_celine_cosmetic.toml", 
            """
            [lryn_celine_summer_skirt]
            name = "Celine's summer skirt"
            ui_slot = "skirt"
            ui_sub_category = "skirt"
            default_unlocked = true

            lut = "images/lut.png"
            ui_sprites = {
                ui = "images/ui.png",
                outline = "images/outline.png"
            }
            
            cosmetic_sprites = { waist = "images/skirt.png" }
            """
        );

        new MockInstaller().InstallMod(mod, fileModifier);

        Assert.That(fileModifier.Exists("animations/mock.mod/lryn_celine_summer_skirt/spr_lryn_celine_summer_skirt_lut.meta.toml"), Is.True);
        Assert.That(
            fileModifier.GetFile("animations/mock.mod/lryn_celine_summer_skirt/spr_lryn_celine_summer_skirt_lut.meta.toml"),
            new ContainsTomlConstraint(FixtureHandler.ReadAllText("OutfitMod/cosmetic_output/lut.meta.toml"))
        );
        
        Assert.That(fileModifier.Exists("shapes/mock.mod/lryn_celine_summer_skirt/poly_lryn_celine_summer_skirt_lut.meta.toml"), Is.True);
        Assert.That(
            fileModifier.GetFile("shapes/mock.mod/lryn_celine_summer_skirt/poly_lryn_celine_summer_skirt_lut.meta.toml"),
            new ContainsTomlConstraint(FixtureHandler.ReadAllText("OutfitMod/cosmetic_output/lut.poly.toml"))
        );
    }

    [Test]
    public void ShouldRequireALutSpriteIfNoFile()
    {
        
    }
    
    [Test]
    public void ShouldNotIncludeLutIfMissing()
    {
        var fileModifier = new MockFileModifier(new ());

        var mod = GetSimpleMod();
        mod.SetFile(
            "momi/cosmetics/lryn_celine_cosmetic.toml", 
            """
            [lryn_celine_summer_skirt]
            name = "Celine's summer skirt"
            ui_slot = "skirt"
            ui_sub_category = "skirt"
            default_unlocked = true

            ui_sprites = {
                ui = "images/ui.png",
                outline = "images/outline.png"
            }
            
            cosmetic_sprites = { waist = "images/skirt.png" }
            """
        );
        
        new MockInstaller().InstallMod(mod, fileModifier);
        
        Assert.That(fileModifier.Exists("animations/Player/Skirts/spr_player_lryn_celine_summer_skirt_lut.meta.toml"), Is.False);
        Assert.That(fileModifier.Exists("shapes/Player/Skirts/poly_player_lryn_celine_summer_skirt_lut.meta.toml"), Is.False);
    }

    [Test]
    public void ShouldAllowPassingInDefaultUnlocked()
    {
        var fileModifier = new MockFileModifier(new ());
        
        var mod = GetSimpleMod();
        mod.SetFile(
            "momi/cosmetics/lryn_celine_cosmetic.toml", 
            """
            [lryn_celine_summer_skirt]
            name = "Celine's summer skirt"
            ui_slot = "bottom"
            ui_sub_category = "skirt"
            default_unlocked = true

            lut = "images/lut.png"
            ui_sprites = {
                ui = "images/ui.png",
                outline = "images/outline.png"
            }
            
            cosmetic_sprites = { waist = "images/skirt.png" }
            """
        );
        
        new MockInstaller().InstallMod(mod, fileModifier);
        
        Assert.That(
            fileModifier.GetFile("fiddle/player_assets.toml"),
            new ContainsTomlConstraint(new TomlTable
            {
                {
                    "lryn_celine_summer_skirt", new TomlTable
                    {
                        { "default_unlocked", true }
                    }
                }
            })
        );
    }

    [Test]
    public void ShouldNotWriteMissingDefaultUnlocked()
    {
        var fileModifier = new MockFileModifier(new ());
        
        var mod = GetSimpleMod();
        mod.SetFile(
            "momi/cosmetics/lryn_celine_cosmetic.toml", 
            """
            [lryn_celine_summer_skirt]
            name = "Celine's summer skirt"
            ui_slot = "bottom"
            ui_sub_category = "skirt"

            lut = "images/lut.png"
            ui_sprites = {
                ui = "images/ui.png",
                outline = "images/outline.png"
            }
            
            cosmetic_sprites = { waist = "images/skirt.png" }
            """
        );
        
        new MockInstaller().InstallMod(mod, fileModifier);

        var toml = TomlSerializer.Deserialize<TomlTable>(fileModifier.GetFile("fiddle/player_assets.toml"))!;
        var asset = toml["lryn_celine_summer_skirt"] as TomlTable;
        
        Assert.That(asset?.ContainsKey("default_unlocked"), Is.False);
    }
    
    [Test]
    public void ShouldAllowPassingInPriceOverride()
    {
        var fileModifier = new MockFileModifier(new ());
        
        var mod = GetSimpleMod();
        mod.SetFile(
            "momi/cosmetics/lryn_celine_cosmetic.toml", 
            """
            [lryn_celine_summer_skirt]
            name = "Celine's summer skirt"
            ui_slot = "bottom"
            ui_sub_category = "skirt"
            default_unlocked = true
            price_override = 10

            lut = "images/lut.png"
            ui_sprites = {
                ui = "images/ui.png",
                outline = "images/outline.png"
            }
            
            cosmetic_sprites = { waist = "images/skirt.png" }
            """
        );
        
        new MockInstaller().InstallMod(mod, fileModifier);
        
        Assert.That(
            fileModifier.GetFile("fiddle/player_assets.toml"),
            new ContainsTomlConstraint(new TomlTable
            {
                {
                    "lryn_celine_summer_skirt", new TomlTable
                    {
                        { "price_override", (long) 10 }
                    }
                }
            })
        );
    }

    [Test]
    public void ShouldNotWriteMissingPriceOverride()
    {
        var fileModifier = new MockFileModifier(new ());
        
        var mod = GetSimpleMod();
        mod.SetFile(
            "momi/cosmetics/lryn_celine_cosmetic.toml", 
            """
            [lryn_celine_summer_skirt]
            name = "Celine's summer skirt"
            ui_slot = "bottom"
            ui_sub_category = "skirt"

            lut = "images/lut.png"
            ui_sprites = {
                ui = "images/ui.png",
                outline = "images/outline.png"
            }
            
            cosmetic_sprites = { waist = "images/skirt.png" }
            """
        );
        
        new MockInstaller().InstallMod(mod, fileModifier);

        var toml = TomlSerializer.Deserialize<TomlTable>(fileModifier.GetFile("fiddle/player_assets.toml"))!;
        var asset = toml["lryn_celine_summer_skirt"] as TomlTable;
        
        Assert.That(asset?.ContainsKey("price_override"), Is.False);
    }

    [Test]
    public void ShouldHandleComplexIcons()
    {
        var fileModifier = new MockFileModifier(new ());
        var mod = GetSimpleMod();
        mod.SetFile(
            "momi/cosmetics/lryn_celine_cosmetic.toml",
            """
            [lryn_celine_summer_skirt]
            name = "Celine's summer skirt"
            ui_slot = "bottom"
            ui_sub_category = "skirt"

            lut = "images/lut.png"
            ui_sprites = {
                asset = "images/ui.png",
                body = "images/ui.png",
                merged = "images/ui.png",
                merged_outline = "images/outline.png"
            }
            
            cosmetic_sprites = { waist = "images/skirt.png" }
            """
        );
        
        new MockInstaller().InstallMod(mod, fileModifier);
        
        Assert.That(fileModifier.Exists("animations/mock.mod/lryn_celine_summer_skirt/spr_ui_item_wearable_lryn_celine_summer_skirt.meta.toml"), Is.False);
        Assert.That(fileModifier.Exists("shapes/mock.mod/lryn_celine_summer_skirt/poly_ui_item_wearable_lryn_celine_summer_skirt.meta.toml"), Is.False);
        
        Assert.That(fileModifier.Exists("animations/mock.mod/lryn_celine_summer_skirt/spr_lryn_celine_summer_skirt_outline.meta.toml"), Is.False);
        Assert.That(fileModifier.Exists("shapes/mock.mod/lryn_celine_summer_skirt/poly_lryn_celine_summer_skirt_outline.meta.toml"), Is.False);
        
        Assert.That(
            fileModifier.GetFile("animations/mock.mod/lryn_celine_summer_skirt/spr_ui_item_wearable_lryn_celine_summer_skirt_asset.meta.toml"),
            new ContainsTomlConstraint(FixtureHandler.ReadAllText("OutfitMod/cosmetic_output/ui.meta.toml"))
        );
        Assert.That(
            fileModifier.GetFile("shapes/mock.mod/lryn_celine_summer_skirt/poly_ui_item_wearable_lryn_celine_summer_skirt_asset.meta.toml"),
            new ContainsTomlConstraint(FixtureHandler.ReadAllText("OutfitMod/cosmetic_output/ui.poly.toml"))
        );
        
        Assert.That(
            fileModifier.GetFile("animations/mock.mod/lryn_celine_summer_skirt/spr_ui_item_wearable_lryn_celine_summer_skirt_body.meta.toml"),
            new ContainsTomlConstraint(FixtureHandler.ReadAllText("OutfitMod/cosmetic_output/ui.meta.toml"))
        );
        Assert.That(
            fileModifier.GetFile("shapes/mock.mod/lryn_celine_summer_skirt/poly_ui_item_wearable_lryn_celine_summer_skirt_body.meta.toml"),
            new ContainsTomlConstraint(FixtureHandler.ReadAllText("OutfitMod/cosmetic_output/ui.poly.toml"))
        );
        
        Assert.That(
            fileModifier.GetFile("animations/mock.mod/lryn_celine_summer_skirt/spr_ui_item_wearable_lryn_celine_summer_skirt_merged.meta.toml"),
            new ContainsTomlConstraint(FixtureHandler.ReadAllText("OutfitMod/cosmetic_output/ui.meta.toml"))
        );
        Assert.That(
            fileModifier.GetFile("shapes/mock.mod/lryn_celine_summer_skirt/poly_ui_item_wearable_lryn_celine_summer_skirt_merged.meta.toml"),
            new ContainsTomlConstraint(FixtureHandler.ReadAllText("OutfitMod/cosmetic_output/ui.poly.toml"))
        );
        
        Assert.That(
            fileModifier.GetFile("animations/mock.mod/lryn_celine_summer_skirt/spr_ui_item_wearable_lryn_celine_summer_skirt_merged_outline.meta.toml"),
            new ContainsTomlConstraint(FixtureHandler.ReadAllText("OutfitMod/cosmetic_output/ui.meta.toml"))
        );
        Assert.That(
            fileModifier.GetFile("shapes/mock.mod/lryn_celine_summer_skirt/poly_ui_item_wearable_lryn_celine_summer_skirt_merged_outline.meta.toml"),
            new ContainsTomlConstraint(FixtureHandler.ReadAllText("OutfitMod/cosmetic_output/ui.poly.toml"))
        );
        
        // Check that the merged icon is tagged with the merged outline's id
        var outlineId = MetaId(fileModifier, "animations/mock.mod/lryn_celine_summer_skirt/spr_ui_item_wearable_lryn_celine_summer_skirt_merged_outline.meta.toml");
        Assert.That(
            Tags(fileModifier, "animations/mock.mod/lryn_celine_summer_skirt/spr_ui_item_wearable_lryn_celine_summer_skirt_merged.meta.toml"),
            Is.EqualTo(new[] { $"outline={outlineId}" })
        );

        Assert.That(SpriteLinkJsonFiles.Where(fileModifier.Exists), Is.Empty);
    }

    // The game reads links between sprites from the tags on their meta files,
    // so an install writes none of these files.
    private static readonly string[] SpriteLinkJsonFiles =
    [
        "data_files/animation/outlines.json",
        "data_files/animation/shadow_manifest.json",
        "data_files/animation/player_asset_parts.json",
        "data_files/animation/player_tools.json",
    ];

    private static TomlTable ReadToml(MockFileModifier fileModifier, string path) =>
        TomlSerializer.Deserialize<TomlTable>(fileModifier.GetFile(path))!;

    private static string MetaId(MockFileModifier fileModifier, string path) =>
        (string)((TomlTable)ReadToml(fileModifier, path)["meta_properties"])["id"];

    private static string[] Tags(MockFileModifier fileModifier, string path) =>
        ReadToml(fileModifier, path)["asset_properties"] is TomlTable properties &&
        properties.TryGetValue("tags", out var tags) && tags is TomlArray array
            ? array.OfType<string>().ToArray()
            : [];
}