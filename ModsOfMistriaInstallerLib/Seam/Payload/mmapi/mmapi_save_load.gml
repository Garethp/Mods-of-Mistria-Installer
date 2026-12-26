// MMAPI - A GML modding framework for Fields of Mistria
// Copyright (C) 2026 Anna Nomoly
//
// This file is part of MMAPI, distributed with the Mods of Mistria Installer.
// Licensed under the GNU General Public License v3.0 or later, WITH
// ADDITIONAL TERMS under GPLv3 section 7 (attribution preservation, no
// misrepresentation of origin, no trademark grant).
//
// See the LICENSE file in this directory for those additional terms.
// See LICENCE.txt at the repository root for the full GPL text.
//
// SPDX-License-Identifier: GPL-3.0-or-later

// mmapi_save_load.gml. Helpers the save load engine fixes call.
//
// Grid.load turns every saved inventory into a live Inventory, and
// load_objects then hands each one to the node whose saved entry names it. An
// entry that never becomes a node leaves its inventory held by nothing, and so
// does a node that no longer takes one. The saver writes only the inventories
// of placed nodes, so the next save forgets what such an inventory held. An
// entry that never becomes a node also takes the furniture on top of it,
// because that furniture is saved inside the entry and loaded through the
// node. A node that is placed with no grid on top of it leaves that furniture
// unread in the same way.
//
// The engine already has a rule for each loss. erase_object_node pushes one
// entry for each filled slot of a storage node onto the lost_items of the
// node's grid, at the node's position. poof_furniture_to_items turns a piece
// of furniture that loses the floor under it into the item it is placed from,
// in the same list, and gives back the essence a machine holds. The helpers
// here apply both rules during a load.
//
// load_game assigns a grid's lost_items from the save after the grid has
// loaded, so an entry pushed during the grid load would be replaced. The
// helpers therefore park their entries on the grid in the field
// __mmapi_parked_stacks, and the save_load_retention_spill engine fix calls
// __mmapi_save_spill_parked_stacks once the saved lists are in place. A Grid
// is saved through a fixed list of fields, so the parked field never reaches a
// save. A node is saved by reflection over its fields, so nothing here writes
// to a node.
//
// A building interior whose room is unknown is never loaded at all, so
// everything in it is in the same position as a skipped entry. Its room is
// gone with it, and __mmapi_save_park_dropped_interior parks what it carried
// where its building was.
//
// Some of what the helpers read was never read by the load before. That is
// the furniture saved on top of a skipped entry, and the file of a dropped
// interior. The engine's item reader throws on a name it does not know, and a
// throw inside load_game returns the save to the title. A saved slot is
// therefore read on its own inside a try, so a slot that cannot be read is
// logged and dropped and the load goes on.

// Park one stack as a lost item entry. cell_x and cell_y are a cell of grid.
// The grid on a piece of furniture has no floor and no saved lost_items, so an
// entry from one moves up to the grid of the room, and takes the top left cell
// of the furniture on the room's floor. The entry sits at the center of the
// cell. A cell outside the room would leave the entry out of reach, so its
// position is moved to 16 pixels inside the room's edge, which is what
// mist_give_items_after_scene does with a drop position that is off the grid.
function __mmapi_save_park_stack(grid, cell_x, cell_y, stack) {
    var room_grid = grid;
    var floor_x = cell_x;
    var floor_y = cell_y;
    while (room_grid.parent_node != undefined) {
        floor_x = room_grid.parent_node.top_left_x;
        floor_y = room_grid.parent_node.top_left_y;
        room_grid = room_grid.parent_node.parent_grid;
    }
    var room_x = floor_x * 8 + 4;
    var room_y = floor_y * 8 + 4;
    if (room_grid.try_node_index_for_cell(floor_x, floor_y) == undefined) {
        room_x = clamp(room_x, 16, room_grid.dims.x * 8 - 16);
        room_y = clamp(room_y, 16, room_grid.dims.y * 8 - 16);
    }
    if (room_grid[$ "__mmapi_parked_stacks"] == undefined) {
        room_grid.__mmapi_parked_stacks = [];
    }
    array_push(room_grid.__mmapi_parked_stacks, {
        x: room_x,
        y: room_y,
        items: stack,
    });
}

// Read one slot of a saved inventory the load never built, and hand back the
// stack it held. A slot the engine's reader throws on is logged and gives
// undefined.
function __mmapi_save_read_slot(saved_slot) {
    var stack = undefined;
    try {
        var inventory = Inventory(1);
        inventory.deserialize([saved_slot]);
        stack = inventory.slot(0).drain();
    } catch (err) {
        stack = undefined;
        warn("MMAPI: save carried an item stack that could not be read - dropped");
    }
    return stack;
}

