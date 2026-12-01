// Furniture that will not become a node lands as the item it is placed from,
// beside what it stored.

// This skipped table carried a vase, a chest with items in it, a piece whose
// own name does not resolve, and a piece no item places.
var ua_room = sl_room();
var ua_entry = {
    object_id: "gone", top_left_x: 10, top_left_y: 20,
    sub_grid_blob: {
        object_list: [
            { object_id: "vase", top_left_x: 1, top_left_y: 1 },
            { object_id: "chest", top_left_x: 3, top_left_y: 1, inventory: 0 },
            { object_id: "also_gone", top_left_x: 5, top_left_y: 1 },
            { object_id: "builtin", top_left_x: 5, top_left_y: 3 },
        ],
        inventories: [sl_saved([10])],
    },
};
__mmapi_save_park_entry(ua_room, ua_entry, []);
sl_land([ua_room], []);
deq("a piece on top of a skipped entry lands as its item", sl_count_item(ua_room, "vase_item"), 1);
deq("a chest on top of a skipped entry lands as its item", sl_count_item(ua_room, "chest_item"), 1);
deq("  and what the chest stored lands with it", sl_count_item(ua_room, "stored"), 1);
deq("a piece with no item to give adds nothing", ua_room.lost_items.count(), 3);
deq("each piece lands as one item", ua_room.lost_items.get(0).items.count(), 1);

// Here the skipped entry is itself a known piece.
var ub_room = sl_room();
__mmapi_save_park_entry(ub_room, { object_id: "chest", top_left_x: 4, top_left_y: 4, inventory: 0 }, [sl_filled([10, 10])]);
sl_land([ub_room], []);
deq("a known piece that is skipped lands as its item", sl_count_item(ub_room, "chest_item"), 1);
deq("  with the stacks it stored", ub_room.lost_items.count(), 3);

// A piece of a construction site is not the player's furniture.
var uc_room = sl_room();
__mmapi_save_park_entry(uc_room,
    { object_id: "chest", top_left_x: 4, top_left_y: 4, blueprint_id: "barn", inventory: 0 }, [sl_filled([10])]);
sl_land([uc_room], []);
deq("a piece of a construction site gives no item", sl_count_item(uc_room, "chest_item"), 0);
deq("  and what it stored lands", uc_room.lost_items.count(), 1);

// Only furniture is placed from an item.
var ud_room = sl_room();
deq("an object that is not furniture gives no item",
    __mmapi_save_park_entry(ud_room, { object_id: "turnip_crop", top_left_x: 1, top_left_y: 1 }, []), 0);

// The item keeps what picking the piece up would keep.
var ue_room = sl_room();
__mmapi_save_park_entry(ue_room, { object_id: "vase", top_left_x: 1, top_left_y: 1, infusion: "speedy" }, []);
__mmapi_save_park_entry(ue_room, { object_id: "photo", top_left_x: 1, top_left_y: 1, date_photo: 7 }, []);
__mmapi_save_park_entry(ue_room, { object_id: "vase", top_left_x: 1, top_left_y: 1, date_photo: 7 }, []);
__mmapi_save_park_entry(ue_room, { object_id: "lamp", top_left_x: 1, top_left_y: 1, infusion: "speedy" }, []);
sl_land([ue_room], []);
deq("the item keeps the piece's infusion", ue_room.lost_items.get(0).items.first().infusion, "infusion:speedy");
deq("a date photo's item keeps its photo", ue_room.lost_items.get(1).items.first().date_photo, 7);
deq("furniture that is no date photo takes none", ue_room.lost_items.get(2).items.first().date_photo, undefined);
deq("an item that comes with an infusion of its own keeps that one", ue_room.lost_items.get(3).items.first().infusion, "infusion:builtin");

// A save writes a null for each field a piece does not use.
var uf_room = sl_room();
__mmapi_save_park_entry(uf_room,
    { object_id: "photo", top_left_x: 1, top_left_y: 1, infusion: pointer_null, date_photo: pointer_null }, []);
sl_land([uf_room], []);
deq("a piece saved with nulls lands as its item", sl_count_item(uf_room, "photo_item"), 1);
deq("  with no infusion", uf_room.lost_items.get(0).items.first().infusion, undefined);
deq("  and no date photo", uf_room.lost_items.get(0).items.first().date_photo, undefined);

// An essence machine gives back the stones for the essence it held. Each kind
// of stone is one entry, because a lost item entry holds one kind of item.
var ug_room = sl_room();
deq("the count covers the item and each kind of stone",
    __mmapi_save_park_entry(ug_room, { object_id: "sprinkler", top_left_x: 2, top_left_y: 2, essence_supply: 23 }, []), 3);
sl_land([ug_room], []);
deq("the machine lands as its item", sl_count_item(ug_room, "sprinkler_item"), 1);
deq("the large stones land as one entry", sl_count_item(ug_room, "stone_large"), 1);
deq("  that holds every large stone", sl_stack_size(ug_room, "stone_large"), 2);
deq("the small stones land as one entry of their own", sl_count_item(ug_room, "stone_small"), 1);
deq("  that holds every small stone", sl_stack_size(ug_room, "stone_small"), 3);
deq("the stones land at the machine's cell", ug_room.lost_items.get(2).x, 2 * 8 + 4);

var uh_room = sl_room();
deq("a machine that held no essence gives only its item",
    __mmapi_save_park_entry(uh_room, { object_id: "sprinkler", top_left_x: 2, top_left_y: 2, essence_supply: 0 }, []), 1);
deq("a machine saved with a null for its essence gives only its item",
    __mmapi_save_park_entry(uh_room, { object_id: "sprinkler", top_left_x: 2, top_left_y: 2, essence_supply: pointer_null }, []), 1);
deq("furniture that is no essence machine gives no stones",
    __mmapi_save_park_entry(uh_room, { object_id: "vase", top_left_x: 2, top_left_y: 2, essence_supply: 23 }, []), 1);

// The engine returns one item for a pair of house stairs when the half that
// still stands is picked up, so a skipped half gives none.
var ui_room = sl_room();
deq("a piece of a pair of house stairs gives no item",
    __mmapi_save_park_entry(ui_room, { object_id: "stairs", top_left_x: 1, top_left_y: 1 }, []), 0);
sl_land([ui_room], []);
deq("  and nothing lands for it", ui_room.lost_items.count(), 0);
