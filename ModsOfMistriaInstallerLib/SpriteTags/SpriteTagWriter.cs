using Garethp.ModsOfMistriaInstallerLib.Utils;
using Tomlyn;
using Tomlyn.Model;

namespace Garethp.ModsOfMistriaInstallerLib.SpriteTags;

// Records what a tag write did. A finding is a link that was not written, or a
// tag that silences a sprite's links, reported on the mod it concerns.
public sealed class SpriteTagReport
{
    public List<(string Owner, string Message)> Findings { get; } = [];

    // Counts the tags that are on the written metas now and were not before.
    public int TagsWritten { get; set; }

    public int SpritesWritten { get; set; }

    // Describes each outfit or tool tag taken off one sprite because a link
    // gave it to another.
    public List<string> Moves { get; } = [];
}

// Writes sprite links as tags on the source sprites' meta files. It runs once,
// after every mod has placed its sprites, because a link may point at a
// sprite another mod adds and every target's id has to be in the archive.
//
// A link that cannot be written is skipped with a finding on its mod, and
// the install goes on. The game ignores a link it cannot use, but a tag it
// cannot read costs the sprite every link it carries, so no unchecked tag is
// written.
//
// An outfit slot or a tool frame belongs to one sprite. When two sprites carry
// the same outfit or tool tag the game silently keeps the one with the
// smaller id, which for a mod sprite's generated id is chance. So writing such
// a tag takes it off every other sprite that carries it, and the link written
// last wins.
public sealed class SpriteTagWriter(IFileModifier files)
{
    private const string MetaSuffix = ".meta.toml";
    private const string AnimationsRoot = "animations/";

    public SpriteTagReport Write(IReadOnlyList<SpriteLinkEntry> entries)
    {
        var report = new SpriteTagReport();
        if (entries.Count == 0) return report;

        var (index, spritePaths) = IndexSpriteMetas();
        var loaded = new Dictionary<string, LoadedMeta>(StringComparer.Ordinal);
        var edits = new Dictionary<string, SpriteEdit>(StringComparer.Ordinal);
        var editOrder = new List<string>();
        Dictionary<string, HashSet<string>>? holders = null;
        var keyOwners = new Dictionary<string, string>(StringComparer.Ordinal);

        SpriteEdit EditFor(string path, TomlTable meta)
        {
            if (edits.TryGetValue(path, out var existing)) return existing;
            var created = new SpriteEdit(meta);
            edits[path] = created;
            editOrder.Add(path);
            return created;
        }

        foreach (var (owner, link) in entries)
        {
            if (SpriteTagNames.Problem(link) is { } problem)
            {
                report.Findings.Add((owner, $"skipped the {link}: {problem}"));
                continue;
            }

            var source = Resolve(index, loaded, link.Source);
            if (source.Problem is not null)
            {
                report.Findings.Add((owner, $"skipped the {link}: {source.Problem}"));
                continue;
            }

            string value;
            if (link.Kind is SpriteLinkKind.Outline or SpriteLinkKind.Shadow)
            {
                var targetName = link.Parts[0];
                var target = Resolve(index, loaded, targetName);
                if (target.Problem is not null)
                {
                    report.Findings.Add((owner, $"skipped the {link}: {target.Problem}"));
                    continue;
                }

                if (target.Path == source.Path)
                {
                    report.Findings.Add((owner, $"skipped the {link}: it links the sprite to itself"));
                    continue;
                }

                if (IdOf(target.Meta!) is not { } id)
                {
                    report.Findings.Add((owner, $"skipped the {link}: the meta of '{targetName}' at "
                                                + $"'{target.Path}' has no id"));
                    continue;
                }

                value = id;
            }
            else
            {
                value = string.Join(',', link.Parts);
            }

            var tag = $"{link.KindName}={value}";
            var edit = EditFor(source.Path!, source.Meta!);
            edit.Owners.Add(owner);
            SpriteTagMerge.Add(edit.Tags, tag);

            if (link.Kind is not (SpriteLinkKind.Outfit or SpriteLinkKind.Tool)) continue;

            holders ??= IndexKeyHolders(spritePaths);
            if (!holders.TryGetValue(tag, out var carriers))
                holders[tag] = carriers = new HashSet<string>(StringComparer.Ordinal);

            foreach (var other in carriers.Where(path => path != source.Path).ToList())
            {
                carriers.Remove(other);
                var otherMeta = Load(loaded, other, other);
                if (otherMeta.Meta is null)
                {
                    report.Findings.Add((owner, $"the sprite at '{other}' also carries '{tag}' and could not be "
                                                + $"changed ({otherMeta.Problem}), so two sprites carry it and the "
                                                + "game keeps the one with the smaller id"));
                    continue;
                }

                var otherEdit = EditFor(other, otherMeta.Meta);
                if (!otherEdit.Tags.Remove(tag)) continue;

                report.Moves.Add(otherEdit.HeldAtStart(tag)
                    ? $"'{tag}' moved from '{other}' to '{source.Path}' for mod '{owner}'"
                    : $"'{tag}' goes to '{source.Path}' for mod '{owner}', in place of '{other}' "
                      + $"for mod '{keyOwners.GetValueOrDefault(tag, "?")}'");
            }

            carriers.Add(source.Path!);
            keyOwners[tag] = owner;
        }

        foreach (var path in editOrder)
        {
            var edit = edits[path];

            // A tag the mod's own meta brought along is not MOMI's to remove,
            // but it silences every link on the sprite, so its owners hear of it.
            foreach (var tag in edit.Tags)
            {
                if (SpriteTagNames.TagProblem(tag) is not { } problem) continue;
                foreach (var owner in edit.Owners)
                    report.Findings.Add((owner,
                        $"the sprite at '{path}' carries the tag '{tag}', which the game refuses "
                        + $"({problem}), and while it is there the game ignores every link on that sprite"));
            }

            if (!edit.Changed) continue;

            report.TagsWritten += edit.NewTagCount;
            report.SpritesWritten++;
            edit.Commit();
            files.Write(path, TomlSerializer.Serialize(edit.Meta));
        }

        return report;
    }

