using System.IO.Compression;
using SixLabors.ImageSharp.Advanced;

namespace Garethp.ModsOfMistriaInstallerLib.Utils;

public class ZipFileModifier(ZipArchive archive) : IFileModifier
{
    private ZipArchive _archive = archive;
    private readonly bool _prefixed = ArchiveLayout.IsPrefixed(archive.Entries.Select(e => e.FullName));

    private string Entry(string file) => ArchiveLayout.ToEntry(file.Replace('\\', '/'), _prefixed);

    public bool Exists(string file)
    {
        var entry = Entry(file);
        return _archive.GetEntry(entry) != null || _archive.GetEntry($"{entry}/") != null;
    }

    public string[] FindFiles(string path, string pattern)
    {
        return _archive
                .Entries
                .Select(entry => ArchiveLayout.ToName(entry.FullName, _prefixed))
                .Where(name => 
                    name.StartsWith(path.Replace('\\', '/')) && name.Contains(pattern) && !name.EndsWith('/')
                )
                .ToArray()
            ;
    }

    public string Read(string file)
    {
        var stream = GetReadStream(file);
        using var reader = new StreamReader(stream);
        var contents = reader.ReadToEnd();
        
        reader.Close();

        return contents;
    }

    public Stream GetReadStream(string file)
    {
        var entry = _archive.GetEntry(Entry(file));
        if (entry == null)
            throw new FileNotFoundException(file);

        return entry.Open();
    }

    public void Write(string file, string contents)
    {
        var stream = GetWriteStream(file);
        stream.SetLength(contents.Length);
        using var writer = new StreamWriter(stream);
        writer.Write(contents);
        writer.Close();
    }

    public void Write(string file, byte[] contents)
    {
        // Update mode opens existing entries in place, so truncate first or a
        // shorter write keeps the old entry's tail
        using var stream = GetWriteStream(file);
        stream.SetLength(0);
        stream.Write(contents);
    }

    public Stream GetWriteStream(string file)
    {
        var name = Entry(file);
        var entry = _archive.GetEntry(name) ?? _archive.CreateEntry(name);
        
        var stream = entry.Open();
        return stream;
    }

    public bool ConditionalRestoreBackup(string file, Func<bool> condition)
    {
        return true;
    }

    public void Close()
    {
        _archive.Dispose();
    }
}