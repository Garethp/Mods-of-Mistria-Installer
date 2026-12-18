using System.Text.RegularExpressions;
using Garethp.ModsOfMistriaInstallerLib.Utils;

namespace Garethp.ModsOfMistriaInstallerLib.Installer;

// Maps each sprite id to the meta that holds it. The archive is read once, on
// first use, and metas written after that are recorded as they land.
public class SpriteMetaOwners(IFileModifier files)
{
    private const string MetaSuffix = ".meta.toml";
    private const string AnimationsRoot = "animations/";
    private const string ImagesRoot = "images/";

    private static readonly Regex IdLine =
        new(@"^[ \t]*id[ \t]*=[ \t]*""([^""]+)""", RegexOptions.Multiline | RegexOptions.Compiled);

    private Dictionary<string, string>? _byId;

    public string? OwnerOf(string id)
    {
        _byId ??= Load();
        return _byId.TryGetValue(id, out var path) ? path : null;
    }

    public void Record(string id, string path) => _byId?.TryAdd(id, Normalize(path));

    public static bool SamePath(string a, string b) =>
        string.Equals(Normalize(a), Normalize(b), StringComparison.OrdinalIgnoreCase);

    private static string Normalize(string path) => path.Replace('\\', '/');

    // An id held twice resolves to the meta under animations/, where the game
    // looks a sprite up by name.
    private Dictionary<string, string> Load()
    {
        var byId = new Dictionary<string, string>(StringComparer.Ordinal);
        var paths = files.FindFiles("", MetaSuffix)
            .Select(Normalize)
            .Where(path => path.EndsWith(MetaSuffix, StringComparison.OrdinalIgnoreCase) &&
                           (path.StartsWith(AnimationsRoot, StringComparison.Ordinal) ||
                            path.StartsWith(ImagesRoot, StringComparison.Ordinal)))
            .OrderBy(path => path.StartsWith(AnimationsRoot, StringComparison.Ordinal) ? 0 : 1)
            .ThenBy(path => path, StringComparer.Ordinal);

        foreach (var path in paths)
        {
            string text;
            try
            {
                text = files.Read(path);
            }
            catch (Exception)
            {
                continue;
            }

            var match = IdLine.Match(text);
            if (match.Success) byId.TryAdd(match.Groups[1].Value, path);
        }

        return byId;
    }
}
