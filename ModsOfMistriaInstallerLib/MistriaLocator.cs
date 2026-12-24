using System.Runtime.InteropServices;
using System.Text.RegularExpressions;
using Garethp.ModsOfMistriaInstallerLib.Lang;
using Garethp.ModsOfMistriaInstallerLib.ModTypes;
using Newtonsoft.Json.Linq;

namespace Garethp.ModsOfMistriaInstallerLib;

public class MistriaLocator
{
    public static string? GetMistriaLocation()
    {
        var steamLocations = GetSteamLocations();
        steamLocations
            .Select(location => Path.Combine(location, "common", "Fields of Mistria"))
            .ToList()
            .ForEach(location =>
            {
                Logger.Log(Resources.CoreLookingForMistriaAt, Path.Combine(location, "Maybe.toml"));
            });
        
        Logger.Log(Directory.GetCurrentDirectory());

        var mistriaLocation = steamLocations
            .Where(Path.Exists)
            .Select(location => ResolveGameLocation(Path.Combine(location, "common", "Fields of Mistria")))
            .FirstOrDefault(location => location is not null);
        
        if (mistriaLocation is null)
        {
            var currentDirectory = ResolveGameLocation(Directory.GetCurrentDirectory());
            if (currentDirectory is not null)
            {
                Logger.Log(Resources.CoreMistriaNotFoundFallback);
                return currentDirectory;
            }
            
            return mistriaLocation;
        }

        return Path.GetFullPath(mistriaLocation);
    }

    // The game location is the folder that holds Maybe.toml and assets.zip. A
    // native macOS install keeps both inside its app bundle, so a Steam game
    // folder or the bundle itself resolves to the bundle's Resources folder.
    public static string? ResolveGameLocation(string candidate)
    {
        string[] possibleLocations =
        [
            candidate,
            Path.Combine(candidate, "Fields of Mistria.app", "Contents", "Resources"),
            Path.Combine(candidate, "Contents", "Resources")
        ];

        return possibleLocations.FirstOrDefault(location => File.Exists(Path.Combine(location, "Maybe.toml")));
    }

    public static bool IsInsideAppBundle(string location) =>
        !string.IsNullOrEmpty(location) && Path.GetFullPath(location)
            .Split(Path.DirectorySeparatorChar, Path.AltDirectorySeparatorChar)
            .Any(part => part.EndsWith(".app", StringComparison.OrdinalIgnoreCase));
    
    // The game's writable save directory, for the reseed harvest. Windows
    // keeps it under the local app data root. Under Proton the same tree
    // lives inside the install's compatdata prefix, reachable relative to
    // the install location. Null when neither exists, which skips the harvest.
    public static string? GetSavesLocation(string? mistriaLocation)
    {
        var possibleLocations = new List<string>();

        // An install inside a Wine prefix saves inside that prefix. It goes
        // first, because the same machine can hold a native install too.
        if (mistriaLocation is not null)
        {
            possibleLocations.AddRange(GetWinePrefixConfigRoots(mistriaLocation)
                .Select(root => Path.Combine(root, "saves")));
        }

        possibleLocations.Add(Path.Combine(
            Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),
            "FieldsOfMistria", "saves"));

        if (mistriaLocation is not null)
        {
            possibleLocations.Add(Path.Combine(mistriaLocation, "..", "..", "compatdata", "2142790",
                "pfx", "drive_c", "users", "steamuser", "AppData", "Local", "FieldsOfMistria", "saves"));
        }