// Park the filled slots of one inventory, from first_slot onward. inventory
// is a live Inventory, or the saved array of one the load never built.
// cell_x and cell_y are the saved top left cell, in grid's own cells, of the
// object the inventory belonged to. Returns the number of entries parked.
function __mmapi_save_park_slots(grid, cell_x, cell_y, inventory, first_slot) {
    if (is_nullish(inventory)) { return 0; }
    var saved = is_array(inventory);
    var slot_count = saved ? array_length(inventory) : inventory.size();
    var parked = 0;
    for (var i = first_slot; i < slot_count; i++) {
        var stack = saved ? __mmapi_save_read_slot(inventory[i]) : inventory.slot(i).drain();
        if (stack == undefined || stack.is_empty()) { continue; }
        __mmapi_save_park_stack(grid, cell_x, cell_y, stack);
        parked += 1;
    }
    return parked;
}

// Park what a saved piece of furniture gives back, as
// poof_furniture_to_items does for a placed one. saved is the furniture's
// saved entry. An object name that does not resolve has nothing to give, and
// neither does an object that is not furniture. An entry that carries a
// blueprint_id is part of a construction site and gives nothing, since the
// engine gives nothing when a blueprint is removed.
//
// The piece gives the item it is placed from, when an item places it. The
// item keeps the entry's infusion, and its date photo when the prototype is a
// date photo, as picking the furniture up would. A piece of a pair of house
// stairs gives no item. The engine returns one item for the whole pair when
// the half that still stands is picked up, so an item here would be a second
// one.
//
// An essence machine also gives back the stones for the essence it held,
// which essence_get_change works out from essence_supply alone. Each kind of
// stone is one entry, because a lost item entry holds one kind of item.
// Returns the number of entries parked.
function __mmapi_save_park_furniture(grid, cell_x, cell_y, saved) {
    if (!is_nullish(saved[$ "blueprint_id"])) { return 0; }
    var object_id = try_string_to_object_id(saved.object_id);
    if (object_id == undefined) { return 0; }
    if (object_id_to_object_category(object_id) != ObjectCategory.Furniture) { return 0; }
    var prototype = NODE_PROTOTYPES[object_id];
    var parked = 0;
    var item_prototype = find_item_prototype(object_id);
    if (item_prototype != undefined && prototype.house_stairs == undefined) {
        var item = new LiveItem(item_prototype.item_id);
        if (item.infusion == undefined && !is_nullish(saved[$ "infusion"])) {
            item.infusion = try_string_to_infusion(saved.infusion);
        }
        if (prototype.is_date_photo && !is_nullish(saved[$ "date_photo"])) {
            item.date_photo = saved.date_photo;
        }
        var item_stack = List();
        item_stack.push(item);
        __mmapi_save_park_stack(grid, cell_x, cell_y, item_stack);
        parked += 1;
    }
    if (prototype.essence_machine != undefined && !is_nullish(saved[$ "essence_supply"]) && saved.essence_supply > 0) {
        var stones = essence_get_change({ essence_supply: saved.essence_supply });
        var stone_stack = undefined;
        for (var i = 0; i < array_length(stones); i++) {
            if (stone_stack == undefined || stone_stack.get(0).item_id != stones[i].item_id) {
                stone_stack = List();
                __mmapi_save_park_stack(grid, cell_x, cell_y, stone_stack);
                parked += 1;
            }
            stone_stack.push(stones[i]);
        }
    }
    return parked;
}

// Park everything a saved object entry carried, at a given cell of grid, for
// an entry that will not become a node. That is the entry's own inventory,
// what the entry itself gives back when it is furniture, and the same for
// every entry inside its sub_grid_blob at any depth. The blob holds the
// furniture on top of the entry's furniture, and it is loaded only through the
// node, so none of it has been built. inventories is the array the entry's
// inventory index points into. A caller that hands load_objects no inventories
// array is not loading a save, and nothing is parked for it. The farm
// expansion is that caller. A new game writes the starting farm with an
// inventories array, so an entry skipped there is parked too. Nothing lands
// it, because only load_game runs the spill, and it is forgotten as the engine
// forgets it. Returns the number of entries parked.
function __mmapi_save_park_entry_at(grid, cell_x, cell_y, entry, inventories) {
    if (!is_array(inventories)) { return 0; }
    var parked = 0;
    var pending = [[entry, inventories]];
    for (var i = 0; i < array_length(pending); i++) {
        var saved = pending[i][0];
        var saved_inventories = pending[i][1];
        parked += __mmapi_save_park_furniture(grid, cell_x, cell_y, saved);
        if (is_array(saved_inventories) && !is_nullish(saved[$ "inventory"])) {
            parked += __mmapi_save_park_slots(grid, cell_x, cell_y,
                saved_inventories[saved.inventory], 0);
        }
        var blob = saved[$ "sub_grid_blob"];
        if (is_nullish(blob)) { continue; }
        for (var j = 0; j < array_length(blob.object_list); j++) {
            array_push(pending, [blob.object_list[j], blob.inventories]);
        }
    }
    return parked;
}