    // Maps each sprite name to its meta file. A name found in several places
    // resolves to the one under animations/, which is where the game looks a
    // sprite up by name, and otherwise to the first path in order.
    private (Dictionary<string, string> Index, List<string> SpritePaths) IndexSpriteMetas()
    {
        var index = new Dictionary<string, string>(StringComparer.OrdinalIgnoreCase);
        var paths = files.FindFiles("", MetaSuffix)
            .Where(path => path.EndsWith(MetaSuffix, StringComparison.OrdinalIgnoreCase))
            .OrderBy(path => path.StartsWith(AnimationsRoot, StringComparison.Ordinal) ? 0 : 1)
            .ThenBy(path => path, StringComparer.Ordinal)
            .ToList();

        var spritePaths = new List<string>();
        foreach (var path in paths)
        {
            var slash = path.LastIndexOf('/');
            var name = path[(slash + 1)..^MetaSuffix.Length];
            index.TryAdd(name, path);
            if (name.StartsWith("spr_", StringComparison.OrdinalIgnoreCase)) spritePaths.Add(path);
        }

        return (index, spritePaths);
    }

    // Maps each outfit and tool tag in the archive to the sprite metas that
    // carry it. It reads every sprite meta once, and only when a link of
    // either kind is being written.
    private Dictionary<string, HashSet<string>> IndexKeyHolders(List<string> spritePaths)
    {
        var holders = new Dictionary<string, HashSet<string>>(StringComparer.Ordinal);
        foreach (var path in spritePaths)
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

            if (!text.Contains("outfit=", StringComparison.Ordinal) &&
                !text.Contains("tool=", StringComparison.Ordinal)) continue;

            foreach (System.Text.RegularExpressions.Match match in KeyTag.Matches(text))
            {
                var tag = match.Groups[2].Value;
                if (!holders.TryGetValue(tag, out var carriers))
                    holders[tag] = carriers = new HashSet<string>(StringComparer.Ordinal);
                carriers.Add(path);
            }
        }

