# Catalog

[← MMAPI](MMAPI.md)

Every named hook the seam catalog declares has its own page, as does every seam, engine fix, call rewrite, and extension point behind them. The catalog currently declares **148 hooks**, fed by **168 seams**, **51 engine fixes**, and **1 call rewrite**, plus **1 extension point**. The authoritative source for all of it is the seam catalog itself, `ModsOfMistriaInstallerLib/Seam/Payload/seams.toml`. See [Seams](SEAMS.md).

Each hook has exactly one kind, and each kind has one registration directive. A handler registered with the wrong directive never runs and produces only a warning in the MMAPI log. See [Hooks](HOOKS.md).

| Kind | Directive | The Callback |
| ---- | --------- | ------------ |
| event | `mmapi_on` | Reacts to a moment, and the return is ignored. The individual contract may allow context mutation. |
| filter | `mmapi_filter` | Receives `(value, ctx)` and normally returns a replacement or `undefined` to keep. In-place hooks say when to mutate instead. |
| guard | `mmapi_guard` | The Boolean value `false` vetoes, and every other value allows. |
| override | `mmapi_override` | First non-`undefined` return replaces the engine's answer. |

## Hooks

### Game Flow And World State

| Name | Kind | Description |
| ---- | ---- | ----------- |
| [game.clock_tick](hooks/game.clock_tick.md) | event | Know every frame the game clock ticks, even while paused. |
| [game.day_changed](hooks/game.day_changed.md) | event | Know when the current day has changed. |
| [game.new_day](hooks/game.new_day.md) | event | Know the moment the engine's new-day logic has run, before the end-of-day autosave. |
| [game.room_changed](hooks/game.room_changed.md) | event | Know when the player has landed in a different room. |
| [game.room_transition_pre](hooks/game.room_transition_pre.md) | event | React to a room transition before it starts, and redirect it. |
| [game.room_transition_post](hooks/game.room_transition_post.md) | event | Know the settled destination of a room transition before the room changes. |
| [game.save_guard](hooks/game.save_guard.md) | guard | Block a game save before anything is written. |
| [game.title_entered](hooks/game.title_entered.md) | event | Know when the title screen comes up, at boot or when a session ends. |
| [save.game_loaded](hooks/save.game_loaded.md) | event | Know the moment a save file starts loading. |
| [save.game_saving](hooks/save.game_saving.md) | event | Know the moment the game commits to writing a save. |
| [clock.time_advance](hooks/clock.time_advance.md) | filter | Adjust or freeze how much game time passes each frame. |
| [camera.culls_processed](hooks/camera.culls_processed.md) | event | React the instant culling reactivates on-screen renderers, before they draw. |
| [dungeon.runner_created](hooks/dungeon.runner_created.md) | event | Know the moment a dungeon run begins. |
| [dungeon.floor_enter](hooks/dungeon.floor_enter.md) | event | Know the moment a dungeon floor is entered, before its room builds. |
| [dungeon.room_build_begin](hooks/dungeon.room_build_begin.md) | event | Know the last moment before a dungeon room is built. |
| [dungeon.floor_built](hooks/dungeon.floor_built.md) | event | Know the moment a dungeon floor's room is fully built. |
| [dungeon.ladder_spawn](hooks/dungeon.ladder_spawn.md) | guard | Block the descent ladder before it spawns. |
| [dungeon.side_room_range](hooks/dungeon.side_room_range.md) | filter | Place dungeon side rooms nearer to or deeper than the entry floor. |
| [dungeon.treasure_chest](hooks/dungeon.treasure_chest.md) | event | Know the moment a treasure chest starts its drop chain. |
| [interact.elevator_action](hooks/interact.elevator_action.md) | guard | Block the dungeon elevator before its menu opens. |
| [interact.ladder_down_action](hooks/interact.ladder_down_action.md) | guard | Stop a dungeon ladder descent before it starts. |
| [resource.node_modifier](hooks/resource.node_modifier.md) | filter | Change the charged-tool modifier on picks and chops. |
| [resource.node_chopped](hooks/resource.node_chopped.md) | event | Know the moment a chop lands on a tree or stump. |
| [resource.node_picked](hooks/resource.node_picked.md) | event | Know the moment a pick lands on a rock or dig site. |
| [request_board.fetch_pool](hooks/request_board.fetch_pool.md) | filter | Change the request board's daily candidate pool and draw cap. |
| [request_board.fetch_pool_ready](hooks/request_board.fetch_pool_ready.md) | event | Know the finished request board the moment it is built each day. |
| [quest.complete](hooks/quest.complete.md) | event | Know when a quest is completed. |
| [furniture.place_guard](hooks/furniture.place_guard.md) | guard | Veto a furniture placement before it is written. |
| [furniture.floor_sprite](hooks/furniture.floor_sprite.md) | filter | Swap a furniture piece's floor sprite as its renderer is built. |
| [furniture.preview_sprite](hooks/furniture.preview_sprite.md) | filter | Swap the sprites the furniture placement preview draws, so the ghost agrees with the piece. |
| [object.interact](hooks/object.interact.md) | override | Take over any grid object's interaction. |
| [object.chest_open_guard](hooks/object.chest_open_guard.md) | guard | Stop a treasure chest from opening when the player interacts with or slashes it. |
| [object.node_sprite](hooks/object.node_sprite.md) | filter | Swap the sprite of any world node before it draws. |
| [instance.created](hooks/instance.created.md) | event | Customize any object's instances as they appear, with the object named at registration. |
| [store.item_added](hooks/store.item_added.md) | event | Know when an item lands in the shopping basket. |
| [store.basket_cost](hooks/store.basket_cost.md) | filter | Change the gold total a shop charges for the basket. |
| [store.purchase](hooks/store.purchase.md) | event | Know the moment a Buy press commits. |
| [store.stock](hooks/store.stock.md) | filter | Change what a store's shelves hold. |
| [museum.donate_item](hooks/museum.donate_item.md) | event | Know when an item is donated to the museum. |

### Player, Actors, And Progression

