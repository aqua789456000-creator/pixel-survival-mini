# Pixel Survival Mini — Public Architecture & Swarm Contracts (`CONTRACTS.md`)

> **SINGLE SOURCE OF TRUTH**: All Swarm workers MUST follow every ID, signal signature, method contract, asset filename, and directory ownership rule in this file verbatim. Never invent alternative IDs, signal names, or dictionary keys. Only the Coordinator may modify this file.

---

## 1. Project Root & Directory Ownership Boundaries

- **Project Root**: `/home/antigravity/pixel-survival-mini` (`res://` inside Godot 4.3).
- **Locked Base Files (Read-Only for all Wave 1 workers)**:
  - `project.godot`
  - `docs/CONTRACTS.md`
  - `.agent/rules/project-rules.md`
  - `data/items.json`, `data/recipes.json`, `data/monsters.json`, `data/quests.json`
  - `scripts/autoload/EventBus.gd`, `scripts/autoload/DataRegistry.gd`, `scripts/autoload/AudioManager.gd`
- **Exclusive Worker Ownership**:
  - **`@art-audio`**: `tools/*` (`gen_assets.py`, `gen_sfx.py`, `sfx_preview.html`) and `assets/{sprites,audio}/*`
  - **`@combat-entities`**: `scripts/entities/*` and `scenes/entities/*`
  - **`@craft-save`**: `scripts/systems/*` (`InventoryManager.gd`, `CraftingEngine.gd`, `QuestManager.gd`, `SaveManager.gd`)
  - **`@worlds-ui`**: `scripts/worlds/*`, `scenes/worlds/*`, `scripts/ui/*`, `scenes/ui/*`, and `scenes/Main.tscn`
  - **`@verifier`**: `tests/*`

---

## 2. Display, Physics Layers & Input Actions (Pre-configured in `project.godot`)

### Display & Pixel Rendering
- Base viewport: `480 x 270` (`window` override `960 x 540`), Stretch Mode `viewport`, Scale Mode `integer`, Texture Filter `Nearest`.

### 2D Physics Collision Layers
| Layer # | Bitmask Value | Name | Used By |
| :--- | :--- | :--- | :--- |
| Layer 1 | `1` (`1 << 0`) | `Terrain` | Static ground, platforms, one-way platforms, `PlacedWall` |
| Layer 2 | `2` (`1 << 1`) | `Player` | `Player` (`CharacterBody2D`) |
| Layer 3 | `4` (`1 << 2`) | `Monster` | Small monsters & `BossVenomKing` |
| Layer 4 | `8` (`1 << 3`) | `ResourceLoot` | `ResourceNode` (harvestables) & `LootDrop` (pickups) |
| Layer 5 | `16` (`1 << 4`) | `InteractPortal` | NPC talk zones & Map portals |

### Input Map Actions (Guaranteed by `EventBus` & `project.godot`)
| Action Name | Default Keys / Buttons | Purpose |
| :--- | :--- | :--- |
| `move_left` | `A`, `Left Arrow` | Walk left |
| `move_right` | `D`, `Right Arrow` | Walk right |
| `move_down` | `S`, `Down Arrow` | Drop through one-way platforms (with `jump` or down hold) |
| `jump` | `W`, `Up Arrow`, `Space` | Jump |
| `attack` | `J`, `Mouse Left` | Use active hotbar item (swing tool/weapon, drink potion, place wall, open combo book) |
| `interact` | `E`, `F` | Interact with nearby NPC or Portal |
| `inventory` | `I`, `B`, `Tab` | Toggle Inventory & Combination Crafting modal |
| `return_town` | `H` | Instant recall to `pixel_town` |
| `pause` | `Escape` | Close open modal or toggle Pause / Save & Quit menu |
| `hotbar_1`..`hotbar_5` | `1`, `2`, `3`, `4`, `5` | Select active hotbar slot index `0`..`4` |

---

## 3. Canonical IDs

### 3.1 Item IDs (`data/items.json` — 18 items total)
- **Tools (`category: "tool"`)**:
  - `wood_axe` (`tool_type: "axe"`, `power: 6`)
  - `wood_pickaxe` (`tool_type: "pickaxe"`, `power: 6`)
