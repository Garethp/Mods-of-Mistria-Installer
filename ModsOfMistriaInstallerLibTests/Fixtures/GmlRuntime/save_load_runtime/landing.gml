// The load assigns a room's lost items from the save, and the parked entries
// land after that, onto whatever the room then holds.

var la_farm = sl_room();
var la_town = sl_room();
var la_barn = sl_room();
la_farm.lost_items.push({ x: 1, y: 1, items: List() });
__mmapi_save_park_slots(la_farm, 10, 10, sl_filled([10, 10]), 0);
__mmapi_save_park_slots(la_barn, 5, 5, sl_filled([4]), 0);

// The first dynamic grid is an interior the load left empty.
sl_land([la_farm, la_town], [undefined, la_barn]);
deq("parked items join the lost items a room already has", la_farm.lost_items.count(), 3);
deq("a room with nothing parked gains nothing", la_town.lost_items.count(), 0);
deq("a building interior's items land in the interior", la_barn.lost_items.count(), 1);

__mmapi_save_spill_parked_stacks();
deq("landing a second time adds nothing", la_farm.lost_items.count(), 3);
