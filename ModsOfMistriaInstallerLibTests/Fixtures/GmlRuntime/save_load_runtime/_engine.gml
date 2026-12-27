// Stand-ins for the engine names the save load helpers reach, so the helpers
// can be run off-engine. Each one keeps the shape of the engine's own. The
// helpers late-bind these names, so defining them here is all it takes.

enum LocationId { Farm, Town, Dungeon, LEN }
enum ObjectCategory { Furniture, Crop }

#macro GRIDS global.__grids
#macro DYNAMIC_GRIDS global.__dynamic_grids
#macro NODE_PROTOTYPES global.__node_prototypes

// The engine's own test. A save's JSON null reaches the engine as
// pointer_null, so the bodies write pointer_null where a save holds a null.
function is_nullish(value) { return value == undefined || value == pointer_null; }

// The engine's log. The bodies read the count of lines, and the arguments of
// the last one.
global.__sl_warned = 0;
global.__sl_last_warn = [];
function warn(message) {
    global.__sl_warned += 1;
    global.__sl_last_warn = [];
    for (var i = 0; i < argument_count; i++) { array_push(global.__sl_last_warn, argument[i]); }
}

// The engine's own, which gives the part of a path after its last separator.
function filename_name(path) {
    var cut = 0;
    for (var i = 1; i <= string_length(path); i++) {
        var at = string_char_at(path, i);
        if (at == "/" || at == "\\") { cut = i; }
    }
    return string_copy(path, cut + 1, string_length(path) - cut);
}

// The engine's List, as far as the helpers and the bodies use it.
function __SlList() constructor {
    self.inner = [];
    static push = function(value) { array_push(self.inner, value); }
    static is_empty = function() { return array_length(self.inner) == 0; }
    static count = function() { return array_length(self.inner); }
    static get = function(index) { return self.inner[index]; }
    static first = function() { return self.inner[0]; }
}

function List() { return new __SlList(); }

// An inventory slot. drain hands back one list entry for each item it held
// and leaves the slot empty, as the engine's does.
function __SlSlot() constructor {
    self.item = undefined;
    self.count = 0;
    static drain = function() {
        var list = List();
        repeat (self.count) { list.push(self.item); }
        self.count = 0;
        self.item = undefined;
        return list;
    }
}

// An inventory. deserialize throws on the item "unreadable", as the engine's
// item reader throws on a name it does not know.
function __SlInventory() constructor {
    self.slots = [];
    static size = function() { return array_length(self.slots); }
    static slot = function(index) { return self.slots[index]; }
    static resize = function(size) {
        while (array_length(self.slots) < size) { array_push(self.slots, new __SlSlot()); }
    }
    static deserialize = function(saved) {
        self.resize(array_length(saved));
        for (var i = 0; i < array_length(saved); i++) {
            if (saved[i].item == "unreadable") { throw "no such name"; }
            if (saved[i].item != undefined) {
                self.slots[i].item = saved[i].item;
                self.slots[i].count = saved[i].count;
            }
        }
    }
}

function Inventory(size) {
    var inventory = new __SlInventory();
    inventory.resize(size);
    return inventory;
}

// One entry of the object table. Every prototype carries every field, as the
// engine's do, and a field a piece does not use is undefined.
function sl_prototype(category, item) {
    return {
        category: category,
        item: item,
        is_date_photo: false,
        house_stairs: undefined,
        essence_machine: undefined,
    };
}

// The object table. An object's id is its index. "chest", "vase", "photo",
// "lamp", "stairs" and "sprinkler" are furniture an item places. "builtin" is
// furniture no item places. "turnip_crop" is not furniture. Any other name
// does not resolve.
global.__sl_object_names = ["chest", "vase", "photo", "builtin", "turnip_crop", "lamp", "stairs", "sprinkler"];
global.__node_prototypes = [
    sl_prototype(ObjectCategory.Furniture, "chest_item"),
    sl_prototype(ObjectCategory.Furniture, "vase_item"),
    sl_prototype(ObjectCategory.Furniture, "photo_item"),
    sl_prototype(ObjectCategory.Furniture, undefined),
    sl_prototype(ObjectCategory.Crop, "seed_item"),
    sl_prototype(ObjectCategory.Furniture, "lamp_item"),
    sl_prototype(ObjectCategory.Furniture, "stairs_item"),
    sl_prototype(ObjectCategory.Furniture, "sprinkler_item"),
];
global.__node_prototypes[2].is_date_photo = true;
global.__node_prototypes[6].house_stairs = { paired_object: "stairs_upper" };
global.__node_prototypes[7].essence_machine = { stone_offset: 0 };