- **Weapons (`category: "weapon"`)**:
  - `wood_sword` (`attack: 6`, `poison_dps: 0`)
  - `stone_sword` (`attack: 12`, `poison_dps: 0`)
  - `venom_blade` (`attack: 22`, `poison_dps: 4`, `poison_duration: 3.0`)
- **Armor (`category: "armor"`)**:
  - `wood_shield` (`defense: 3`)
- **Materials (`category: "material"`)**:
  - `wood`, `stone`, `herb`, `jelly`, `beetle_shell`, `venom_fang`, `iron_ore`, `boss_core`
- **Consumables / Placeables / Crafting Specials**:
  - `wood_wall` (`category: "placeable"`, places defensive wall & used for Quest 1)
  - `hp_potion` (`category: "consumable"`, `heal_amount: 35`)
  - `combo_scroll` (`category: "special"`, `+0.35` crafting success bonus when placed in scroll slot, consumed on craft)
  - `combo_book_1` (`category: "book"`, unlocks recipe list view & grants `+0.50` success bonus when crafting from book; **not** consumed)

### 3.2 Monster IDs (`data/monsters.json` — 4 monsters)
- `green_slime` (Grasslands, bounce AI, drops `jelly`)
- `grass_beetle` (Grasslands, patrol/charge AI, drops `beetle_shell`, `stone`)
- `venom_slime` (Darklands, fast bounce + applies 3s poison, drops `venom_fang`, `jelly`)
- `venom_king_boss` (Darklands Boss, `is_boss: true`, high jump slam + periodic summon of 1 `venom_slime`, drops `boss_core`, `venom_fang`)

### 3.3 Resource Node Types (5 types supported by `ResourceNode.tscn`)
| `resource_type` | Sprite | Required `tool_type` | Max HP | Drops |
| :--- | :--- | :--- | :--- | :--- |
| `"tree"` | `res_tree.png` | `"axe"` | `18` | `wood` (1..2) |
| `"poison_tree"` | `res_poison_tree.png` | `"axe"` | `24` | `wood` (2..3) |
| `"rock"` | `res_rock.png` | `"pickaxe"` | `20` | `stone` (1..2) |
| `"iron_rock"` | `res_iron_rock.png` | `"pickaxe"` | `32` | `iron_ore` (1..2), `stone` (0..1) |
| `"herb"` | `res_herb.png` | `"any"` (any tool/weapon/hand) | `6` | `herb` (1..2) |

### 3.4 Map IDs (3 maps)
- `pixel_town` (`res://scenes/worlds/PixelTown.tscn`)
- `grasslands` (`res://scenes/worlds/Grasslands.tscn`)
- `darklands` (`res://scenes/worlds/Darklands.tscn`)

### 3.5 Quest & NPC IDs (`data/quests.json`)
- `npc_guide` ("生存导师") -> `quest_wood_wall`: Turn in `wood_wall` x1 -> Reward `50` coins + `hp_potion` x2.
- `npc_miffie` ("米菲 Miffie") -> `quest_slime_jelly`: Turn in `jelly` x10 -> Reward `combo_book_1` x1 + `100` coins.
- `npc_merchant` ("杂货商人") -> Shop (buys any item for `sell_price`, sells `hp_potion`, `combo_scroll`, `wood`, `stone`).

---

## 4. Asset File Contracts (`@art-audio`)

### 4.1 Sprites (`res://assets/sprites/` — PNG, RGBA, Endesga-32 palette, crisp 1px pixel art, NO anti-aliasing blur)
- **Tiles (`16x16`)**:
  - `tile_town_stone.png`, `tile_grass_top.png`, `tile_dirt.png`, `tile_wood_platform.png`
  - `tile_dark_top.png`, `tile_dark_rock.png`, `tile_dark_platform.png`
- **Town & Portals**:
  - `prop_town_house.png` (`64x48`)
  - `portal_grass.png` (`32x48`), `portal_dark.png` (`32x48`), `portal_town.png` (`32x48`)