| Name | Kind | Description |
| ---- | ---- | ----------- |
| [player.health_delta](hooks/player.health_delta.md) | filter | Change every player health gain or loss before it applies. |
| [player.stamina_delta](hooks/player.stamina_delta.md) | filter | Change every stamina cost or gain before it applies. |
| [player.incoming_damage](hooks/player.incoming_damage.md) | filter | Change the final damage a hit deals the player. |
| [player.move_speed](hooks/player.move_speed.md) | filter | Change the player's move speed after every engine modifier. |
| [player.mount_speed](hooks/player.mount_speed.md) | filter | Change the mounted base speed before the shared status multipliers. |
| [player.swim_speed](hooks/player.swim_speed.md) | filter | Change the player's swim speed after every engine modifier. |
| [player.essence_delta](hooks/player.essence_delta.md) | filter | Change every essence gain or spend before it applies. |
| [player.gold_delta](hooks/player.gold_delta.md) | filter | Change every gold gain or spend before it applies. |
| [player.mana_delta](hooks/player.mana_delta.md) | filter | Change every mana gain or spend before it applies. |
| [player.xp_delta](hooks/player.xp_delta.md) | filter | Change every skill XP gain before it applies, or turn it into a deduction. |
| [player.renown_delta](hooks/player.renown_delta.md) | filter | Change every renown gain before it applies, or turn it into a deduction. |
| [player.equipment_bonus](hooks/player.equipment_bonus.md) | filter | Adjust the bonus an equipment infusion grants the player. |
| [player.max_health_item](hooks/player.max_health_item.md) | event | Know when an item permanently raises Ari's max health. |
| [player.heal_vfx](hooks/player.heal_vfx.md) | guard | Block the player's heal sparkle before it plays. |
| [player.pass_out](hooks/player.pass_out.md) | event | Know when the player passes out at the end of the day. |
| [player.died](hooks/player.died.md) | event | Know when the player dies. |
| [player.perk_acquired](hooks/player.perk_acquired.md) | event | Know when the player has acquired a perk. |
| [player.perk_purchased](hooks/player.perk_purchased.md) | event | Know when the player buys a perk at a shrine. |
| [player.skill_leveled](hooks/player.skill_leveled.md) | event | Know the moment the player levels up a skill. |
| [renown.level_gained](hooks/renown.level_gained.md) | event | Know the moment the player gains a renown level. |
| [renown.rank_gained](hooks/renown.rank_gained.md) | event | Know the moment the player reaches a new renown rank. |
| [player.status_effect_register](hooks/player.status_effect_register.md) | filter | Rewrite a status effect as it registers. |
| [player.status_effect_cancel](hooks/player.status_effect_cancel.md) | event | Know when the game cancels a status effect. |
| [player.status_effect_expired](hooks/player.status_effect_expired.md) | event | Know the moment a status effect runs out. |
| [status_effect.hud_icon](hooks/status_effect.hud_icon.md) | filter | Choose the HUD icon a custom status effect draws. |
| [fishing.should_reel](hooks/fishing.should_reel.md) | filter | Change whether the player reels from the fishing Wait state this frame. |
| [tool.targets](hooks/tool.targets.md) | filter | Change which cells a tool use covers. |
| [player.jump_attack_landing](hooks/player.jump_attack_landing.md) | filter | Change where the jump attack may land. |
| [player.sword_swing_guard](hooks/player.sword_swing_guard.md) | guard | Stop any swing of the player's sword combo before it starts. |
| [player.footstep](hooks/player.footstep.md) | event | Know every footstep the player takes, whether or not its sound plays. |
| [player.tool_attachment](hooks/player.tool_attachment.md) | filter | Change the tool name a player animation runtime stores, which decides the tool sprites it draws. |
| [gossip.selections](hooks/gossip.selections.md) | filter | Change which NPCs the day's gossip offers. |
| [npc.heart_points](hooks/npc.heart_points.md) | filter | Adjust the heart points a villager gains. |
| [npc.gift_received](hooks/npc.gift_received.md) | event | Know when the player gives an NPC a gift. |
| [npc.created](hooks/npc.created.md) | event | Customize each villager instance as it spawns, fully initialized. |
| [date.run](hooks/date.run.md) | override | Take over a date the moment the player commits to it. |
| [date.begin](hooks/date.begin.md) | guard | Cancel an accepted date after its acceptance conversation, before the cutscene. |
| [date.cutscene](hooks/date.cutscene.md) | filter | Swap which cutscene a date plays while keeping the vanilla date pipeline. |
| [date.cooldown](hooks/date.cooldown.md) | filter | Change the cooldown between dates with the same NPC. |
| [animal.heart_points](hooks/animal.heart_points.md) | filter | Adjust the heart points an animal gains. |
| [animal.pet](hooks/animal.pet.md) | event | Know when the player pets or puts down an animal. |
| [animal.production_gate](hooks/animal.production_gate.md) | filter | Change which animals are eligible to produce each day. |
| [animal.product_ready](hooks/animal.product_ready.md) | filter | Change whether an animal produces today. |
| [animal.breeding_result](hooks/animal.breeding_result.md) | filter | Change the offspring a breeding pair rolls. |
| [animal.product_drops](hooks/animal.product_drops.md) | filter | Change what an animal's production drops. |
| [animal.adoption_variant_unlocked](hooks/animal.adoption_variant_unlocked.md) | filter | Change which animal variants the adoption menu offers. |
| [animal.created](hooks/animal.created.md) | event | Customize each barn/coop animal instance as it spawns. |
| [pet.created](hooks/pet.created.md) | event | Customize the farm pet's instance as it spawns. |
| [combat.damage](hooks/combat.damage.md) | filter | Change any hit before it resolves. |
| [combat.damage_resolved](hooks/combat.damage_resolved.md) | event | Know the moment a hit lands or is blocked. |
| [combat.damage_injected](hooks/combat.damage_injected.md) | event | Know when a mod injects a hit through the damage pipeline. |
| [combat.tarball_grid](hooks/combat.tarball_grid.md) | filter | Change what a swing can pick, chop, or destroy. |
| [monster.spawn](hooks/monster.spawn.md) | filter | Change, move, or cancel any monster spawn. |
| [monster.death](hooks/monster.death.md) | event | Know the moment a monster dies. |
| [monster.step_begin](hooks/monster.step_begin.md) | event | React to every monster, every unpaused frame, right after its aggro update. |
| [monster.step_end](hooks/monster.step_end.md) | event | React to every monster, every unpaused frame, after the engine has settled its frame state. |
| [monster.shroom.should_hide](hooks/monster.shroom.should_hide.md) | guard | Stop shroom monsters from hiding. |
| [monster.spirit_projectile.step](hooks/monster.spirit_projectile.step.md) | guard | Stop a spirit projectile mid-flight. |
| [spells.can_cast](hooks/spells.can_cast.md) | override | Take over whether a spell can be cast. |
| [spells.cast](hooks/spells.cast.md) | override | Replace a spell's cast with your own behavior. |
| [spells.cast_done](hooks/spells.cast_done.md) | event | Know when a spell cast completes. |
| [spells.cost](hooks/spells.cost.md) | filter | Change a spell's mana cost everywhere the engine reads it. |
| [fsm.transition](hooks/fsm.transition.md) | filter | Redirect or cancel any state transition in the game's shared FSMs. |

### Items And Crafting

