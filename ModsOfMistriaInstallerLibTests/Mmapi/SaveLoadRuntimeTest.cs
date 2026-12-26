using ModsOfMistriaInstallerLibTests.TestUtils;

namespace ModsOfMistriaInstallerLibTests.Mmapi;

// The save load helpers in mmapi_save_load.gml, tested by running them. They
// decide what happens to the items and furniture a saved object carried when
// the load does not build that object. That covers which things land as lost
// items, where they land, and what stays behind. One more helper logs a load
// that threw.
//
// The engine fixes that call the helpers are edits to the engine's own load
// functions, and nothing here runs them. The seam check holds their anchors,
// the compile gate holds their syntax, and a load in the game is what shows
// their own tests and guards. The rules the fixes share live in the helpers,
// in framework code with no anchor to break, so these bodies are what holds
// those rules.
//
// Testable off-engine because _engine.gml stands in for the engine names the
// helpers late-bind, which are the inventory, the list, the grids, the object
// table and the log. The bodies assert what a player could find afterwards,
// which is a room's lost items and the slots an inventory keeps. What the
// game itself does with a lost item is the engine's, and no stand-in can show
// it.
[TestFixture]
public class SaveLoadRuntimeTest
{
    private static void AssertBodyPasses(string name)
    {
        // The engine stand-ins go first, ahead of the prelude, because the
        // bodies build their grids and inventories from them.
        var result = GmlProbe.RunWithFramework(
        [
            GmlProbe.Fixture(Path.Combine("save_load_runtime", "_engine.gml")),
            GmlProbe.Fixture("gml_prelude.gml"),
            GmlProbe.Fixture(Path.Combine("save_load_runtime", name)),
        ]);

        GmlProbe.AssertAllPass(result, name);
    }

    [Test]
    public void ShouldLandOneEntryForEachFilledSlot()
    {
        // Each filled slot of an inventory nothing holds lands as one lost
        // item entry at the center of the object's cell. Slots before the
        // given one stay in the inventory, an empty inventory lands nothing,
        // and a saved inventory the load never built lands as a built one
        // does. A saved slot the engine cannot read is logged and left out,
        // and the slots around it land.
        AssertBodyPasses("slots.gml");
    }

    [Test]
    public void ShouldLandWhatWasOnTopOfFurnitureInTheRoom()
    {
        // The grid on a piece of furniture has no lost items of its own, so
        // what was on top of it lands in the room, at the cell of the piece
        // on the floor, however many pieces are stacked. An entry saved at a
        // cell outside the room lands inside the room.
        AssertBodyPasses("floor.gml");
    }

    [Test]
    public void ShouldGiveUpEverythingASkippedEntryCarried()
    {
        // A skipped entry gives up its own inventory and the inventory of
        // everything saved inside it, at any depth, all at the skipped
        // entry's cell. An entry that stores nothing gives nothing, and a
        // caller with no inventories array is not loading a save.
        AssertBodyPasses("entry.gml");
    }

    [Test]
    public void ShouldLandSkippedFurnitureAsItsItem()
    {
        // A piece of furniture that will not be built lands as the item it
        // is placed from, with its infusion and its date photo. A piece with
        // no item gives none, and neither does a piece of a construction
        // site, a piece of a pair of house stairs, or an object that is not
        // furniture. An essence machine also gives back the stones for the
        // essence it held, one entry for each kind of stone.
        AssertBodyPasses("furniture.gml");
    }

    [Test]
    public void ShouldLandWhatWasOnTopOfFurnitureWithNoTabletop()
    {
        // A piece that was placed with no grid on top of it leaves what the
        // save holds on top of it unread. Each piece in that saved grid
        // lands as its item with what it stored, at any depth, at the cell
        // of the piece underneath. A piece with nothing saved on top of it
        // gives nothing.
        AssertBodyPasses("tabletop.gml");
    }

    [Test]
    public void ShouldLandWhatADroppedInteriorCarriedAtItsBuilding()
    {
        // The objects of a building interior the load left empty land where
        // the building that owned it was, as their items with what they
        // stored. An interior with no building, or with one in a location
        // that has no grid, lands in Town in the row below the Lost and
        // Found box. An interior that loaded and a slot with no file are
        // left alone.
        AssertBodyPasses("interiors.gml");
    }

    [Test]
    public void ShouldLandOnTheLostItemsARoomHolds()
    {
        // Parked entries join the lost items a room already has, a building
        // interior's entries land in the interior, a room with nothing parked
        // gains nothing, and landing twice adds nothing.
        AssertBodyPasses("landing.gml");
    }

    [Test]
    public void ShouldLogALoadThatThrewWithTheEnginesBacktrace()
    {
        // A load that threw is logged in one line, with the save's file name
        // and the whole text of the error. The text holds what was thrown and
        // the engine's backtrace, each frame on a line of its own, for a
        // thrown text and for an error of the engine's own.
        AssertBodyPasses("failure.gml");
    }
}
