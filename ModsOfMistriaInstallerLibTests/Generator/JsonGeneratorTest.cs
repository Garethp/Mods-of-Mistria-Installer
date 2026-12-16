using Garethp.ModsOfMistriaInstallerLib.Generator;
using ModsOfMistriaInstallerLibTests.Fixtures;

namespace ModsOfMistriaInstallerLibTests.Generator;

// The JSON files a mod ships are merged into the archive, except the animation
// data files, which AnimationDataGenerator reads.
[TestFixture]
public class JsonGeneratorTest
{
    private static readonly string[] AnimationDataFiles =
    [
        "data_files/animation/outlines.json",
        "data_files/animation/shadow_manifest.json",
        "data_files/animation/player_asset_parts.json",
        "data_files/animation/player_tools.json",
    ];

    private static MockMod Mod(IEnumerable<string> paths) =>
        new(paths.ToDictionary(path => path, _ => (object)"""{ "spr_a": "spr_b" }"""));

    private static List<string> Merged(MockMod mod) =>
        new JsonGenerator().Generate(mod).Json.Select(item => item.FilePath).ToList();

    [Test]
    public void ShouldLeaveTheAnimationDataFilesOutAndKeepOtherJson()
    {
        var mod = Mod(AnimationDataFiles.Concat([
            "data_files/other.json",
            "data_files/animation/extra/outlines.json",
            "data_files/animation/outlines_extra.json",
        ]));

        Assert.That(Merged(mod), Is.EquivalentTo(new[]
        {
            "data_files/other.json",
            "data_files/animation/extra/outlines.json",
            "data_files/animation/outlines_extra.json",
        }));
    }

    [TestCase("Data_Files/Animation/Outlines.json")]
    [TestCase("data_files/animation/SHADOW_MANIFEST.json")]
    [TestCase("data_files\\animation\\player_asset_parts.json")]
    [TestCase("Data_Files\\Animation/Player_Tools.json")]
    public void ShouldLeaveAnAnimationDataFileOutWhateverTheCaseAndSlashes(string path)
    {
        var mod = Mod([path, "data_files/other.json"]);

        Assert.That(Merged(mod), Is.EqualTo(new[] { "data_files/other.json" }));
    }

    [Test]
    public void ShouldNotGenerateForAModWhoseOnlyJsonIsAnimationData()
    {
        var mod = Mod(AnimationDataFiles);

        Assert.That(new JsonGenerator().CanGenerate(mod), Is.False);
        Assert.That(Merged(mod), Is.Empty);
    }

    [Test]
    public void ShouldNotValidateAnAnimationDataFile()
    {
        var mod = new MockMod(new Dictionary<string, object>
        {
            ["data_files/animation/outlines.json"] = "{ not json",
            ["data_files/other.json"] = """{ "key": "value" }""",
        });

        Assert.That(new JsonGenerator().Validate(mod).Status, Is.EqualTo(ValidationStatus.Valid));
    }

    [Test]
    public void ShouldValidateOtherJson()
    {
        var mod = new MockMod(new Dictionary<string, object>
        {
            ["data_files/other.json"] = "{ not json",
        });

        var validation = new JsonGenerator().Validate(mod);
        Assert.That(validation.Errors, Has.Count.EqualTo(1));
        Assert.That(validation.Errors[0].FileName, Is.EqualTo("data_files/other.json"));
    }
}