| Name | Kind | Description |
| ---- | ---- | ----------- |
| [items.give](hooks/items.give.md) | filter | Rewrite any item the player is about to receive. |
| [items.store_price](hooks/items.store_price.md) | filter | Change the base price a store charges for an item. |
| [items.use_guard](hooks/items.use_guard.md) | guard | Block an item from being used. |
| [items.chest_opened](hooks/items.chest_opened.md) | event | Know the moment any chest item finishes opening. |
| [items.consumed](hooks/items.consumed.md) | event | Know every item the player eats. |
| [items.dropped](hooks/items.dropped.md) | event | Know what is about to drop into the world. |
| [items.trashed](hooks/items.trashed.md) | event | Know the moment the player trashes an item. |
| [items.dig_artifact](hooks/items.dig_artifact.md) | filter | Swap the artifact an archaeology dig spot yields. |
| [items.treasure_distribution](hooks/items.treasure_distribution.md) | filter | Change what the dungeon treasure roll drops. |
| [factory.product_drops](hooks/factory.product_drops.md) | filter | Change what an apiary or terrarium hands over for its requested item. |
| [factory.request_gate](hooks/factory.request_gate.md) | filter | Change which requests are eligible when a factory rolls its request. |
| [items.infusion_generate](hooks/items.infusion_generate.md) | guard | Stop a recipe from rolling infusions. |
| [items.infusion_chance](hooks/items.infusion_chance.md) | filter | Change the odds that a crafted item rolls an infusion. |
| [item.display_description](hooks/item.display_description.md) | filter | Reword the description an item's tooltip renders. |
| [crafting.max_crafts](hooks/crafting.max_crafts.md) | override | Take over how many of a recipe can be crafted. |
| [crafting.pay_component_costs](hooks/crafting.pay_component_costs.md) | guard | Veto a recipe's material payment, craft for free. |
| [crafting.component_count](hooks/crafting.component_count.md) | filter | Adjust one recipe component's effective cost, including making crafts instant via a zero duration. |

### UI, Text, And Presentation

| Name | Kind | Description |
| ---- | ---- | ----------- |
| [ui.menu_opened](hooks/ui.menu_opened.md) | event | Know the moment a menu opens. |
| [ui.menu_closed](hooks/ui.menu_closed.md) | event | Know when a menu closes. |
| [ui.menu_refreshed](hooks/ui.menu_refreshed.md) | event | React when a menu rebuilds its content. |
| [ui.toolbar_tick](hooks/ui.toolbar_tick.md) | event | React on every toolbar tick. |
| [ui.draw_gui](hooks/ui.draw_gui.md) | event | React to every GUI draw with your own overlay. |
| [ui.hud_should_show](hooks/ui.hud_should_show.md) | filter | Change whether the HUD shows. |
| [ui.item_icon](hooks/ui.item_icon.md) | filter | Swap the sprite an item shows as its icon. |
| [ui.item_node](hooks/ui.item_node.md) | filter | Adjust UI item slots as they are populated. |
| [ui.button_sprites](hooks/ui.button_sprites.md) | filter | Swap the sprite set a UI button is built from. |
| [ui.spawn_tutorial_guard](hooks/ui.spawn_tutorial_guard.md) | guard | Block a tutorial popup before it spawns. |
| [ui.backplate_sprite](hooks/ui.backplate_sprite.md) | filter | Swap the backplate sprites behind the mines menu and spell cards. |
| [ui.preset_popup_layout](hooks/ui.preset_popup_layout.md) | filter | Resize the customization menu's preset popup frames and grid. |
| [ui.relationship_row_built](hooks/ui.relationship_row_built.md) | event | Add custom nodes to each NPC row in the relationships journal. |
| [ui.eod_calendar_events](hooks/ui.eod_calendar_events.md) | filter | Add to or trim the notifications under the end-of-day calendar. |
| [ui.shrine_entry_is_acquired](hooks/ui.shrine_entry_is_acquired.md) | filter | Change whether a shrine entry counts as already bought. |
| [ui.journal_portrait](hooks/ui.journal_portrait.md) | filter | Swap the portrait on an NPC's polaroid and gossip cards. |
| [dialogue.play_guard](hooks/dialogue.play_guard.md) | guard | Block a conversation before it starts. |
| [dialogue.path](hooks/dialogue.path.md) | filter | Change which conversation plays before it starts. |
| [dialogue.line](hooks/dialogue.line.md) | filter | Reword any dialogue line before the textbox shows it. |
| [dialogue.speaker](hooks/dialogue.speaker.md) | filter | Swap the speaker a textbox shows. |
| [dialogue.npc_blip](hooks/dialogue.npc_blip.md) | filter | Swap the blip sound an NPC speaks with. |
| [dialogue.romance_prompt_guard](hooks/dialogue.romance_prompt_guard.md) | guard | Grey and lock a pink romance prompt for your own reasons. |
| [dialogue.conversation_finished](hooks/dialogue.conversation_finished.md) | event | Know when a conversation has finished. |
| [audio.play_guard](hooks/audio.play_guard.md) | guard | Block any sound before it plays. |
| [audio.music_selector](hooks/audio.music_selector.md) | filter | Swap the dungeon biome music track. |
| [local.get](hooks/local.get.md) | filter | Reword any localized text the game looks up. |
| [local.missing](hooks/local.missing.md) | filter | Change what a missing localization key resolves to. |
| [input.check_value_id](hooks/input.check_value_id.md) | filter | Swap the input id `Input.check_value()` looks up. |
| [input.take_press](hooks/input.take_press.md) | guard | Block an interactable's press before the interaction runs. |

## Seams

The anchored engine edits that make the hooks fire. Mod authors never write seams. You register handlers for the hooks they dispatch. See [Seams](SEAMS.md) for how the catalog is applied, verified, and re-verified on game updates.

### Game Flow And World State

