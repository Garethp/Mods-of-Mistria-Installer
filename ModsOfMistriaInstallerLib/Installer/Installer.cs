using Garethp.ModsOfMistriaInstallerLib.ModTypes;

namespace Garethp.ModsOfMistriaInstallerLib.Installer;

// Abstract base for all file-type-specific installers.
// Provides shared services: path resolution, dirty-tracking, and the shared
// filename→UID mapping that lets related files (spr_ + poly_) share IDs.
public abstract class Installer
{
    protected readonly Dictionary<string, string> FileNameUIDMapping;

    protected Installer(Dictionary<string, string> fileNameUIDMapping)
    {
        FileNameUIDMapping = fileNameUIDMapping;
    }

    public abstract void Install(
        IMod mod, 
        GeneratedInformation generatedInformation,
        Action<string, string> reportStatus
    );

    // The archive path of a file is the same as its path inside the mod, because
    // a mod's folders mirror the archive's. This returns that path with the
    // platform's directory separator.
    protected string DestinationPath(string relPath) =>
        relPath.Replace('/', Path.DirectorySeparatorChar);
}
