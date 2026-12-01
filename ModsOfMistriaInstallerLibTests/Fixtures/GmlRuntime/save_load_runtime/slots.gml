// An inventory that nothing holds lands as lost items, one entry for each
// filled slot, at the cell of the object it belonged to.

var sa_room = sl_room();
var sa_inventory = sl_filled([10, 0, 7]);
deq("the count of filled slots comes back", __mmapi_save_park_slots(sa_room, 126, 32, sa_inventory, 0), 2);
deq("nothing reaches the room's lost items until the load lands it", sa_room.lost_items.count(), 0);
sl_land([sa_room], []);
deq("each filled slot lands as one entry", sa_room.lost_items.count(), 2);
deq("an entry holds the slot's whole stack", sa_room.lost_items.get(0).items.count(), 10);
deq("  and the next filled slot is the next entry", sa_room.lost_items.get(1).items.count(), 7);
deq("an entry sits at the center of the object's cell, across", sa_room.lost_items.get(0).x, 126 * 8 + 4);
deq("  and down", sa_room.lost_items.get(0).y, 32 * 8 + 4);
deq("the inventory keeps nothing that landed", sa_inventory.slot(0).count + sa_inventory.slot(2).count, 0);

// A chest that lost slots keeps the ones that fit.
var sb_room = sl_room();
var sb_inventory = sl_filled([10, 10, 10, 10]);
__mmapi_save_park_slots(sb_room, 1, 1, sb_inventory, 2);
sl_land([sb_room], []);
deq("only the slots from the given one onward land", sb_room.lost_items.count(), 2);
deq("the earlier slots keep their items", sb_inventory.slot(0).count + sb_inventory.slot(1).count, 20);

// An inventory with nothing stored lands nothing.
var sc_room = sl_room();
deq("an inventory with nothing in it parks nothing", __mmapi_save_park_slots(sc_room, 1, 1, sl_filled([0, 0]), 0), 0);
deq("no inventory at all parks nothing", __mmapi_save_park_slots(sc_room, 1, 1, undefined, 0), 0);
deq("a null where the inventory would be parks nothing", __mmapi_save_park_slots(sc_room, 1, 1, pointer_null, 0), 0);
sl_land([sc_room], []);
deq("  and nothing lands", sc_room.lost_items.count(), 0);

// An inventory inside furniture that was skipped is still the saved array.
var sd_room = sl_room();
__mmapi_save_park_slots(sd_room, 2, 3, sl_saved([5, 0, 6]), 0);
sl_land([sd_room], []);
deq("a saved inventory the load never built lands too", sd_room.lost_items.count(), 2);
deq("  with each stack's count", sd_room.lost_items.get(1).items.count(), 6);

// The load never read such a saved array before, and the engine's reader
// throws on a name it does not know. One slot that cannot be read must not
// stop the load or take the other slots with it.
var se_room = sl_room();
var se_saved = sl_saved([5, 9, 6]);
se_saved[1].item = "unreadable";
var se_warned = global.__sl_warned;
deq("a saved slot that cannot be read is left out of the count", __mmapi_save_park_slots(se_room, 2, 3, se_saved, 0), 2);
sl_land([se_room], []);
deq("the slots around it land", se_room.lost_items.count(), 2);
deq("  the one before it with its stack", se_room.lost_items.get(0).items.count(), 5);
deq("  and the one after it with its stack", se_room.lost_items.get(1).items.count(), 6);
deq("the slot that cannot be read is logged once", global.__sl_warned - se_warned, 1);