- **Resource & Placeable Props**:
  - `res_tree.png` (`32x48`), `res_poison_tree.png` (`32x48`), `res_rock.png` (`24x24`), `res_iron_rock.png` (`24x24`), `res_herb.png` (`16x16`), `placed_wood_wall.png` (`16x32`)
- **Characters, NPCs & Monsters**:
  - `player_sheet.png` (`128x32`: 4 frames of `32x32` -> 0: idle, 1: walk_a, 2: walk_b/jump, 3: swing)
  - `npc_guide.png` (`32x32`), `npc_miffie.png` (`32x32`), `npc_merchant.png` (`32x32`)
  - `mob_green_slime_sheet.png` (`128x32`: 4 frames of `32x32`)
  - `mob_grass_beetle_sheet.png` (`128x32`: 4 frames of `32x32`)
  - `mob_venom_slime_sheet.png` (`128x32`: 4 frames of `32x32`)
  - `boss_venom_king_sheet.png` (`256x64`: 4 frames of `64x64`)
- **18 Item Icons (`16x16` each, `icon_<item_id>.png`)**:
  - `icon_wood_axe.png`, `icon_wood_pickaxe.png`, `icon_wood_sword.png`, `icon_stone_sword.png`, `icon_venom_blade.png`, `icon_wood_shield.png`, `icon_wood.png`, `icon_stone.png`, `icon_herb.png`, `icon_jelly.png`, `icon_beetle_shell.png`, `icon_venom_fang.png`, `icon_iron_ore.png`, `icon_boss_core.png`, `icon_wood_wall.png`, `icon_hp_potion.png`, `icon_combo_scroll.png`, `icon_combo_book_1.png`

### 4.2 Retro 8-bit Audio (`res://assets/audio/<sfx_id>.wav` — 11 PCM WAV files, 22050Hz or 44100Hz 16-bit mono)
- `sfx_swing.wav`, `sfx_chop.wav`, `sfx_mine.wav`, `sfx_hit_mob.wav`, `sfx_player_hurt.wav`, `sfx_slime_jump.wav`, `sfx_pickup.wav`, `sfx_craft_ok.wav`, `sfx_craft_fail.wav`, `sfx_quest_done.wav`, `sfx_ui_click.wav`

---

## 5. Autoload Singletons & Exact GDScript API Contracts

### 5.1 `EventBus` (`res://scripts/autoload/EventBus.gd` — Locked)
```gdscript
signal player_hp_changed(current_hp: int, max_hp: int)
signal player_damaged(amount: int, current_hp: int, max_hp: int)
signal player_poison_changed(is_poisoned: bool)
signal player_died()
signal resource_harvested(resource_type: String, world_pos: Vector2)
signal monster_killed(monster_id: String, world_pos: Vector2)
signal boss_hp_changed(boss_name: String, current_hp: int, max_hp: int, visible_bar: bool)
signal item_picked_up(item_id: String, amount: int)
signal inventory_changed()
signal hotbar_selection_changed(slot_index: int)
signal craft_attempted(success: bool, result_item_id: String, final_rate: float)
signal combo_book_opened()
signal npc_interacted(npc_id: String)
signal quest_updated(quest_id: String, new_state: String)
signal toast_requested(message: String)
signal scene_change_requested(map_id: String)
signal game_save_requested()
signal game_loaded()
```

### 5.2 `DataRegistry` (`res://scripts/autoload/DataRegistry.gd` — Locked)
- `get_item(item_id: String) -> Dictionary` (empty `{}` if invalid)
- `get_all_items() -> Dictionary`
- `get_recipes() -> Array` (Array of recipe Dictionaries)
- `get_monster(monster_id: String) -> Dictionary`
- `get_quest(quest_id: String) -> Dictionary`
- `get_all_quests() -> Dictionary`
- `get_item_icon_path(item_id: String) -> String` (`"res://assets/sprites/icon_%s.png" % item_id`)

### 5.3 `AudioManager` (`res://scripts/autoload/AudioManager.gd` — Locked)
- `play_sfx(sfx_id: String, pitch_Override: float = -1.0) -> void`
  - Uses an 8-channel `AudioStreamPlayer` pool; automatically applies pitch randomization (`0.92..1.08` etc.) on combat/harvest/jump/pickup sounds unless `pitch_Override > 0.0`. Safe no-op in `--headless` or if `.wav` does not exist yet.