| Name | Description |
| ---- | ----------- |
| [game_clock_tick](seams/game_clock_tick.md) | Emits the every-frame clock tick from the head of `Clock.update()`. |
| [clock_time_advance](seams/clock_time_advance.md) | Routes each frame's game-seconds advance through the filter chain before it reaches the clock's buffer. |
| [taxi_room_transition_pre](seams/taxi_room_transition_pre.md) | Builds the room-transition ctx at the head of `taxi_player()` and writes handler edits back onto the itinerary. |
| [taxi_room_transition_post](seams/taxi_room_transition_post.md) | Re-reads the live itinerary at the end of `taxi_player()` and emits the post event with the settled destination. |
| [game_save_guard](seams/game_save_guard.md) | Puts a veto check at the head of `save_game()`, before anything is written. |
| [save_game_saving](seams/save_game_saving.md) | Announces an imminent save, right after the engine records the save path. |
| [save_game_loaded](seams/save_game_loaded.md) | Announces the start of a save load, right after the save path is recorded. |
| [new_day_complete](seams/new_day_complete.md) | Emits the completion of the engine's new-day work inside `new_day()`, ahead of the end-of-day autosave. |
| [setup_title_entry](seams/setup_title_entry.md) | Emits the title-screen entry from Setup's create, right after the title menu is spawned, at boot and on quit-to-title. |
| [camera_culls_processed](seams/camera_culls_processed.md) | Emits the end-of-cull moment so mods can refresh renderers the camera just reactivated. |
| [dungeon_runner_created](seams/dungeon_runner_created.md) | Emits the birth of a dungeon run, after `DUNGEON_RUNNER` is constructed and before the first floor loads. |
| [dungeon_floor_bracket](seams/dungeon_floor_bracket.md) | Brackets dungeon floor entry with three emits, for floor enter, room-build begin, and floor built. |
| [dungeon_ladder_spawn](seams/dungeon_ladder_spawn.md) | Puts a veto check at the head of `spawn_ladder()`, before a floor's exit ladder appears. |
| [dungeon_side_room_range](seams/dungeon_side_room_range.md) | Routes the floor span of a side room through the filter chain before the uniform floor pick. |
| [dungeon_treasure_chest](seams/dungeon_treasure_chest.md) | Emits the moment a dungeon treasure chest starts its drop chain. |
| [interact_elevator_action](seams/interact_elevator_action.md) | Puts a veto check on the elevator's interaction action, the press that opens the lift menu. |
| [interact_ladder_down_action](seams/interact_ladder_down_action.md) | Puts a veto check on the ladder's descend action, before the sound and the floor change. |
| [pick_node_modifier](seams/pick_node_modifier.md) | Filters the tool modifier at the head of every pick action. |
| [chop_node_modifier](seams/chop_node_modifier.md) | Filters the tool modifier at the head of every chop action. |
| [chop_node_chopped_tree](seams/chop_node_chopped_tree.md) | Emits the moment a chop lands on a tree, the damaging hit and the felling hit alike. |
| [chop_node_chopped_stump](seams/chop_node_chopped_stump.md) | Emits the moment a chop lands on a stump or branch, the damaging hit and the breaking hit alike. |
| [pick_node_picked_rock](seams/pick_node_picked_rock.md) | Emits the moment a pick lands on a rock, the chip and the break alike. |
| [pick_node_picked_dig_site](seams/pick_node_picked_dig_site.md) | Emits the moment a dig site is successfully dug. |
| [request_board_fetch_pool](seams/request_board_fetch_pool.md) | Rewrites the request board's daily random top-up so the candidate pool and draw cap pass through a filter. |
| [request_board_fetch_pool_ready](seams/request_board_fetch_pool_ready.md) | Emits the finished request board at the tail of the daily build, final pool included. |
| [quest_complete](seams/quest_complete.md) | Emits inside `QuestLog.complete()` once the completion is validated, before the bookkeeping runs. |
| [furniture_place_guard](seams/furniture_place_guard.md) | Puts a veto check in front of every furniture placement. |
| [furniture_floor_sprite](seams/furniture_floor_sprite.md) | Filters the floor sprite as a furniture renderer is built. |
| [furniture_preview_sprite](seams/furniture_preview_sprite.md) | Filters the main sprite the furniture placement preview is about to draw. |
| [furniture_preview_floor_sprite](seams/furniture_preview_floor_sprite.md) | Filters the floor sprite the furniture placement preview is about to draw. |
| [object_interact](seams/object_interact.md) | Puts a claim-scoped override in front of every grid-object interaction. |
| [object_chest_open_guard_interact](seams/object_chest_open_guard_interact.md) | Puts a veto check on the chest interact press, just before the chest opens. |
| [object_chest_open_guard_slash](seams/object_chest_open_guard_slash.md) | Puts a veto check on the slash path's chest open, just before the chest opens. |
| [node_renderer_set_sprite](seams/node_renderer_set_sprite.md) | Filters the sprite every world node renderer is about to wear. |
| [store_item_added](seams/store_item_added.md) | Announces every shelf tap that puts an item in the shopping basket. |
| [store_basket_cost](seams/store_basket_cost.md) | Filters the basket total inside the store's price pass, guarded so only a number replaces it. |
| [store_purchase](seams/store_purchase.md) | Emits the moment a Buy press commits, after the stacks are grouped and before they are given and charged. |
| [store_stock](seams/store_stock.md) | Wraps `create_store_stock()`, the one builder every store shelf reads. |
| [store_menu_ctx_pointer](seams/store_menu_ctx_pointer.md) | Holds the StoreMenu in a framework global for the span of its constructor's `init()` call, so store hooks that fire inside it can name the menu. |
| [store_shelf_label_refresh](seams/store_shelf_label_refresh.md) | Has the StoreMenu's price pass rewrite each shelf label's price text, so a filtered price that changes while the shop is open reaches the shelf. |
| [store_tooltip_price_refresh](seams/store_tooltip_price_refresh.md) | Has the StoreMenu's price pass rewrite the open tooltip's price, so a filtered price that changes while the shop is open reaches the tooltip without a re-spawn. |
| [museum_donate_item](seams/museum_donate_item.md) | Emits the moment an item is donated to the museum. |

### Player, Actors, And Progression

