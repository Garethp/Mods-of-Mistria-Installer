namespace Garethp.ModsOfMistriaInstallerLib.Seam;

// One abstraction over every pristine read: the backup archive, an arbitrary
// build zip for the seam check, and the in-memory trees the tests use. Entries are
// archive entry paths such as "gml/objects/Game.gml", the same form as the
// seam catalog's `file` values, so an entry path round-trips 1:1.
public interface IPristineSource
{
    bool Has(string entry);

    // Null when the entry is not in the pristine source: a missing entry is a
    // batched staging problem (a stale catalog against a new build), not an
    // exception at the read site.
    byte[]? Read(string entry);

    // The list holds every gml/**/*.gml entry in ordinal order. The
    // call-rewrite pass considers the whole engine tree, not just the files
    // anchored entries name.
    IReadOnlyList<string> GmlFiles();

    // Every asset identifier this source can enumerate, meaning sprite, room,
    // and object names. Null when the source carries no asset inventory, so the
    // asset checks stand down rather than guess.
    IReadOnlySet<string>? AssetNames();
}