### 5.4 `InventoryManager` (`res://scripts/systems/InventoryManager.gd` — Implemented by `@craft-save`)
- Constants: `HOTBAR_SIZE = 5`, `BAG_SIZE = 24`, `TOTAL_SLOTS = 29` (indices `0..4` are hotbar 1..5; indices `5..28` are backpack).
- Slot dictionary format: `{"item_id": String, "count": int}` or `{}` when empty.
- Armor slot: `armor_slot: Dictionary` (`{"item_id": "wood_shield", "count": 1}` or `{}`).
- Currency: `coins: int` (starts at `20`), `active_hotbar_index: int` (`0..4`).
- New game starter loadout (`reset_to_starter()`):
  - Slot 0: `wood_axe` x1, Slot 1: `wood_pickaxe` x1, Slot 2: `hp_potion` x2, `coins = 20`.
- Required public methods:
  - `reset_to_starter() -> void`
  - `add_item(item_id: String, amount: int = 1) -> int` (returns leftover count that couldn't fit; `0` if all added; emits `EventBus.inventory_changed`)
  - `remove_item(item_id: String, amount: int = 1) -> bool` (returns `true` if player had enough and removed; emits `EventBus.inventory_changed`)
  - `has_item(item_id: String, amount: int = 1) -> bool`
  - `count_item(item_id: String) -> int`
  - `get_slot(index: int) -> Dictionary`
  - `set_slot(index: int, slot_data: Dictionary) -> void`
  - `swap_slots(index_a: int, index_b: int) -> void`
  - `set_active_hotbar(index: int) -> void` (clamps `0..4`, emits `EventBus.hotbar_selection_changed`)
  - `get_active_item_id() -> String` (returns `""` if active hotbar slot is empty)
  - `get_active_item_def() -> Dictionary`
  - `equip_armor_from_slot(slot_index: int) -> bool`
  - `unequip_armor() -> bool`
  - `get_armor_item_id() -> String`
  - `get_total_defense() -> int` (returns `3` when `wood_shield` is equipped, else `0`)
  - `add_coins(amount: int) -> void`
  - `spend_coins(amount: int) -> bool`
  - `buy_item(item_id: String, amount: int = 1) -> bool`
  - `sell_item(item_id: String, amount: int = 1) -> bool`
  - `serialize() -> Dictionary` / `deserialize(data: Dictionary) -> void`

### 5.5 `CraftingEngine` (`res://scripts/systems/CraftingEngine.gd` — Implemented by `@craft-save`)
- Order-independent 2-slot combination rules matching *Pixel Survival Game 2*:
  - `preview_combination(item_a: String, item_b: String, use_scroll: bool = false, use_book: bool = false) -> Dictionary`:
    - If no recipe matches `{item_a, item_b}` (order-insensitive):
      returns `{"known": false, "recipe_id": "", "result_id": "", "result_count": 0, "base_rate": 0.0, "final_rate": 0.0, "label": "Unknown"}`
    - If matched:
      `final_rate = clampf(base_rate + (0.35 if use_scroll else 0.0) + (0.50 if use_book else 0.0), 0.0, 1.0)`
      returns `{"known": true, "recipe_id": ..., "result_id": ..., "result_count": ..., "base_rate": ..., "final_rate": final_rate, "label": item_name}`
  - `attempt_craft(item_a: String, item_b: String, use_scroll: bool = false, use_book: bool = false, rng: RandomNumberGenerator = null) -> Dictionary`:
    - Validates `InventoryManager` has required ingredients (note: if `item_a == item_b`, requires count >= 2 of that item!), plus `combo_scroll` x1 if `use_scroll`, plus `combo_book_1` x1 if `use_book`.
    - If invalid or unknown recipe, returns `{"valid": false, "success": false, "result_id": "", "final_rate": 0.0, "reason": "..."}` without consuming items.
    - Consumes `item_a` (x1) and `item_b` (x1), and consumes `combo_scroll` (x1) if `use_scroll == true` (`combo_book_1` is NEVER consumed).
    - Rolls `[0.0, 1.0) < final_rate`. On success: adds `result_id` (`result_count`) to `InventoryManager`, plays `sfx_craft_ok`. On failure: plays `sfx_craft_fail`.
    - Emits `EventBus.craft_attempted(success, result_id, final_rate)` and returns `{"valid": true, "success": success, "result_id": result_id, "result_count": result_count, "final_rate": final_rate}`.
  - `get_book_recipes(book_id: String = "combo_book_1") -> Array` (returns all recipes unlocked in `combo_book_1`).

### 5.6 `QuestManager` (`res://scripts/systems/QuestManager.gd` — Implemented by `@craft-save`)
- Quest states: `"not_started"`, `"active"`, `"completed"`.
- Required methods:
  - `reset_quests() -> void`
  - `get_quest_state(quest_id: String) -> String`
  - `accept_quest(quest_id: String) -> bool`
  - `can_complete_quest(quest_id: String) -> bool`
  - `try_complete_quest(quest_id: String) -> Dictionary` (checks required item & count in `InventoryManager`, removes required items, grants reward coins & reward items, plays `sfx_quest_done`, emits `EventBus.quest_updated(quest_id, "completed")`, returns `{"success": bool, "message": String}`)
  - `get_quest_for_npc(npc_id: String) -> Dictionary`
  - `serialize() -> Dictionary` / `deserialize(data: Dictionary) -> void`

### 5.7 `SaveManager` (`res://scripts/systems/SaveManager.gd` — Implemented by `@craft-save`)
- Default save path: `"user://savegame.json"` (supports optional custom path parameter for unit tests!).
- Required methods:
  - `has_save(path: String = "user://savegame.json") -> bool`
  - `save_game(path: String = "user://savegame.json") -> bool` (atomic write via temp file `path + ".tmp"` then rename/replace; stores `version`, `inventory`, `quests`, `player_hp`, `current_map`)
  - `load_game(path: String = "user://savegame.json") -> bool` (restores `InventoryManager`, `QuestManager`, emits `EventBus.game_loaded()`)
  - `delete_save(path: String = "user://savegame.json") -> void`

---

## 6. Cross-Scene Contracts (`@combat-entities` <-> `@worlds-ui`)

`@combat-entities` MUST expose these exact scenes in `res://scenes/entities/`:
1. `res://scenes/entities/Player.tscn` (`CharacterBody2D`, in group `"player"`)
   - `var current_hp: int`, `var max_hp: int = 100`
   - `func heal(amount: int) -> void`
   - `func take_damage(raw_amount: int, knockback_dir: float = 0.0, apply_poison_sec: float = 0.0) -> void`
   - `func set_spawn_position(pos: Vector2) -> void`
2. `res://scenes/entities/ResourceNode.tscn` (`StaticBody2D` or `Area2D`, Layer 4)
   - `func setup_resource(p_resource_type: String) -> void`
3. `res://scenes/entities/LootDrop.tscn` (Layer 4,物理弹跳后自动吸附或触碰玩家拾取)
   - `func setup_loot(p_item_id: String, p_amount: int = 1) -> void`
4. `res://scenes/entities/PlacedWall.tscn` (`StaticBody2D`, Layer 1 Terrain, blocks monsters)
5. `res://scenes/entities/Monster.tscn` (`CharacterBody2D`, Layer 3, in group `"monsters"`)
   - `func setup_monster(p_monster_id: String) -> void` (`"green_slime"`, `"grass_beetle"`, `"venom_slime"`)
   - `func take_hit(damage: int, knockback_dir: float, poison_dps: int = 0, poison_duration: float = 0.0) -> void`
6. `res://scenes/entities/BossVenomKing.tscn` (`CharacterBody2D`, Layer 3, in groups `"monsters"` and `"boss"`)
   - `func setup_monster(p_monster_id: String = "venom_king_boss") -> void`
   - `func take_hit(damage: int, knockback_dir: float, poison_dps: int = 0, poison_duration: float = 0.0) -> void`
   - Emits `EventBus.boss_hp_changed` when active, hurt, or defeated.