function try_string_to_object_id(name) {
    for (var i = 0; i < array_length(global.__sl_object_names); i++) {
        if (global.__sl_object_names[i] == name) { return i; }
    }
    return undefined;
}

function object_id_to_object_category(object_id) {
    return NODE_PROTOTYPES[object_id].category;
}

function find_item_prototype(object_id) {
    var item = NODE_PROTOTYPES[object_id].item;
    if (item == undefined) { return undefined; }
    return { item_id: item };
}

// An item. "lamp_item" comes with an infusion of its own, as an item whose
// prototype names a default infusion does.
function LiveItem(item_id) constructor {
    self.item_id = item_id;
    self.infusion = item_id == "lamp_item" ? "infusion:builtin" : undefined;
    self.date_photo = undefined;
}

function try_string_to_infusion(name) { return "infusion:" + name; }

// The stones a machine's essence is worth, largest first, as the engine works
// them out from essence_supply. A large stone is 10 essence and a small one
// is 1.
function essence_get_change(node) {
    var stones = [];
    var essence = node.essence_supply;
    repeat (essence div 10) { array_push(stones, new LiveItem("stone_large")); }
    repeat (essence mod 10) { array_push(stones, new LiveItem("stone_small")); }
    return stones;
}

// The builders below make the grids, inventories and saved arrays the bodies
// use.

// A room's grid, with the given count of cells across and down.
function sl_room_sized(cells_x, cells_y) {
    return {
        parent_node: undefined,
        lost_items: List(),
        dims: { x: cells_x, y: cells_y },
        try_node_index_for_cell: function(cell_x, cell_y) {
            if (cell_x < 0 || cell_x >= self.dims.x || cell_y < 0 || cell_y >= self.dims.y) {
                return undefined;
            }
            return cell_y * self.dims.x + cell_x;
        },
    };
}

// A room's grid large enough to hold every cell the bodies name.
function sl_room() {
    return sl_room_sized(400, 400);
}

// The grid on a piece of furniture placed at a cell of another grid.
function sl_tabletop(under, cell_x, cell_y) {
    return {
        parent_node: { top_left_x: cell_x, top_left_y: cell_y, parent_grid: under },
        lost_items: List(),
    };
}

// A live inventory with one slot for each count. A count of 0 is an empty slot.
function sl_filled(counts) {
    var inventory = Inventory(array_length(counts));
    for (var i = 0; i < array_length(counts); i++) {
        if (counts[i] > 0) {
            inventory.slots[i].item = "stored";
            inventory.slots[i].count = counts[i];
        }
    }
    return inventory;
}

// The saved array of an inventory the load never built.
function sl_saved(counts) {
    var saved = [];
    for (var i = 0; i < array_length(counts); i++) {
        if (counts[i] > 0) { array_push(saved, { item: "stored", count: counts[i] }); }
        else { array_push(saved, { item: undefined, count: 0 }); }
    }
    return saved;
}

// Set the grids a load has built. rooms fills the location grids from the
// first one, so the second is Town, and interiors is the dynamic grids in
// order, where an undefined entry is an interior the load left empty.
function sl_grids(rooms, interiors) {
    global.__grids = array_create(LocationId.LEN, undefined);
    for (var i = 0; i < array_length(rooms); i++) { global.__grids[i] = rooms[i]; }
    global.__dynamic_grids = List();
    for (var i = 0; i < array_length(interiors); i++) { global.__dynamic_grids.push(interiors[i]); }
}

// Set the grids and run the step that lands parked entries.
function sl_land(rooms, interiors) {
    sl_grids(rooms, interiors);
    __mmapi_save_spill_parked_stacks();
}

// How many of a room's lost item entries hold the given item. A stored item
// here is the bare text "stored", and a piece of furniture or a stone is a
// LiveItem.
function sl_count_item(room, item_id) {
    var found = 0;
    for (var i = 0; i < room.lost_items.count(); i++) {
        var first = room.lost_items.get(i).items.first();
        if (is_struct(first)) {
            if (first.item_id == item_id) { found += 1; }
        } else if (first == item_id) {
            found += 1;
        }
    }
    return found;
}

// How many items the first of a room's lost item entries that holds the
// given item carries.
function sl_stack_size(room, item_id) {
    for (var i = 0; i < room.lost_items.count(); i++) {
        var items = room.lost_items.get(i).items;
        var first = items.first();
        if ((is_struct(first) && first.item_id == item_id) || first == item_id) { return items.count(); }
    }
    return 0;
}
