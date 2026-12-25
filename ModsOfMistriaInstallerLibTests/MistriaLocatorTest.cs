using Garethp.ModsOfMistriaInstallerLib;

namespace ModsOfMistriaInstallerLibTests;

[TestFixture]
public class MistriaLocatorTest
{
    private string _root = "";

    [SetUp]
    public void CreateRoot()
    {
        _root = Path.Combine(Path.GetTempPath(), "momi_locator_" + Path.GetRandomFileName());
        Directory.CreateDirectory(_root);
        Environment.SetEnvironmentVariable("MOMI_GAME_CONFIG_DIR", null);
    }

    [TearDown]
    public void RemoveRoot()
    {
        Directory.Delete(_root, true);
    }

    [Test]
    public void ShouldResolveAMacGameFolderToTheBundleResources()
    {
        var resources = CreateGame(Path.Combine(_root, "Fields of Mistria.app", "Contents", "Resources"));

        Assert.That(MistriaLocator.ResolveGameLocation(_root), Is.EqualTo(resources));
        Assert.That(MistriaLocator.ResolveGameLocation(Path.Combine(_root, "Fields of Mistria.app")),
            Is.EqualTo(resources));
    }

    [Test]
    public void ShouldResolveAFlatGameFolderToItself()
    {
        CreateGame(_root);

        Assert.That(MistriaLocator.ResolveGameLocation(_root), Is.EqualTo(_root));
    }

    [Test]
    public void ShouldNotResolveAFolderWithoutTheGame()
    {
        Assert.That(MistriaLocator.ResolveGameLocation(_root), Is.Null);
    }

    [Test]
    public void ShouldFindTheModsFolderBesideAFlatInstall()
    {
        CreateGame(_root);
        var mods = Directory.CreateDirectory(Path.Combine(_root, "mods")).FullName;

        Assert.That(MistriaLocator.GetModsLocation(_root), Is.EqualTo(mods));
    }

    [Test]
    public void ShouldNotFindAModsFolderInsideAnAppBundle()
    {
        var resources = CreateGame(Path.Combine(_root, "Fields of Mistria.app", "Contents", "Resources"));
        var mods = Directory.CreateDirectory(Path.Combine(resources, "mods")).FullName;

        Assert.That(MistriaLocator.GetModsLocation(resources), Is.Not.EqualTo(mods));
    }

    // Steam writes a Windows path with every backslash doubled
    [Test]
    public void ShouldReadEverySteamLibraryFolder()
    {
        File.WriteAllText(Path.Combine(_root, "libraryfolders.vdf"), """
            "libraryfolders"
            {
            	"0"
            	{
            		"path"		"C:\\Program Files (x86)\\Steam"
            		"apps"
            		{
            			"2142790"		"616244127"
            		}
            	}
            	"1"
            	{
            		"path"		"/Volumes/Games/SteamLibrary"
            	}
            }
            """);

        Assert.That(MistriaLocator.GetSteamLibraries(_root), Is.EqualTo(new[]
        {
            Path.Combine(@"C:\Program Files (x86)\Steam", "steamapps"),
            Path.Combine("/Volumes/Games/SteamLibrary", "steamapps")
        }));
    }

    [Test]
    public void ShouldReadNoLibrariesWithoutTheLibraryFile()
    {
        Assert.That(MistriaLocator.GetSteamLibraries(_root), Is.Empty);
    }

    [Test]
    public void ShouldUseTheWinePrefixForSavesAndConfig()
    {
        var driveC = Path.Combine(_root, "Bottles", "Steam", "drive_c");
        var game = CreateGame(Path.Combine(driveC, "Program Files (x86)", "Steam", "steamapps", "common",
            "Fields of Mistria"));
        var config = Path.Combine(driveC, "users", "crossover", "AppData", "Local", "FieldsOfMistria");
        var saves = Directory.CreateDirectory(Path.Combine(config, "saves")).FullName;

        Assert.That(MistriaLocator.GetSavesLocation(game), Is.EqualTo(saves));
        Assert.That(MistriaLocator.GetGameConfigDirectories(game), Is.EqualTo(new[] { config }));
    }

    // A prefix the game has never run in has no config, and this machine's
    // own app data belongs to another install
    [Test]
    public void ShouldReportNoConfigForAWinePrefixTheGameNeverRanIn()
    {
        var game = CreateGame(Path.Combine(_root, "drive_c", "Fields of Mistria"));

        Assert.That(MistriaLocator.GetGameConfigDirectories(game), Is.Empty);
    }

    private static string CreateGame(string location)
    {
        Directory.CreateDirectory(location);
        File.WriteAllText(Path.Combine(location, "Maybe.toml"), "");
        return location;
    }
}