| Name | Description |
| ---- | ----------- |
| [player_health_delta](seams/player_health_delta.md) | Filters the signed health delta at the top of `Ari.modify_health()`. |
| [player_stamina_delta](seams/player_stamina_delta.md) | Filters the signed stamina delta before the stamina cost modifier applies. |
| [player_essence_delta](seams/player_essence_delta.md) | Filters the signed essence delta at the top of `Ari.modify_essence()`, floored so the total never goes negative. |
| [player_gold_delta](seams/player_gold_delta.md) | Filters the signed gold delta at the top of `Ari.modify_gold()`. |
| [player_mana_delta](seams/player_mana_delta.md) | Filters the signed mana delta at the top of `Ari.modify_mana()`. |
| [player_mana_item_delta](seams/player_mana_item_delta.md) | Reroutes the mana potion's direct `set_mana` call through `modify_mana`, so item restores fire the mana filter. |
| [player_xp_delta](seams/player_xp_delta.md) | Filters the XP delta at the head of `gain_xp()`, floors the total at zero, narrows the level celebration to genuine gains, and emits the skill level-up. |
| [player_renown_delta](seams/player_renown_delta.md) | Filters the renown delta at the top of `Ari.modify_renown()`, once per pending entry at day rollover. |
| [player_incoming_damage](seams/player_incoming_damage.md) | Rewrites the player's damage drain so mods filter the final damage and its popup and flinch side effects. |
| [player_move_speed](seams/player_move_speed.md) | Filters the player's computed move speed after the status-effect multipliers. |
| [player_mount_speed](seams/player_mount_speed.md) | Filters the mounted base speed where `get_move_speed` chose it, before the shared status-effect multipliers. |
| [player_swim_speed](seams/player_swim_speed.md) | Filters the player's computed swim speed at the return of `get_swim_speed()`. |
| [player_equipment_bonus](seams/player_equipment_bonus.md) | Rewrites the equipment bonus lookup's return into a filtered return. |
| [player_max_health_item](seams/player_max_health_item.md) | Emits right after an item raises the player's base health. |
| [player_heal_vfx](seams/player_heal_vfx.md) | Puts a veto check at the head of `play_heal_vfx()`. |
| [player_pass_out](seams/player_pass_out.md) | Emits inside `pass_out()`, right after `end_day()`. |
| [player_died](seams/player_died.md) | Emits on the final death path, right after the dying scene starts. |
| [player_perk_acquired](seams/player_perk_acquired.md) | Emits at the end of `acquire_perk()`, after the perk flags, side effects, stats entry, and achievements refresh. |
| [player_perk_purchased](seams/player_perk_purchased.md) | Emits at the end of the shrine's `purchase_entry()`, after the essence is spent and the perk is acquired. |
| [renown_gains](seams/renown_gains.md) | Emits renown level and rank gains inside `set_renown()`, past its gains-only early return. |
| [player_status_effect_register](seams/player_status_effect_register.md) | Filters every status effect's fields at the top of `register()`. |
| [player_status_effect_cancel](seams/player_status_effect_cancel.md) | Emits at the head of `StatusEffectManager.cancel()`, before any lookup. |
| [player_status_effect_expired](seams/player_status_effect_expired.md) | Emits inside `update()`'s expiry branch, right after the effect is removed. |
| [fishing_should_reel](seams/fishing_should_reel.md) | Filters the Wait state's reel decision before the complete vanilla reel block. |
| [tool_targets](seams/tool_targets.md) | Filters the cells a tool use covers where the Tool state resolves them each step. |
| [tool_targets_stamina_gate](seams/tool_targets_stamina_gate.md) | Filters the cells again in the charge loop, so the stamina test counts the cells the use will cover. |
| [player_jump_attack_landing](seams/player_jump_attack_landing.md) | Filters whether the jump attack may land, once for each corner of the player's bounding box. |
| [player_jump_attack_water_exit](seams/player_jump_attack_water_exit.md) | Ends a jump attack that landed on water in the Swim state instead of Default. |
| [player_sword_swing_guard](seams/player_sword_swing_guard.md) | Puts a veto check at the top of the Sword state's next_swing(), before each swing of a combo starts. |
| [player_footstep](seams/player_footstep.md) | Emits every footstep of the player, right after the footstep kind is resolved. |
| [player_tool_attachment](seams/player_tool_attachment.md) | Filters the tool name a player animation runtime stores, right before `set_attachment()` stores it. |
| [gossip_selections](seams/gossip_selections.md) | Wraps the gossip picker so the day's NPC selection passes through a filter. |
| [npc_heart_points](seams/npc_heart_points.md) | Reroutes every villager heart-point delta through a filter before it applies. |
| [vitals_status_hud_icon](seams/vitals_status_hud_icon.md) | Filters the vitals HUD's icon for a status effect the base game cannot draw. |
| [npc_receive_gift](seams/npc_receive_gift.md) | Announces every gift the moment an NPC receives it. |
| [npc_created](seams/npc_created.md) | Emits at the end of `spawn_npc()`, after `initialize` attaches the NPC data and FSM. |
| [date_run](seams/date_run.md) | Puts a claim-scoped override in front of every player-initiated date. |
| [date_begin](seams/date_begin.md) | Guards `start_date_cutscene` inside `run_date`, after the acceptance conversation. |
| [date_cutscene](seams/date_cutscene.md) | Threads the date cutscene name through a filter and into the completion chain. |
| [date_cutscene_chain_args](seams/date_cutscene_chain_args.md) | Extends the date chain's args so the filtered cutscene name reaches the reward gate. |
| [date_cooldown](seams/date_cooldown.md) | Threads the date cooldown through a filter before the eligibility scan uses it. |
| [animal_heart_points](seams/animal_heart_points.md) | Reroutes every animal heart-point delta through a filter before it applies. |
| [animal_on_pet](seams/animal_on_pet.md) | Announces the moment the player pets an animal. |
| [animal_put_down](seams/animal_put_down.md) | Announces the moment a held animal is set back down. |
| [animal_production_gate](seams/animal_production_gate.md) | Filters the daily production gate so unhappy or baby animals can accrue and produce. |
| [animal_product_ready](seams/animal_product_ready.md) | Filters the readiness comparison after the counter increments, before the drop block. |
| [animal_breeding_result](seams/animal_breeding_result.md) | Filters the offspring roll before the fetus is stored. |
| [animal_breeding_result_gemini](seams/animal_breeding_result_gemini.md) | Filters the extra GeminiSeason offspring roll at its own push site. |
| [animal_product_drops](seams/animal_product_drops.md) | Filters the product lists after the Eggstra roll, before stats and grid drops. |
| [adoption_variant_unlocked](seams/adoption_variant_unlocked.md) | Filters the adoption menu's variant unlock read for each variant row. |
| [animal_created](seams/animal_created.md) | Emits at the end of `spawn_animal()`, after the instance is written onto the Animal struct. |
| [pet_created](seams/pet_created.md) | Rewrites `spawn_pet()` to capture the created pet instance and emit with it. |
| [combat_damage_pre](seams/combat_damage_pre.md) | Threads every enqueued hit through a damage filter before it resolves. |
| [combat_damage_resolved](seams/combat_damage_resolved.md) | Announces the outcome of every hit the receiver's resolution switch lands or blocks. |
| [combat_tarball_grid](seams/combat_tarball_grid.md) | Hands every active swing's tarball to mods before the grid pick/chop/destroy blocks read it. |
| [monster_spawn](seams/monster_spawn.md) | Intercepts `spawn_monster()` so mods can move, replace, or cancel every monster spawn. |
| [monster_death](seams/monster_death.md) | Emits the moment a monster dies, one line before its instance is destroyed. |
| [monster_step_begin](seams/monster_step_begin.md) | Emits once per monster per unpaused frame, right after the aggro update. |
| [monster_step_end](seams/monster_step_end.md) | Emits once per monster per unpaused frame, after the engine's last renderable write of the end step. |
| [monster_shroom_should_hide](seams/monster_shroom_should_hide.md) | Puts a veto check at the head of the shroom's hide decision. |
| [monster_spirit_projectile_step](seams/monster_spirit_projectile_step.md) | Puts a destroy-on-veto check into the spirit projectile's step. |
| [spells_can_cast](seams/spells_can_cast.md) | Puts an override at the head of `can_cast_spell()`. |
| [spells_cast_override](seams/spells_cast_override.md) | Puts an override at the head of `cast_spell()` that can consume the whole cast. |
| [spells_cast_done](seams/spells_cast_done.md) | Emits at the end of the engine's `cast_spell()`. |
| [spells_cost_can_cast](seams/spells_cost_can_cast.md) | Filters the mana-cost read inside `can_cast_spell()`'s mana check. |
| [spells_cost_menu](seams/spells_cost_menu.md) | Filters the mana-cost read behind the spellcasting menu's cost display and renders it at quarter granularity. |
| [spells_cost_fsm_loop](seams/spells_cost_fsm_loop.md) | Filters the mana deduction in the player's looping cast state. |
| [spells_cost_fsm_default](seams/spells_cost_fsm_default.md) | Filters the mana deduction in the player's default cast state. |
| [fsm_transition](seams/fsm_transition.md) | Filters every executed shared-FSM state transition through one funnel. |