        return holders;
    }

    // Matches an outfit or tool tag in either TOML string quote.
    private static readonly System.Text.RegularExpressions.Regex KeyTag =
        new("([\"'])((?:outfit|tool)=[^\"']*)\\1", System.Text.RegularExpressions.RegexOptions.Compiled);

    // Finds a sprite's meta by name.
    private LoadedMeta Resolve(Dictionary<string, string> index, Dictionary<string, LoadedMeta> loaded,
        string sprite)
    {
        return index.TryGetValue(sprite, out var path)
            ? Load(loaded, path, sprite)
            : new LoadedMeta(null, null, $"no sprite '{sprite}' is in the archive");
    }

    // Reads a meta once, so a sprite that is both a source and a target is
    // read in one state. A meta that names no asset kind is taken as an
    // animation, because a mod's own meta may leave the kind out and the
    // sprite installs all the same.
    private LoadedMeta Load(Dictionary<string, LoadedMeta> loaded, string path, string sprite)
    {
        if (loaded.TryGetValue(path, out var cached)) return cached;

        LoadedMeta result;
        try
        {
            var meta = TomlSerializer.Deserialize<TomlTable>(files.Read(path))
                       ?? throw new InvalidDataException("the meta is empty");
            var kind = meta.TryGetValue("meta_properties", out var props) && props is TomlTable properties &&
                       properties.TryGetValue("asset_kind", out var value)
                ? value as string ?? value?.ToString()
                : null;

            result = kind is null or "Animation"
                ? new LoadedMeta(path, meta, null)
                : new LoadedMeta(path, null, $"the meta of '{sprite}' at '{path}' is a {kind} asset, not an animation");
        }
        catch (Exception exception)
        {
            result = new LoadedMeta(path, null, $"the meta of '{sprite}' at '{path}' does not parse "
                                                + $"({exception.Message.Split('\n')[0].Trim()})");
        }

        loaded[path] = result;
        return result;
    }

    private static string? IdOf(TomlTable meta) =>
        meta.TryGetValue("meta_properties", out var props) && props is TomlTable properties &&
        properties.TryGetValue("id", out var id) && id is string text && text.Length > 0
            ? text
            : null;

    // A sprite's meta as read, or the reason it cannot carry or be the target
    // of a link.
    private sealed record LoadedMeta(string? Path, TomlTable? Meta, string? Problem);

    private sealed class SpriteEdit
    {
        private readonly HashSet<string> _original;

        // Entries of the tags array that are not strings. The game's tags are
        // strings, but a rewrite keeps whatever else a mod put there.
        private readonly List<object> _otherEntries = [];

        public TomlTable Meta { get; }

        public List<string> Tags { get; }

        public HashSet<string> Owners { get; } = new(StringComparer.Ordinal);

        public SpriteEdit(TomlTable meta)
        {
            Meta = meta;
            Tags = [];

            var existing = AssetProperties(meta).TryGetValue("tags", out var value) ? value : null;
            if (existing is TomlArray array)
            {
                foreach (var entry in array)
                {
                    if (entry is string tag) Tags.Add(tag);
                    else if (entry is not null) _otherEntries.Add(entry);
                }
            }
            else if (existing is string single)
            {
                Tags.Add(single);
            }

            _original = new HashSet<string>(Tags, StringComparer.Ordinal);
        }

        // A merge can replace an outline and later put the first one back, so
        // the meta is rewritten only when its tags differ from what it held.
        public bool Changed => !_original.SetEquals(Tags);

        public int NewTagCount => Tags.Count(tag => !_original.Contains(tag));

        public bool HeldAtStart(string tag) => _original.Contains(tag);

        public void Commit()
        {
            var array = new TomlArray();
            foreach (var tag in Tags) array.Add(tag);
            foreach (var entry in _otherEntries) array.Add(entry);
            AssetProperties(Meta)["tags"] = array;
        }

        private static TomlTable AssetProperties(TomlTable meta)
        {
            if (meta.TryGetValue("asset_properties", out var value) && value is TomlTable table) return table;

            table = new TomlTable();
            meta["asset_properties"] = table;
            return table;
        }
    }
}
