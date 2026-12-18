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

    // A mod's folders mirror the archive's, so its path is the archive path.
    protected string DestinationPath(string relPath) =>
        relPath.Replace('/', Path.DirectorySeparatorChar);
}
