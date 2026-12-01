// The grid on a piece of furniture has no floor and no lost items of its own,
// so what was on top of it lands in the room, at the piece on the floor.

var fa_room = sl_room();
var fa_tabletop = sl_tabletop(fa_room, 134, 30);
__mmapi_save_park_slots(fa_tabletop, 1, 1, sl_filled([10]), 0);
sl_land([fa_room], []);
deq("items from a tabletop land in the room", fa_room.lost_items.count(), 1);
deq("  at the table's cell, across", fa_room.lost_items.get(0).x, 134 * 8 + 4);
deq("  and down", fa_room.lost_items.get(0).y, 30 * 8 + 4);
deq("the tabletop gains no lost items", fa_tabletop.lost_items.count(), 0);

var fb_room = sl_room();
var fb_lower = sl_tabletop(fb_room, 50, 60);
var fb_upper = sl_tabletop(fb_lower, 1, 1);
__mmapi_save_park_slots(fb_upper, 0, 0, sl_filled([3]), 0);
sl_land([fb_room], []);
deq("items from furniture on top of furniture land in the room", fb_room.lost_items.count(), 1);
deq("  at the piece on the floor, across", fb_room.lost_items.get(0).x, 50 * 8 + 4);
deq("  and down", fb_room.lost_items.get(0).y, 60 * 8 + 4);

// A cell outside the room is out of reach, so an entry saved at one lands
// inside the room, 16 pixels from the edge it was past.
var fc_room = sl_room_sized(40, 30);
__mmapi_save_park_slots(fc_room, 60, 50, sl_filled([1]), 0);
__mmapi_save_park_slots(fc_room, -3, 10, sl_filled([1]), 0);
__mmapi_save_park_slots(fc_room, 39, 29, sl_filled([1]), 0);
sl_land([fc_room], []);
deq("an entry past the room's far edges lands inside them, across", fc_room.lost_items.get(0).x, 40 * 8 - 16);
deq("  and down", fc_room.lost_items.get(0).y, 30 * 8 - 16);
deq("an entry before the room's near edge lands inside it", fc_room.lost_items.get(1).x, 16);
deq("  and keeps the position it had along the other edge", fc_room.lost_items.get(1).y, 10 * 8 + 4);
deq("the room's last cell is inside the room, and an entry there keeps its center, across", fc_room.lost_items.get(2).x, 39 * 8 + 4);
deq("  and down", fc_room.lost_items.get(2).y, 29 * 8 + 4);
