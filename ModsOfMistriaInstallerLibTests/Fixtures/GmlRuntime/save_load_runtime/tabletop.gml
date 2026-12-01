// A piece of furniture that was placed with no grid on top of it leaves what
// the save holds on top of it unread. Everything in that saved grid lands at
// the piece's cell, and the piece itself stays where it is.

// The saved grid holds a chest with items in it, a vase, and a piece whose
// own name does not resolve and which stored a stack.
var ta_room = sl_room();
var ta_blob = {
    object_list: [
        { object_id: "chest", top_left_x: 0, top_left_y: 0, inventory: 0 },
        { object_id: "vase", top_left_x: 2, top_left_y: 0 },
        { object_id: "also_gone", top_left_x: 4, top_left_y: 0, inventory: 1 },
    ],
    inventories: [sl_saved([10, 0, 5]), sl_saved([3])],
};
deq("the count of what was on top comes back", __mmapi_save_park_tabletop(ta_room, 20, 12, ta_blob), 5);
sl_land([ta_room], []);
deq("a chest on top lands as its item", sl_count_item(ta_room, "chest_item"), 1);
deq("a piece on top lands as its item", sl_count_item(ta_room, "vase_item"), 1);
deq("what the pieces on top stored lands too", sl_count_item(ta_room, "stored"), 3);
deq("everything lands at the cell of the piece underneath, across", ta_room.lost_items.get(4).x, 20 * 8 + 4);
deq("  and down", ta_room.lost_items.get(4).y, 12 * 8 + 4);

// This saved grid has furniture on top of the furniture in it.
var tb_room = sl_room();
var tb_blob = {
    object_list: [{
        object_id: "builtin", top_left_x: 0, top_left_y: 0,
        sub_grid_blob: {
            object_list: [{ object_id: "vase", top_left_x: 0, top_left_y: 0 }],
            inventories: [],
        },
    }],
    inventories: [],
};
__mmapi_save_park_tabletop(tb_room, 6, 7, tb_blob);
sl_land([tb_room], []);
deq("every level of what was on top lands", sl_count_item(tb_room, "vase_item"), 1);

// A piece with nothing saved on top of it gives nothing.
var tc_room = sl_room();
deq("no saved grid parks nothing", __mmapi_save_park_tabletop(tc_room, 1, 1, undefined), 0);
deq("a null where the saved grid would be parks nothing", __mmapi_save_park_tabletop(tc_room, 1, 1, pointer_null), 0);
deq("a saved grid with nothing in it parks nothing",
    __mmapi_save_park_tabletop(tc_room, 1, 1, { object_list: [], inventories: [] }), 0);
sl_land([tc_room], []);
deq("  and nothing lands", tc_room.lost_items.count(), 0);