        return possibleLocations.FirstOrDefault(Directory.Exists);
    }

    // Under CrossOver or plain Wine the game folder sits inside the prefix's
    // drive_c, and the game writes to that prefix's own local app data.
    private static List<string> GetWinePrefixConfigRoots(string mistriaLocation)
    {
        var driveC = FindWineDriveC(mistriaLocation);
        if (driveC is null) return [];

        var users = Path.Combine(driveC, "users");
        if (!Directory.Exists(users)) return [];

        return Directory.GetDirectories(users)
            .Select(user => Path.Combine(user, "AppData", "Local", "FieldsOfMistria"))
            .Where(Directory.Exists)
            .ToList();
    }

    private static string? FindWineDriveC(string mistriaLocation)
    {
        var directory = new DirectoryInfo(Path.GetFullPath(mistriaLocation));
        while (directory is not null && directory.Name != "drive_c") directory = directory.Parent;

        return directory?.FullName;
    }

    public static string? GetModsLocation(string? mistriaLocation)
    {
        var possibleLocations = new List<string>();
        // A mods folder never goes inside the game's app bundle on macOS.
        if (mistriaLocation is not null && File.Exists(Path.Combine(mistriaLocation, "Maybe.toml")) &&
            !IsInsideAppBundle(mistriaLocation))
        {
            possibleLocations.Add(Path.Combine(mistriaLocation, "mods"));
            possibleLocations.Add(Path.Combine(mistriaLocation, "Mods"));
        }
        
        possibleLocations.Add(Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.UserProfile), "mistria-mods"));
        possibleLocations.Add(Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.UserProfile), "Mistria-Mods"));

        return possibleLocations
            .Where(location => Directory.Exists(location))
            .Where(location => !RuntimeInformation.IsOSPlatform(OSPlatform.Linux) || !new FileInfo(location).Attributes.HasFlag(FileAttributes.ReparsePoint))
            .Select(location => Path.GetFullPath(location))
            .FirstOrDefault();
    }

    /// <summary>
    /// Returns every FieldsOfMistria AppData directory that contains a saves folder
    /// (e.g. %LOCALAPPDATA%\FieldsOfMistria\beta\). Falls back to the root directory
    /// if no branch subdirectory is found.
    /// </summary>
    public static IEnumerable<string> GetGameConfigDirectories(string? mistriaLocation = null)
    {
        // The MOMI_GAME_CONFIG_DIR override when set, otherwise the AppData scan.
        // Tests point it at a temp dir to keep writes off a real install.
        var overrideDir = Environment.GetEnvironmentVariable("MOMI_GAME_CONFIG_DIR");
        if (!string.IsNullOrEmpty(overrideDir))
        {
            yield return overrideDir;
            yield break;
        }

        var roots = new List<string>
        {
            Path.Combine(
                Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),
                "FieldsOfMistria")
        };

        // An install inside a Wine prefix reads its config from that prefix,
        // never from this machine's own app data.
        if (mistriaLocation is not null && FindWineDriveC(mistriaLocation) is not null)
        {
            roots = GetWinePrefixConfigRoots(mistriaLocation);
        }

        foreach (var root in roots.Where(Directory.Exists))
        {
            var withSaves = Directory.GetDirectories(root)
                .Where(d => Directory.Exists(Path.Combine(d, "saves")))
                .ToList();

            if (withSaves.Count > 0)
            {
                foreach (var d in withSaves) yield return d;
            }
            else if (Directory.Exists(Path.Combine(root, "saves")))
            {
                yield return root;
            }
        }
    }

    public static string? GetWineLocation()
    {
        var steamLocations = GetSteamLocations().Where(Directory.Exists).ToList();

        List<string> protonLocations = [];
        
        steamLocations.ForEach(location =>
        {
            var common = Path.Combine(location, "common");
            if (!Directory.Exists(common)) return;

            var children = Directory
                .GetDirectories(common)
                .Where(Directory.Exists)
                .Where(it => Path.GetFileName(it).Contains("Proton"))
                .Where(it => File.Exists(Path.Combine(it, "files/bin/wine64")))
                .Select(it => Path.Combine(it, "files/bin/wine64"))
                .ToList();

            protonLocations.AddRange(children);
        });

        return protonLocations.FirstOrDefault(); 
    }
    
    private static IEnumerable<string> GetSteamLocations()
    {
        var userProfile = Environment.GetFolderPath(Environment.SpecialFolder.UserProfile);

        // The native macOS Steam library comes before the CrossOver bottles, so
        // a Mac that holds both installs resolves to the native one.
        var locations = new List<string>
        {
            @"C:\Program Files (x86)\Steam\steamapps\",
            @"C:\Program Files\Steam\steamapps\",
            $"{userProfile}/steam/steam/steamapps/",
            $"{userProfile}/snap/steam/common/.local/share/Steam/steamapps/",
            $"{userProfile}/.local/share/Steam/steamapps/",
            $"{userProfile}/.steam/debian-installation/steamapps/",
            $"{userProfile}/Library/Application Support/Steam/steamapps/"
        };

        var bottles = Path.Combine(userProfile, "Library", "Application Support", "CrossOver", "Bottles");
        if (Directory.Exists(bottles))
        {
            locations.AddRange(Directory.GetDirectories(bottles).Select(bottle =>
                Path.Combine(bottle, "drive_c", "Program Files (x86)", "Steam", "steamapps")));
        }

        var drivePotentialLocations = new List<string>
        {
            "SteamLibrary/steamapps/",
            "Steam/steamapps/",
            "Program Files/Steam/steamapps/",
            "Program Files (x86)/Steam/steamapps/",
            "Program Files/SteamLibrary/steamapps/",
            "Program Files (x86)/SteamLibrary/steamapps/"
        };
        
        DriveInfo.GetDrives().ToList().ForEach(drive =>
        {
            locations.AddRange(drivePotentialLocations.Select(location => Path.GetFullPath($@"{drive.RootDirectory.FullName}/{location}")));
        });
        
        return locations
            .SelectMany(location => GetSteamLibraries(location).Prepend(location))
            .DistinctBy(location => Path.TrimEndingDirectorySeparator(Path.GetFullPath(location)))
            .ToList();
    }

    // Steam lists every library folder it knows in the libraryfolders.vdf
    // beside its own steamapps folder. That reaches a library on another drive
    // or under a folder name the guesses above do not cover.
    public static List<string> GetSteamLibraries(string steamApps)
    {
        var libraryFile = Path.Combine(steamApps, "libraryfolders.vdf");
        if (!File.Exists(libraryFile)) return [];

        try
        {
            return Regex.Matches(File.ReadAllText(libraryFile), "\"path\"\\s+\"([^\"]+)\"")
                .Select(match => Path.Combine(match.Groups[1].Value.Replace(@"\\", @"\"), "steamapps"))
                .ToList();
        }
        catch (IOException)
        {
            return [];
        }
    }

    public static List<IMod> GetMods(string mistriaLocation, string modsLocation)
    {
        IEnumerable<IMod> folderMods = Directory
            .GetDirectories(modsLocation)
            .Where(folder => FolderMod.GetModLocation(folder) is not null)
            .Select(location =>
            {
                try
                {
                    return FolderMod.FromManifest(Path.Combine(FolderMod.GetModLocation(location)!));
                }
                catch (Exception e)
                {
                    Logger.Log(e.Message);
                    return null;
                }
            })
            .Where(mod => mod is not null)!;

        IEnumerable<IMod> zipMods = Directory.GetFiles(modsLocation, "*.zip")
            .Select(manifestFile =>
            {
                try
                {
                    return ZipMod.FromZipFile(manifestFile);
                }
                catch (Exception e)
                {
                    Logger.Log(e.Message);
                    return null;
                }
            })
            .Where(zipMod => zipMod is not null)!;

        IEnumerable<IMod> rarMods = Directory.GetFiles(modsLocation, "*.rar")
            .Select(manifestFile =>
            {
                try
                {
                    return RarMod.FromRarFile(manifestFile);
                }
                catch (Exception e)
                {
                    Logger.Log(e.Message);
                    return null;
                }
            })
            .Where(mod => mod is not null)!;

        var mods = new List<IMod>();
        mods.AddRange(folderMods);
        mods.AddRange(zipMods);
        mods.AddRange(rarMods);

        mods = mods.OrderBy(mod => mod.GetName()).ToList();
        
        mods.ForEach(mod => mod.Validate());
        
        try
        {
            var installedMods = new List<string>();

            // I might just be dum but I don't think we have a checksums.json anymore.
        }
        catch (Exception e)
        {
            // Ignored
        }

        return mods;
    }
}