### Items And Crafting

| Name | Description |
| ---- | ----------- |
| [items_give](seams/items_give.md) | Routes every item grant through a struct filter at the head of the engine's one give-item entry point. |
| [items_use_guard](seams/items_use_guard.md) | Puts a veto check in front of every item use, right after the LiveItem coercion. |
| [items_consumed](seams/items_consumed.md) | Announces every item the player eats, right after the stat is recorded. |
| [items_dropped](seams/items_dropped.md) | Announces every drop before the items spawn into the world. |
| [inventory_trash_button](seams/inventory_trash_button.md) | Announces a journal-inventory trash tap while the slot still holds the item. |
| [storage_trash_button](seams/storage_trash_button.md) | Announces a chest trash tap while the slot still holds the item. |
| [archaeology_dig_artifact](seams/archaeology_dig_artifact.md) | Wraps the artifact roll so every dig spot's yield passes through a filter. |
| [items_treasure_distribution_none](seams/items_treasure_distribution_none.md) | Filters the treasure roll's empty exit so mods can inject a drop where there was none. |
| [items_treasure_distribution_result](seams/items_treasure_distribution_result.md) | Filters the treasure roll's rolled result on its way out. |
| [factory_product_drops](seams/factory_product_drops.md) | Gathers a factory's rolled products into one array and filters it before the first drop. |
| [factory_request_gate](seams/factory_request_gate.md) | Filters each request entry's eligibility inside a factory's request roll. |
| [fish_chest_table_lookup](seams/fish_chest_table_lookup.md) | Resolves an opened chest's loot table, and announces the open before the drops. |
| [items_infusion_generate](seams/items_infusion_generate.md) | Puts a veto check in front of a recipe's infusion generation. |
| [items_infusion_chance](seams/items_infusion_chance.md) | Filters the infusion roll chance in `craft_into()`, hoisted out of the roll condition before `chance_percent` consumes it. |
| [item_display_description](seams/item_display_description.md) | Wraps the item-description getter, the string the tooltip body actually renders. |
| [items_store_price](seams/items_store_price.md) | Wraps `LiveItem.store_value()` so every buy-side price lookup is filterable. |
| [crafting_max_crafts](seams/crafting_max_crafts.md) | Puts an override in front of the craft-count ceiling before the engine computes it. |
| [crafting_pay_component_costs](seams/crafting_pay_component_costs.md) | Puts a veto check in front of a recipe's material payment. |
| [crafting_component_count](seams/crafting_component_count.md) | Filters every crafting cost read by wrapping the component-count resolver. |

### UI, Text, And Presentation

| Name | Description |
| ---- | ----------- |
| [ui_menu_opened](seams/ui_menu_opened.md) | Emits the moment the anchor spawns a menu onto `open_menus`. |
| [ui_menu_closed_drain](seams/ui_menu_closed_drain.md) | Emits when the per-frame drain removes a free-requested menu. |
| [ui_menu_closed_shutdown](seams/ui_menu_closed_shutdown.md) | Emits per menu as the anchor shuts down and closes everything. |
| [ui_toolbar_refreshed](seams/ui_toolbar_refreshed.md) | Emits at the tail of `ToolbarMenu.update()`, after the slots re-resolve from the inventory. |
| [ui_vitals_refreshed](seams/ui_vitals_refreshed.md) | Emits at the tail of `VitalsMenu.refresh_statuses()`, after the status icon strip rebuilds. |
| [ui_crafting_refreshed](seams/ui_crafting_refreshed.md) | Emits at the tail of `CraftingMenu.select_category()`, after the recipe grid and scroller rebuild. |
| [ui_toolbar_tick](seams/ui_toolbar_tick.md) | Emits every toolbar tick, between the subscriber pull and press-and-hold processing. |
| [ui_draw_gui](seams/ui_draw_gui.md) | Emits on every GUI draw, right after the anchor draws the UI. |
| [ui_hud_should_show](seams/ui_hud_should_show.md) | Wraps `hud_should_show()` so mods get the last word on HUD visibility. |
| [ui_item_icon_live_item](seams/ui_item_icon_live_item.md) | Wraps `LiveItem.get_ui_icon()` so every item icon lookup is filterable. |
| [ui_item_icon_obj_item_world](seams/ui_item_icon_obj_item_world.md) | Filters the world-drop item sprite and computes the outline its companion draws. |
| [obj_item_outline_sprite](seams/obj_item_outline_sprite.md) | Reroutes the world-item outline draw to the outline its sibling seam computes. |
| [ui_item_node_set_to_item](seams/ui_item_node_set_to_item.md) | Hands every populated UI item node to mods, right after its icon is set. |
| [ui_item_node_crafting_menu](seams/ui_item_node_crafting_menu.md) | Hands each crafting-grid icon node to mods as the menu builds. |
| [ui_button_sprites](seams/ui_button_sprites.md) | Puts a filter on each built button sprite set before it enters the cache. |
| [ui_spawn_tutorial_guard](seams/ui_spawn_tutorial_guard.md) | Puts a veto check at the head of `spawn_tutorial()`. |
| [ui_backplate_sprite_mines](seams/ui_backplate_sprite_mines.md) | Routes the mines menu backplate sprite through a filter on dungeon room start. |
| [ui_backplate_sprite_spell_card](seams/ui_backplate_sprite_spell_card.md) | Routes each spell card's backplate sprite through a filter. |
| [ui_preset_popup_layout](seams/ui_preset_popup_layout.md) | Rebuilds the preset popup's layout constants through a filter each time the popup body is generated. |
| [ui_relationship_row_built](seams/ui_relationship_row_built.md) | Hands each finished NPC row to mods as the relationships journal builds its list. |
| [ui_eod_calendar_events](seams/ui_eod_calendar_events.md) | Filters the end-of-day calendar's event List between its gathering and the row build. |
| [ui_eod_notification_custom_entry](seams/ui_eod_notification_custom_entry.md) | Adds the row builder's default branch so an entry added by a filter declares its own key, icon, and NPCs. |
| [ui_shrine_entry_is_acquired](seams/ui_shrine_entry_is_acquired.md) | Wraps the shrine menu's `entry_is_acquired()` so mods get the last word on whether an entry counts as bought. |
| [ui_journal_portrait_npc_polaroid](seams/ui_journal_portrait_npc_polaroid.md) | Routes the NPC polaroid's portrait through a filter. |
| [ui_journal_portrait_gossip_card](seams/ui_journal_portrait_gossip_card.md) | Routes each gossip card's portrait through a filter as the card is built. |
| [ui_journal_portrait_gossip_reveal](seams/ui_journal_portrait_gossip_reveal.md) | Routes the portrait the gift sequence puts on the picked gossip card through a filter. |
| [dialogue_play_guard](seams/dialogue_play_guard.md) | Puts a veto check at the head of `play_conversation()`. |
| [dialogue_path](seams/dialogue_path.md) | Rebuilds `play_conversation()`'s four arguments through the `dialogue.path` filter. |
| [dialogue_line](seams/dialogue_line.md) | Filters each localized dialogue line before the textbox shows it. |
| [dialogue_speaker](seams/dialogue_speaker.md) | Filters the just-built textbox speaker before it is assigned. |
| [dialogue_speaker_ctx_arg](seams/dialogue_speaker_ctx_arg.md) | Threads the ConversationDriver into the initial Speaker action so `dialogue.speaker`'s ctx is filled from line one. |
| [dialogue_npc_blip](seams/dialogue_npc_blip.md) | Filters an NPC speaker's blip sound right after the default lookup. |
| [dialogue_romance_prompt_guard](seams/dialogue_romance_prompt_guard.md) | Puts a veto check beside the vanilla marriage lock as a pink prompt is styled. |
| [dialogue_conversation_finished](seams/dialogue_conversation_finished.md) | Emits at the end of `finish_conversation()`, after the end actions, the textbox close, and the state write. |
| [audio_play_guard](seams/audio_play_guard.md) | Puts a veto check at the head of the engine's one sound entry point. |
| [audio_music_selector](seams/audio_music_selector.md) | Puts a filter on the dungeon biome music track as the scene selector picks it. |
| [input_check_value_id](seams/input_check_value_id.md) | Puts a filter on the input id at the head of the engine's input value lookup. |
| [input_take_press](seams/input_take_press.md) | Puts a veto between an interaction's pressed read and the interaction running. |