// Park everything a saved object entry carried at the entry's own saved top
// left cell, for an entry load_objects skips. Returns the number of entries
// parked.
function __mmapi_save_park_entry(grid, entry, inventories) {
    return __mmapi_save_park_entry_at(grid, entry.top_left_x, entry.top_left_y, entry, inventories);
}

// Park everything saved on top of a piece of furniture, at a given cell of
// grid, for a piece that was placed with no grid on top of it. blob is the
// piece's saved sub_grid_blob, which load_objects reads only into such a
// grid. Every entry in the blob is parked as a skipped entry is. The piece
// itself was placed and gives nothing. Returns the number of entries parked.
function __mmapi_save_park_tabletop(grid, cell_x, cell_y, blob) {
    if (is_nullish(blob)) { return 0; }
    var parked = 0;
    for (var i = 0; i < array_length(blob.object_list); i++) {
        parked += __mmapi_save_park_entry_at(grid, cell_x, cell_y, blob.object_list[i], blob.inventories);
    }
    return parked;
}

// The grid of the room the building that owned an interior was in.
// interior_file is the interior's saved file. save_load_dyn_grid_tolerance
// records that building's location and top left cell on the file as
// __mmapi_owner_grid, __mmapi_owner_x and __mmapi_owner_y. Returns undefined
// for a file with no record, which is an interior no building in any room
// owned, and for a record that names a location the load built no grid for.
function __mmapi_save_interior_owner_room(interior_file) {
    if (is_nullish(interior_file) || is_nullish(interior_file[$ "__mmapi_owner_grid"])) { return undefined; }
    return GRIDS[interior_file.__mmapi_owner_grid];
}

// Park everything the objects of one building interior carried, when the load
// left the interior empty while the save still holds its file. interior_file
// is that file, and interior_grid is the interior's slot in DYNAMIC_GRIDS. A
// slot with a grid loaded, and a slot with no file, park nothing.
//
// The entries park where the building that owned the interior was, which is
// where the engine drops an interior's contents when a building is demolished.
// An interior with no such room parks its entries on the Town grid, in the row
// of four cells just below the Lost and Found box, starting at cell 121, 262.
// That is the row save_load_lost_items_relocate starts from. An object takes
// the cell its place in the file selects, so the result does not depend on a
// random number. Returns the number of entries parked.
function __mmapi_save_park_dropped_interior(interior_file, interior_grid) {
    if (is_nullish(interior_file) || interior_grid != undefined) { return 0; }
    var owner_room = __mmapi_save_interior_owner_room(interior_file);
    var parked = 0;
    for (var i = 0; i < array_length(interior_file.object_list); i++) {
        if (owner_room != undefined) {
            parked += __mmapi_save_park_entry_at(owner_room,
                interior_file.__mmapi_owner_x, interior_file.__mmapi_owner_y,
                interior_file.object_list[i], interior_file.inventories);
        } else {
            parked += __mmapi_save_park_entry_at(GRIDS[LocationId.Town], 121 + (i mod 4), 262,
                interior_file.object_list[i], interior_file.inventories);
        }
    }
    return parked;
}

// Move every parked entry onto its grid's lost_items. The entries restore as
// floor items when Ari next enters the room, as any lost item does.
function __mmapi_save_spill_parked_stacks() {
    for (var i = 0; i < LocationId.LEN + DYNAMIC_GRIDS.count(); i++) {
        var grid = i < LocationId.LEN ? GRIDS[i] : DYNAMIC_GRIDS.get(i - LocationId.LEN);
        if (grid == undefined) { continue; }
        var parked = grid[$ "__mmapi_parked_stacks"];
        if (parked == undefined) { continue; }
        for (var j = 0; j < array_length(parked); j++) {
            grid.lost_items.push(parked[j]);
        }
        grid.__mmapi_parked_stacks = undefined;
    }
}

// Log a load that threw. The save_load_failure_report engine fix calls this
// from the catch around load_game, with the error as the catch received it.
// That fix calls load_game through method_call, and an error that crosses a
// native call carries the engine's backtrace in its text, the line that threw
// first. The engine's own error is a handle whose text is quoted, and the
// quoting is taken off so that each frame reads on a line of its own. Nothing
// here may throw. A throw inside the engine's catch would leave it, and the
// game would crash where it returns to the title.
function __mmapi_save_load_failed(loader, err) {
    try {
        warn("MMAPI: save '{}' failed to load: {}", filename_name(loader.save_path), __mmapi_debug_unquote(string(err)));
    } catch (failed) {
    }
}