### Engine Fixes And The Call Rewrite

Hook-less edits the catalog also carries:

| Name | Kind | Description |
| ---- | ---- | ----------- |
| [game_step_begin_installs](seams/game_step_begin_installs.md) | engine fix | Installs the MMAPI per-frame drain at the top of the game's `step_begin`, the framework's lifecycle root. |
| [tarball_chop_burn_flag](seams/tarball_chop_burn_flag.md) | engine fix | Passes the tarball's real fire flag to its grid chop, so non-fire chops stop being burn-throttled by stump/fruit-tree iframes. |
| [max_crafts_zero_component](seams/max_crafts_zero_component.md) | engine fix | Skips zero-cost components in the craft-ceiling loop, mirroring the zero guard the duration branch already has. |
| [fish_chest_item_use](seams/fish_chest_item_use.md) | engine fix | Lets a fiddle item declaring `fish_chest` take `ItemUse.OpenChest`, carrying its loot-table key on the prototype. |
| [fish_chest_custom_rarity](seams/fish_chest_custom_rarity.md) | engine fix | Makes an unknown chest rarity a no-op in the fishing distribution build instead of a Setup crash. |
| [customization_color_popup_scrollable](seams/customization_color_popup_scrollable.md) | engine fix | Wraps the customization colour popup's swatch grid in a capped-height scroller when it exceeds 7 rows, so LUTs widened past the vanilla colour count stay on-screen. |
| [pet_appearance_popup_scrollable](seams/pet_appearance_popup_scrollable.md) | engine fix | Wraps the pet "Select an Appearance" variant grid in the same capped-height scroller when it exceeds 7 rows, so pet-skin mods that add many variants stay on-screen. |
| [store_pet_cosmetic_entry](seams/store_pet_cosmetic_entry.md) | engine fix | Lets a store stock entry declaring `pet_cosmetic` sell a pet cosmetic set, validated against the merged set list at Setup. |
| [recipe_items_factory](seams/recipe_items_factory.md) | engine fix | Adds a list form to the recipe component factory, an Item component that stores the first id as `item_id` and the full list as `item_ids`. |
| [recipe_items_parse](seams/recipe_items_parse.md) | engine fix | Parses a recipe component's `items` list into the factory's list form, resolving names through the same lookup as `item`. |
| [recipe_items_fulfillment](seams/recipe_items_fulfillment.md) | engine fix | Sums a list component's stock across every listed id, in the player's inventory and in each crafting chest. |
| [recipe_items_payment](seams/recipe_items_payment.md) | engine fix | Drains a list component's cost across the listed ids in order, the player's inventory first and then each crafting chest. |
| [recipe_tag_display](seams/recipe_tag_display.md) | engine fix | Lets the crafting menu draw a `tag` component with the first tagged prototype's icon and the shared has/needs count block. |
| [recipe_tag_fulfillment](seams/recipe_tag_fulfillment.md) | engine fix | Counts a `tag` component's stock through the inventory's own tag helper, in the player's inventory and in each crafting chest, replacing a branch that threw. |
| [recipe_tag_payment](seams/recipe_tag_payment.md) | engine fix | Pays a `tag` component's quantity-scaled cost through the inventory's own tag helper, the player's inventory first and then each crafting chest. |
| [recipe_tag_popup](seams/recipe_tag_popup.md) | engine fix | Lets the popup that announces a learned recipe draw a `tag` component with the first tagged prototype's icon, so a recipe with nothing but `tag` entries no longer leaves its ingredient row empty. |
| [recipe_tag_perk_return](seams/recipe_tag_perk_return.md) | engine fix | Skips the crafting menu's ingredient return when a recipe has no Item component to return, instead of building an item from an empty list. |
| [monster_status_overlay](seams/monster_status_overlay.md) | engine fix | Sets the flat draw kind on the monster status overlay and defaults status particles on, matching the hit flash `setup_white_vfx` builds the same way. |
| [save_load_used_objects_tolerance](seams/save_load_used_objects_tolerance.md) | engine fix | An unknown object name in the daily used-objects flags is skipped instead of aborting the load. |
| [save_load_renown_list_tolerance](seams/save_load_renown_list_tolerance.md) | engine fix | Keeps dropped renown entries out of the pending list the end-of-day processor walks. |
| [save_load_renown_item_tolerance](seams/save_load_renown_item_tolerance.md) | engine fix | A pending museum donation of an unknown item is dropped with a warn instead of aborting the load. |
| [save_load_pet_items_tolerance](seams/save_load_pet_items_tolerance.md) | engine fix | Unknown items queued on the pet are dropped with a warn instead of aborting the load. |
| [save_load_blueprint_node_tolerance](seams/save_load_blueprint_node_tolerance.md) | engine fix | A construction node for an unknown blueprint is skipped with a warn instead of aborting the load. |
| [save_load_infusion_tolerance](seams/save_load_infusion_tolerance.md) | engine fix | An item's unknown infusion is dropped with a warn instead of aborting the load. |
| [save_load_animal_variant_tolerance](seams/save_load_animal_variant_tolerance.md) | engine fix | A barn/coop animal's unknown variant falls back to its kind's first variant instead of crashing during gameplay. |
| [save_load_mount_variant_tolerance](seams/save_load_mount_variant_tolerance.md) | engine fix | The mount's unknown variant falls back to its kind's first variant instead of crashing during gameplay. |
| [save_load_props_tolerance](seams/save_load_props_tolerance.md) | engine fix | A props entry for an unknown location is dropped with a warn instead of aborting the load. |
| [save_load_song_override_tolerance](seams/save_load_song_override_tolerance.md) | engine fix | A song override keyed to an unknown location is skipped instead of aborting the load. |
| [save_load_last_bed_tolerance](seams/save_load_last_bed_tolerance.md) | engine fix | A last bed in an unknown location is dropped with a warn instead of aborting the load. |
| [save_load_save_position_setup_tolerance](seams/save_load_save_position_setup_tolerance.md) | engine fix | A save position in an unknown location places Ari at the home safe spot instead of crashing before the load begins. |
| [save_load_save_position_tolerance](seams/save_load_save_position_tolerance.md) | engine fix | A save position in an unknown location is dropped with a warn instead of aborting the load. |
| [save_load_npc_location_tolerance](seams/save_load_npc_location_tolerance.md) | engine fix | An NPC saved in an unknown location is flagged with a warn instead of aborting the load. |
| [save_load_npc_location_fallback](seams/save_load_npc_location_fallback.md) | engine fix | Sends an NPC flagged by the location half to Aldaria on the basement schedule, the engine's own recovery for a lost schedule. |
| [save_load_dyn_grid_tolerance](seams/save_load_dyn_grid_tolerance.md) | engine fix | A building interior in an unknown location is left as an empty slot, and the building that owned it is removed unless animals are housed in it, instead of aborting the load. |
| [save_load_grid_file_guard](seams/save_load_grid_file_guard.md) | engine fix | A serializable location with no grid file in the save takes the first time setup path instead of aborting the load. |
| [save_load_lost_items_relocate](seams/save_load_lost_items_relocate.md) | engine fix | Lost items of a dropped building interior are left on the floor at its building's position, and lost items left in an unknown location are moved to Town beside the Lost and Found box, instead of being forgotten. |
| [save_load_unknown_object_retention](seams/save_load_unknown_object_retention.md) | engine fix | Items stored in an unknown object, and furniture on top of it, are left on the floor at its position instead of being forgotten. |
| [save_load_unplaced_object_retention](seams/save_load_unplaced_object_retention.md) | engine fix | Furniture that can no longer be placed, the items stored in it, and furniture on top of it are left on the floor at its position instead of being forgotten. |
| [save_load_former_storage_retention](seams/save_load_former_storage_retention.md) | engine fix | Items stored in furniture that no longer has a chest or a factory are left on the floor at its position instead of being forgotten. |
| [save_load_former_tabletop_retention](seams/save_load_former_tabletop_retention.md) | engine fix | Furniture on top of a piece that no longer has a tabletop, and the items stored in that furniture, are left on the floor at the piece's position instead of being forgotten. |
| [save_load_chest_size_tolerance](seams/save_load_chest_size_tolerance.md) | engine fix | Items in the extra slots of a chest saved larger than its prototype are left on the floor at its position instead of aborting the load. |
| [save_load_dropped_interior_retention](seams/save_load_dropped_interior_retention.md) | engine fix | Items stored in a dropped building interior, and its furniture, are left on the floor at its building's position instead of being forgotten. |
| [save_load_retention_spill](seams/save_load_retention_spill.md) | engine fix | Moves the items parked by the retention fixes onto each grid's lost items once the saved lists are in place. |
| [save_load_npc_outfit_tolerance](seams/save_load_npc_outfit_tolerance.md) | engine fix | An NPC saved in an unknown outfit is given the season's outfit with a warn instead of aborting the load. |
| [game_stats_seed_on_load](seams/game_stats_seed_on_load.md) | engine fix | Seeds the per-name game-stats structs on every load, so content added after a save was written cannot crash its first stats increment. |
| [eod_intro_fade_cancel](seams/eod_intro_fade_cancel.md) | engine fix | Keeps the end-of-day menu's intro fade-in chain in a field and clears the field when it fires, so a Next Day tap that lands before the fade-in starts can cancel it. |
| [eod_prep_cancels_intro_fade](seams/eod_prep_cancels_intro_fade.md) | engine fix | Cancels the stored intro fade-in chain when the player commits to the end of the day, so a tap during the black transition no longer strands the sequence waiting on `is_out()`. |
| [held_item_modifier_scale](seams/held_item_modifier_scale.md) | engine fix | Scales the held item's frame offset and sprite origin by the player animation runtime's `scale` field on the modifier animation path, so the item stays in place at any scale instead of only at 1. |
| [held_item_base_scale](seams/held_item_base_scale.md) | engine fix | Scales the held item's frame offset and sprite origin by the player animation runtime's `scale` field on the base animation path, matching the x axis the engine already scales. |
| [title_momi_version](seams/title_momi_version.md) | engine fix | Labels the title screen with the MOMI release that built the archive, one row above the version line the engine already draws there. |
| [save_load_failure_report](seams/save_load_failure_report.md) | engine fix | Logs the error a save load threw, with the engine's backtrace, ahead of the invalid save popup and the return to the title screen. |
| [local_get_dispatch](seams/local_get_dispatch.md) | call rewrite | Reroutes every direct GML `local_get()` call through the framework's localisation wrapper, feeding `local.get` and `local.missing`. |

## Extension Points

The catalog also declares the enums a mod registration can grow. Each point has its own page under `docs/MMAPI/extensions/`.

| Name | Enum | Description |
| ---- | ---- | ----------- |
| [status_effect](extensions/status_effect.md) | `StatusEffectId` | Adds a `StatusEffectId` member for each registered custom status effect. |

## Growing The Catalog

Hooks exist because real mods needed them. If nothing here covers your case, first check whether a direct engine call or a registered tick can do it. See [Calling The Engine Directly](API_REFERENCE.md#calling-the-engine-directly) and [Prove A New Hook Is Needed](SEAMS.md#1-prove-a-new-hook-is-needed).

For a request, describe the game moment and what your mod should be able to observe, change, block, or replace. For a contribution, the [Seam Authoring Reference](SEAMS.md#authoring-a-hook-and-seam) covers the catalog schema, template and text forms, locators, generated ops, dependencies, verification commands, and matching documentation work.
