extends Node2D
## Shared side-scrolling world builder base for PixelTown, Grasslands, Darklands, Arena, and Survival.
## Uses Camera2D zoom 3.0 at 1280x720 canvas_items so pixel art stays razor-sharp Nearest while all
## world-space text/prompts render at 1:1 native HD font resolution (1/3 inverse scale).

const PixelTheme = preload("res://scripts/ui/PixelTheme.gd")
const EntityVFX = preload("res://scripts/entities/EntityVFX.gd")

const PLAYER_SCENE_PATH: String = "res://scenes/entities/Player.tscn"
const RESOURCE_SCENE_PATH: String = "res://scenes/entities/ResourceNode.tscn"
const MONSTER_SCENE_PATH: String = "res://scenes/entities/Monster.tscn"
const BOSS_SCENE_PATH: String = "res://scenes/entities/BossVenomKing.tscn"
const ARENA_BOSS_SCENE_PATH: String = "res://scenes/entities/BossArenaDemon.tscn"
const LOOT_DROP_SCENE: PackedScene = preload("res://scenes/entities/LootDrop.tscn")

const GROUND_Y: float = 216.0
const CAMERA_ZOOM_FACTOR: float = 3.0
const WORLD_UI_INV_SCALE: float = 1.0 / CAMERA_ZOOM_FACTOR
const CAMERA_LIMIT_TOP: int = -120
const CAMERA_LIMIT_BOTTOM: int = 268
const LAYER_TERRAIN: int = 1
const LAYER_PLAYER: int = 2
const LAYER_INTERACT: int = 16
const FULL_DAY_CYCLE_SEC: float = 240.0

const PORTAL_STYLE_MAP: Dictionary = {
	"grasslands": {
		"name": "翠绿草原",
		"tex": "res://assets/sprites/portal_grass.png",
		"color": Color("#38b764")
	},
	"darklands": {
		"name": "剧毒暗界",
		"tex": "res://assets/sprites/portal_dark.png",
		"color": Color("#b55088")
	},
	"arena": {
		"name": "烈焰竞技场",
		"tex": "res://assets/sprites/portal_arena.png",
		"color": Color("#e43b44")
	},
	"survival": {
		"name": "昼夜生存",
		"tex": "res://assets/sprites/portal_survival.png",
		"color": Color("#3b7dd8")
	},
	"pixel_town": {
		"name": "像素镇",
		"tex": "res://assets/sprites/portal_town.png",
		"color": Color("#41a6f6")
	}
}

var map_id: String = ""
var map_width: float = 640.0
var player: Node2D = null
var enable_ambient_day_night: bool = false

var bg_root: Node2D = null
var decor_root: Node2D = null
var terrain_root: Node2D = null
var interact_root: Node2D = null
var entities_root: Node2D = null

var _interactables: Array[Dictionary] = []
var _overlapping_interactables: Array[Dictionary] = []
var _npc_markers: Dictionary = {}
var _respawn_entries: Array[Dictionary] = []
var _dynamic_portals: Array[Dictionary] = []
var _pulse_time: float = 0.0
var _ambient_sky_overlay: ColorRect = null
var _clock_emit_acc: float = 0.0
var _last_emitted_prompt: String = ""
var _last_emitted_prompt_vis: bool = false


func _ready() -> void:
	_setup_layers()
	_build_world()
	EventBus.quest_updated.connect(_on_quest_or_inv_changed)
	EventBus.inventory_changed.connect(_on_inventory_changed)
	EventBus.game_loaded.connect(_on_inventory_changed)
	EventBus.portal_destination_changed.connect(_on_portal_destination_changed)
	_refresh_npc_quest_markers()
	_emit_current_clock()
	_sync_active_interact_prompt()


func _exit_tree() -> void:
	if EventBus.quest_updated.is_connected(_on_quest_or_inv_changed):
		EventBus.quest_updated.disconnect(_on_quest_or_inv_changed)
	if EventBus.inventory_changed.is_connected(_on_inventory_changed):
		EventBus.inventory_changed.disconnect(_on_inventory_changed)
	if EventBus.game_loaded.is_connected(_on_inventory_changed):
		EventBus.game_loaded.disconnect(_on_inventory_changed)
	if EventBus.portal_destination_changed.is_connected(_on_portal_destination_changed):
		EventBus.portal_destination_changed.disconnect(_on_portal_destination_changed)
	EventBus.active_interact_prompt_changed.emit(false, "")


func _build_world() -> void:
	# Overridden by subclasses.
	pass


func _setup_layers() -> void:
	bg_root = Node2D.new()
	bg_root.name = "Backdrop"
	bg_root.z_index = -20
	add_child(bg_root)

	decor_root = Node2D.new()
	decor_root.name = "Decor"
	decor_root.z_index = -10
	add_child(decor_root)

	terrain_root = Node2D.new()
	terrain_root.name = "Terrain"
	terrain_root.z_index = 0
	add_child(terrain_root)

	interact_root = Node2D.new()
	interact_root.name = "Interactables"
	interact_root.z_index = 4
	add_child(interact_root)

	entities_root = Node2D.new()
	entities_root.name = "Entities"
	entities_root.z_index = 10
	add_child(entities_root)


func _process(delta: float) -> void:
	_pulse_time += delta
	# Gentle float animation on quest markers & interact prompts
	for entry in _interactables:
		var prompt: Node2D = entry.get("prompt_panel", null)
		if is_instance_valid(prompt) and prompt.visible:
			var base_y: float = float(entry.get("prompt_base_y", -52.0))
			prompt.position.y = base_y + sin(_pulse_time * 5.0) * 1.4
		var marker_holder: Node2D = entry.get("quest_marker_holder", null)
		var marker_lbl: Label = entry.get("quest_marker", null)
		if is_instance_valid(marker_holder) and is_instance_valid(marker_lbl) and marker_lbl.visible:
			var m_base_y: float = float(entry.get("marker_base_y", -46.0))
			marker_holder.position.y = m_base_y + sin(_pulse_time * 4.2) * 1.4

	# Ambient 24h Day/Night clock & subtle sky atmosphere tint
	if enable_ambient_day_night and not _is_modal_open():
		EventBus.world_time_sec = fmod(EventBus.world_time_sec + delta, FULL_DAY_CYCLE_SEC)
		_clock_emit_acc += delta
		if _clock_emit_acc >= 0.5:
			_clock_emit_acc = 0.0
			_emit_current_clock()
		_update_ambient_sky_tint(delta)

	# Respawn dead monsters and harvested resource nodes
	for r_entry in _respawn_entries:
		var node_ref: Node = r_entry.get("node", null)
		if is_instance_valid(node_ref):
			continue
		var t: float = float(r_entry["timer"]) - delta
		if t <= 0.0:
			var spawn_pos: Vector2 = r_entry["pos"]
			if is_instance_valid(player) and player.global_position.distance_to(spawn_pos) < 76.0:
				r_entry["timer"] = 2.0
				continue
			if String(r_entry["kind"]) == "monster":
				r_entry["node"] = spawn_monster(spawn_pos, String(r_entry["id"]))
			else:
				r_entry["node"] = spawn_resource_node(spawn_pos, String(r_entry["id"]))
			r_entry["timer"] = float(r_entry["delay"])
		else:
			r_entry["timer"] = t


func _emit_current_clock() -> void:
	var day_frac: float = fmod(EventBus.world_time_sec, FULL_DAY_CYCLE_SEC) / FULL_DAY_CYCLE_SEC
	var hour: int = int(floorf(day_frac * 24.0)) % 24
	var phase: String = "白天"
	if hour >= 6 and hour < 17:
		phase = "白天"
	elif hour >= 17 and hour < 20:
		phase = "黄昏"
	else:
		phase = "夜晚"
	EventBus.time_of_day_changed.emit(hour, phase)


func _update_ambient_sky_tint(delta: float) -> void:
	if _ambient_sky_overlay == null or not is_instance_valid(_ambient_sky_overlay):
		return
	var day_frac: float = fmod(EventBus.world_time_sec, FULL_DAY_CYCLE_SEC) / FULL_DAY_CYCLE_SEC
	var hour_f: float = day_frac * 24.0
	var target_col := Color(0.0, 0.0, 0.0, 0.0)
	if hour_f >= 17.0 and hour_f < 19.5:
		var t: float = clampf((hour_f - 17.0) / 2.5, 0.0, 1.0)
		target_col = Color(0.85, 0.32, 0.14, 0.24 * sin(t * PI))
	elif hour_f >= 19.5 or hour_f < 5.5:
		target_col = Color(0.06, 0.08, 0.24, 0.42)
	elif hour_f >= 5.5 and hour_f < 7.0:
		var t2: float = 1.0 - clampf((hour_f - 5.5) / 1.5, 0.0, 1.0)
		target_col = Color(0.20, 0.18, 0.36, 0.22 * t2)
	_ambient_sky_overlay.color = _ambient_sky_overlay.color.lerp(target_col, clampf(delta * 2.0, 0.0, 1.0))


func _unhandled_input(event: InputEvent) -> void:
	if _is_modal_open():
		return
	if event.is_action_pressed("interact"):
		var target: Dictionary = _get_nearest_interactable()
		if not target.is_empty():
			get_viewport().set_input_as_handled()
			_trigger_interactable(target)


func try_trigger_interactable_from_a() -> bool:
	if _is_modal_open():
		return false
	var target: Dictionary = _get_nearest_interactable()
	if target.is_empty():
		return false
	_trigger_interactable(target)
	return true


func _trigger_interactable(target: Dictionary) -> void:
	AudioManager.play_sfx("sfx_ui_click")
	var kind: String = String(target.get("kind", ""))
	if kind == "npc":
		EventBus.npc_interacted.emit(String(target.get("id", "")))
	elif kind == "portal":
		var dest: String = String(target.get("target_map", "pixel_town"))
		EventBus.scene_change_requested.emit(dest)
	elif kind == "dynamic_portal":
		EventBus.scene_change_requested.emit(EventBus.active_portal_map)
	elif kind == "station" or kind == "chest":
		var cb: Variant = target.get("callback", null)
		if cb is Callable and (cb as Callable).is_valid():
			(cb as Callable).call()


func _is_modal_open() -> bool:
	if get_tree() == null:
		return false
	return bool(get_tree().get_meta("modal_open", false))


func _get_nearest_interactable() -> Dictionary:
	if _overlapping_interactables.is_empty():
		return {}
	if not is_instance_valid(player):
		return _overlapping_interactables[0]
	var best: Dictionary = _overlapping_interactables[0]
	var best_dist: float = INF
	for entry in _overlapping_interactables:
		var area: Area2D = entry.get("area", null)
		if is_instance_valid(area):
			var d: float = player.global_position.distance_squared_to(area.global_position)
			if d < best_dist:
				best_dist = d
				best = entry
	return best


func _sync_active_interact_prompt() -> void:
	var best: Dictionary = _get_nearest_interactable()
	var vis: bool = not best.is_empty()
	var short_label: String = String(best.get("action_short", "交互")) if vis else ""
	if vis != _last_emitted_prompt_vis or short_label != _last_emitted_prompt:
		_last_emitted_prompt_vis = vis
		_last_emitted_prompt = short_label
		EventBus.active_interact_prompt_changed.emit(vis, short_label)


func build_sky_bands(bands: Array) -> void:
	# Ensure top of sky extends above CAMERA_LIMIT_TOP (-120) so jumping high never exposes void
	if not bands.is_empty():
		var top_fill := ColorRect.new()
		top_fill.position = Vector2(-128.0, -240.0)
		top_fill.size = Vector2(map_width + 256.0, 220.0)
		top_fill.color = bands[0]["color"]
		top_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bg_root.add_child(top_fill)

	for band in bands:
		var rect := ColorRect.new()
		rect.position = Vector2(-128.0, float(band["y"]))
		rect.size = Vector2(map_width + 256.0, float(band["h"]))
		rect.color = band["color"]
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bg_root.add_child(rect)

	if enable_ambient_day_night:
		_ambient_sky_overlay = ColorRect.new()
		_ambient_sky_overlay.position = Vector2(-128.0, -240.0)
		_ambient_sky_overlay.size = Vector2(map_width + 256.0, 520.0)
		_ambient_sky_overlay.color = Color(0.0, 0.0, 0.0, 0.0)
		_ambient_sky_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bg_root.add_child(_ambient_sky_overlay)


func add_pixel_cloud(x: float, y: float, w: float, col: Color) -> void:
	var base := ColorRect.new()
	base.position = Vector2(x, y)
	base.size = Vector2(w, 10.0)
	base.color = col
	base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg_root.add_child(base)

	var top := ColorRect.new()
	top.position = Vector2(x + w * 0.2, y - 5.0)
	top.size = Vector2(w * 0.6, 6.0)
	top.color = col
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg_root.add_child(top)


func add_distant_hill(x: float, width_px: float, height_px: float, col: Color) -> void:
	var steps: int = 3
	for s in range(steps):
		var frac: float = float(s) / float(steps)
		var sw: float = width_px * (1.0 - frac * 0.42)
		var sh: float = height_px / float(steps)
		var r := ColorRect.new()
		r.position = Vector2(x + (width_px - sw) * 0.5, GROUND_Y - sh * float(s + 1))
		r.size = Vector2(sw, sh + 2.0)
		r.color = col
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bg_root.add_child(r)


func build_world_bounds(width: float) -> void:
	map_width = width
	_add_invisible_wall(Vector2(-12.0, 80.0), Vector2(24.0, 620.0), "LeftBound")
	_add_invisible_wall(Vector2(width + 12.0, 80.0), Vector2(24.0, 620.0), "RightBound")
	_add_invisible_wall(Vector2(width * 0.5, -180.0), Vector2(width + 64.0, 24.0), "TopBound")
	_add_invisible_wall(Vector2(width * 0.5, 340.0), Vector2(width + 64.0, 24.0), "SafetyFloor")


func _add_invisible_wall(pos: Vector2, sz: Vector2, wall_name: String) -> void:
	var body := StaticBody2D.new()
	body.name = wall_name
	body.position = pos
	body.collision_layer = LAYER_TERRAIN
	body.collision_mask = 0
	var col := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = sz
	col.shape = shape
	body.add_child(col)
	terrain_root.add_child(body)


func build_ground(
	x_start: float,
	x_end: float,
	top_tex_path: String,
	fill_tex_path: String,
	top_fallback: Color,
	fill_fallback: Color
) -> void:
	var w: float = x_end - x_start
	var depth: float = 112.0
	var body := StaticBody2D.new()
	body.name = "Ground_%d" % int(x_start)
	body.collision_layer = LAYER_TERRAIN
	body.collision_mask = 0
	var shape_node := CollisionShape2D.new()
	var rect_shape := RectangleShape2D.new()
	rect_shape.size = Vector2(w, depth)
	shape_node.shape = rect_shape
	shape_node.position = Vector2(x_start + w * 0.5, GROUND_Y + depth * 0.5)
	body.add_child(shape_node)
	terrain_root.add_child(body)

	_add_tiled_strip(terrain_root, Vector2(x_start, GROUND_Y), Vector2(w, 16.0), top_tex_path, top_fallback)
	_add_tiled_strip(terrain_root, Vector2(x_start, GROUND_Y + 16.0), Vector2(w, depth - 16.0), fill_tex_path, fill_fallback)


func build_one_way_platform(
	x_start: float,
	y_top: float,
	width_px: float,
	tex_path: String,
	fallback_col: Color
) -> void:
	var body := StaticBody2D.new()
	body.name = "Platform_%d_%d" % [int(x_start), int(y_top)]
	body.collision_layer = LAYER_TERRAIN
	body.collision_mask = 0
	var col := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(width_px, 8.0)
	col.shape = shape
	col.position = Vector2(x_start + width_px * 0.5, y_top + 4.0)
	col.one_way_collision = true
	col.one_way_collision_margin = 4.0
	body.add_child(col)
	terrain_root.add_child(body)

	_add_tiled_strip(terrain_root, Vector2(x_start, y_top), Vector2(width_px, 16.0), tex_path, fallback_col)


func _add_tiled_strip(parent: Node, pos: Vector2, sz: Vector2, tex_path: String, fallback_col: Color) -> void:
	var tex: Texture2D = DataRegistry.load_texture(tex_path)
	if tex != null:
		var sp := Sprite2D.new()
		sp.texture = tex
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sp.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		sp.centered = false
		sp.region_enabled = true
		sp.region_rect = Rect2(0.0, 0.0, sz.x, sz.y)
		sp.position = pos
		parent.add_child(sp)
	else:
		var cr := ColorRect.new()
		cr.position = pos
		cr.size = sz
		cr.color = fallback_col
		cr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		parent.add_child(cr)


func add_prop_sprite(pos_bottom_center: Vector2, tex_path: String, fallback_size: Vector2, fallback_col: Color) -> Node2D:
	var holder := Node2D.new()
	holder.position = pos_bottom_center
	var tex: Texture2D = DataRegistry.load_texture(tex_path)
	if tex != null:
		var sp := Sprite2D.new()
		sp.texture = tex
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sp.centered = true
		sp.position = Vector2(0.0, -float(tex.get_height()) * 0.5)
		holder.add_child(sp)
	else:
		var cr := ColorRect.new()
		cr.size = fallback_size
		cr.position = Vector2(-fallback_size.x * 0.5, -fallback_size.y)
		cr.color = fallback_col
		cr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.add_child(cr)
	decor_root.add_child(holder)
	return holder


func _make_hd_world_label(text_str: String, pos: Vector2, width_world: float, font_px: int, col: Color) -> Dictionary:
	var holder := Node2D.new()
	holder.position = pos
	holder.scale = Vector2(WORLD_UI_INV_SCALE, WORLD_UI_INV_SCALE)
	holder.z_index = 12

	var lbl := Label.new()
	var hd_w: float = width_world * CAMERA_ZOOM_FACTOR
	lbl.text = text_str
	lbl.position = Vector2(-hd_w * 0.5, 0.0)
	lbl.size = Vector2(hd_w, float(font_px + 10))
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	PixelTheme.style_label(lbl, font_px, col, 4)
	holder.add_child(lbl)
	return {"holder": holder, "label": lbl}


func _create_interact_prompt(text_str: String, y_pos: float) -> Node2D:
	var holder := Node2D.new()
	holder.visible = false
	holder.position = Vector2(0.0, y_pos)
	holder.scale = Vector2(WORLD_UI_INV_SCALE, WORLD_UI_INV_SCALE)
	holder.z_index = 25

	var panel := PanelContainer.new()
	panel.name = "PromptBox"
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", PixelTheme.make_panel_style(Color(0.08, 0.07, 0.15, 0.94), PixelTheme.COL_GOLD, 3, 12, 5))

	var lbl := Label.new()
	lbl.name = "PromptLabel"
	lbl.text = text_str
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	PixelTheme.style_label(lbl, 21, PixelTheme.COL_GOLD, 3)
	panel.add_child(lbl)

	var est_w: float = clampf(float(text_str.length()) * 20.0 + 36.0, 170.0, 360.0)
	panel.custom_minimum_size = Vector2(est_w, 36.0)
	panel.position = Vector2(-est_w * 0.5, -18.0)
	holder.add_child(panel)
	return holder


func add_world_banner(pos: Vector2, title: String, subtitle: String = "", width_px: float = 210.0, border_col: Color = PixelTheme.COL_GOLD) -> Node2D:
	var holder := Node2D.new()
	holder.position = pos
	holder.scale = Vector2(WORLD_UI_INV_SCALE, WORLD_UI_INV_SCALE)
	holder.z_index = -2

	var hd_w: float = width_px * CAMERA_ZOOM_FACTOR
	var panel := PanelContainer.new()
	panel.position = Vector2(-hd_w * 0.5, 0.0)
	panel.custom_minimum_size = Vector2(hd_w, 0.0)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", PixelTheme.make_panel_style(Color(0.09, 0.08, 0.15, 0.86), border_col, 3, 14, 8))

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(vbox)

	var t_lbl := Label.new()
	t_lbl.text = title
	t_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	PixelTheme.style_label(t_lbl, 24, border_col, 4)
	t_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(t_lbl)

	if not subtitle.is_empty():
		var s_lbl := Label.new()
		s_lbl.text = subtitle
		s_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		s_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		PixelTheme.style_label(s_lbl, 18, Color("#e4ecff"), 3)
		s_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vbox.add_child(s_lbl)

	holder.add_child(panel)
	decor_root.add_child(holder)
	return holder


func spawn_portal(
	pos_bottom_center: Vector2,
	target_map_id: String,
	label_text: String,
	tex_path: String,
	fallback_col: Color
) -> Area2D:
	var area := Area2D.new()
	area.name = "Portal_%s" % target_map_id
	area.position = pos_bottom_center
	area.collision_layer = LAYER_INTERACT
	area.collision_mask = LAYER_PLAYER
	area.monitoring = true
	area.monitorable = true

	var col := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(36.0, 50.0)
	col.shape = shape
	col.position = Vector2(0.0, -25.0)
	area.add_child(col)

	var visual_holder := Node2D.new()
	visual_holder.name = "VisualHolder"
	area.add_child(visual_holder)
	_set_holder_sprite(visual_holder, tex_path, Vector2(32.0, 48.0), fallback_col)

	var name_pair: Dictionary = _make_hd_world_label(label_text, Vector2(0.0, -58.0), 108.0, 20, Color("#e8f6ff"))
	area.add_child(name_pair["holder"])

	var prompt: Node2D = _create_interact_prompt("[A/E] %s" % label_text, -72.0)
	area.add_child(prompt)

	var entry: Dictionary = {
		"kind": "portal",
		"target_map": target_map_id,
		"action_short": "进门",
		"area": area,
		"visual_holder": visual_holder,
		"name_label": name_pair["label"],
		"prompt_panel": prompt,
		"prompt_base_y": -72.0
	}
	_interactables.append(entry)
	area.body_entered.connect(_on_interactable_body_entered.bind(entry))
	area.body_exited.connect(_on_interactable_body_exited.bind(entry))

	interact_root.add_child(area)
	return area


func spawn_dynamic_portal(pos_bottom_center: Vector2) -> Area2D:
	var dest: String = EventBus.active_portal_map
	var style: Dictionary = PORTAL_STYLE_MAP.get(dest, PORTAL_STYLE_MAP["grasslands"])
	var dest_name: String = String(style.get("name", "翠绿草原"))
	var area := Area2D.new()
	area.name = "Portal_Dynamic"
	area.position = pos_bottom_center
	area.collision_layer = LAYER_INTERACT
	area.collision_mask = LAYER_PLAYER
	area.monitoring = true
	area.monitorable = true

	var col := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(38.0, 52.0)
	col.shape = shape
	col.position = Vector2(0.0, -26.0)
	area.add_child(col)

	var visual_holder := Node2D.new()
	visual_holder.name = "VisualHolder"
	area.add_child(visual_holder)
	_set_holder_sprite(visual_holder, String(style.get("tex", "")), Vector2(32.0, 48.0), style.get("color", Color("#38b764")))

	var name_pair: Dictionary = _make_hd_world_label("传送门: %s" % dest_name, Vector2(0.0, -58.0), 130.0, 20, Color("#7ef9ff"))
	area.add_child(name_pair["holder"])

	var prompt: Node2D = _create_interact_prompt("[A/E] 进入%s" % dest_name, -74.0)
	area.add_child(prompt)

	var entry: Dictionary = {
		"kind": "dynamic_portal",
		"target_map": dest,
		"action_short": "进门",
		"area": area,
		"visual_holder": visual_holder,
		"name_label": name_pair["label"],
		"prompt_panel": prompt,
		"prompt_base_y": -74.0
	}
	_interactables.append(entry)
	_dynamic_portals.append(entry)
	area.body_entered.connect(_on_interactable_body_entered.bind(entry))
	area.body_exited.connect(_on_interactable_body_exited.bind(entry))

	interact_root.add_child(area)
	return area


func _on_portal_destination_changed(target_map_id: String) -> void:
	var style: Dictionary = PORTAL_STYLE_MAP.get(target_map_id, PORTAL_STYLE_MAP["grasslands"])
	var dest_name: String = String(style.get("name", target_map_id))
	var dest_col: Color = style.get("color", Color("#38b764"))
	for entry in _dynamic_portals:
		entry["target_map"] = target_map_id
		var holder: Node2D = entry.get("visual_holder", null)
		if is_instance_valid(holder):
			_set_holder_sprite(holder, String(style.get("tex", "")), Vector2(32.0, 48.0), dest_col)
		var nlbl: Label = entry.get("name_label", null)
		if is_instance_valid(nlbl):
			nlbl.text = "传送门: %s" % dest_name
		var prompt: Node2D = entry.get("prompt_panel", null)
		if is_instance_valid(prompt):
			var plbl: Label = prompt.get_node_or_null("PromptBox/PromptLabel") as Label
			if plbl != null:
				plbl.text = "[A/E] 进入%s" % dest_name
		var area: Area2D = entry.get("area", null)
		if is_instance_valid(area):
			EntityVFX.spawn_hit_sparks(interact_root, area.global_position + Vector2(0.0, -24.0), dest_col, Color.WHITE, 12, 0.0, 95.0)


func spawn_npc(
	pos_bottom_center: Vector2,
	npc_id: String,
	display_name: String,
	tex_path: String,
	fallback_col: Color,
	custom_callback: Callable = Callable()
) -> Area2D:
	var area := Area2D.new()
	area.name = "NPC_%s" % npc_id
	area.position = pos_bottom_center
	area.collision_layer = LAYER_INTERACT
	area.collision_mask = LAYER_PLAYER
	area.monitoring = true
	area.monitorable = true

	var col := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(38.0, 44.0)
	col.shape = shape
	col.position = Vector2(0.0, -22.0)
	area.add_child(col)

	var visual_holder := Node2D.new()
	area.add_child(visual_holder)
	_set_holder_sprite(visual_holder, tex_path, Vector2(20.0, 30.0), fallback_col)

	var name_pair: Dictionary = _make_hd_world_label(display_name, Vector2(0.0, -44.0), 104.0, 20, Color("#fff3c4"))
	area.add_child(name_pair["holder"])

	var q_pair: Dictionary = _make_hd_world_label("", Vector2(0.0, -56.0), 34.0, 28, PixelTheme.COL_GOLD)
	var q_marker: Label = q_pair["label"]
	q_marker.visible = false
	area.add_child(q_pair["holder"])
	_npc_markers[npc_id] = q_marker

	var prompt: Node2D = _create_interact_prompt("[A/E] %s" % display_name, -66.0)
	area.add_child(prompt)

	var entry: Dictionary = {
		"kind": "station" if custom_callback.is_valid() else "npc",
		"id": npc_id,
		"action_short": "选图" if custom_callback.is_valid() else "对话",
		"area": area,
		"prompt_panel": prompt,
		"prompt_base_y": -66.0,
		"quest_marker": q_marker,
		"quest_marker_holder": q_pair["holder"],
		"marker_base_y": -56.0,
		"callback": custom_callback
	}
	_interactables.append(entry)
	area.body_entered.connect(_on_interactable_body_entered.bind(entry))
	area.body_exited.connect(_on_interactable_body_exited.bind(entry))

	interact_root.add_child(area)
	return area


func spawn_treasure_chest(pos_bottom_center: Vector2, chest_id: String, chest_tier: String) -> Dictionary:
	var is_gold: bool = (chest_tier == "gold")
	var is_free: bool = (chest_tier == "free_reward")
	var tex_path: String = "res://assets/sprites/prop_chest_gold.png" if (is_gold or is_free) else "res://assets/sprites/prop_chest_silver.png"
	var display_name: String = "金宝箱" if is_gold else ("秘境宝箱" if is_free else "银宝箱")
	var prompt_text: String = "[A/E] 开金箱(金钥匙)" if is_gold else ("[A/E] 免费开启宝箱!" if is_free else "[A/E] 开银箱(银钥匙)")
	var label_col: Color = Color("#ffe066") if (is_gold or is_free) else Color("#d8e8ff")

	var area := Area2D.new()
	area.name = "Chest_%s" % chest_id
	area.position = pos_bottom_center
	area.collision_layer = LAYER_INTERACT
	area.collision_mask = LAYER_PLAYER
	area.monitoring = true
	area.monitorable = true

	var col := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(36.0, 34.0)
	col.shape = shape
	col.position = Vector2(0.0, -17.0)
	area.add_child(col)

	var visual_holder := Node2D.new()
	area.add_child(visual_holder)
	_set_holder_sprite(visual_holder, tex_path, Vector2(28.0, 22.0), label_col)

	var name_pair: Dictionary = _make_hd_world_label(display_name, Vector2(0.0, -36.0), 96.0, 19, label_col)
	area.add_child(name_pair["holder"])

	var prompt: Node2D = _create_interact_prompt(prompt_text, -52.0)
	area.add_child(prompt)

	var entry: Dictionary = {
		"kind": "chest",
		"id": chest_id,
		"tier": chest_tier,
		"opened": false,
		"closed_tex": tex_path,
		"action_short": "开箱",
		"area": area,
		"visual_holder": visual_holder,
		"name_label": name_pair["label"],
		"prompt_panel": prompt,
		"prompt_base_y": -52.0
	}
	entry["callback"] = func() -> void: _on_chest_interacted(entry)

	_interactables.append(entry)
	area.body_entered.connect(_on_interactable_body_entered.bind(entry))
	area.body_exited.connect(_on_interactable_body_exited.bind(entry))
	interact_root.add_child(area)
	return entry


func _on_chest_interacted(entry: Dictionary) -> void:
	var tier: String = String(entry.get("tier", "silver"))
	var area: Area2D = entry.get("area", null)
	if not is_instance_valid(area):
		return

	if tier == "free_reward":
		if bool(entry.get("opened", false)):
			EventBus.toast_requested.emit("这个宝箱已经打开过了！")
			return
		entry["opened"] = true
		_set_holder_sprite(entry["visual_holder"], "res://assets/sprites/prop_chest_open.png", Vector2(28.0, 22.0), Color("#b08d57"))
		AudioManager.play_sfx("sfx_chest")
		EventBus.camera_shake_requested.emit(3.5, 0.16)
		EntityVFX.spawn_hit_sparks(interact_root, area.global_position + Vector2(0.0, -14.0), Color("#ffd54f"), Color.WHITE, 14, 0.0, 115.0)
		InventoryManager.add_coins(85)
		_drop_chest_loot(area.global_position, "silver_key", 1)
		_drop_chest_loot(area.global_position, "combo_scroll", 1)
		_drop_chest_loot(area.global_position, "hp_potion", 2)
		EventBus.toast_requested.emit("★ 开启秘境宝箱！获得 85金币 + 银钥匙 + 混合卷轴 + 红药x2！")
		return

	var key_id: String = "gold_key" if tier == "gold" else "silver_key"
	var key_name: String = "金钥匙" if tier == "gold" else "银钥匙"
	if not InventoryManager.has_item(key_id, 1):
		AudioManager.play_sfx("sfx_craft_fail")
		EventBus.toast_requested.emit("需要 %s 才能开启！（可在杂货商购买或击杀怪物掉落）" % key_name)
		return

	if not InventoryManager.remove_item(key_id, 1):
		return

	AudioManager.play_sfx("sfx_chest")
	EventBus.camera_shake_requested.emit(4.0, 0.18)
	_set_holder_sprite(entry["visual_holder"], "res://assets/sprites/prop_chest_open.png", Vector2(28.0, 22.0), Color("#d4af37"))
	var spark_col: Color = Color("#ffd54f") if tier == "gold" else Color("#9ecbff")
	EntityVFX.spawn_hit_sparks(interact_root, area.global_position + Vector2(0.0, -14.0), spark_col, Color.WHITE, 16, 0.0, 120.0)

	var pool: Array = []
	var bonus_coins: int = 60
	if tier == "gold":
		bonus_coins = 140
		pool = [
			{"id": "gradius", "qty": 1},
			{"id": "copper_shield", "qty": 1},
			{"id": "copper_armor", "qty": 1},
			{"id": "silver_ring", "qty": 1},
			{"id": "venom_egg", "qty": 1},
			{"id": "fire_gem", "qty": 1}
		]
	else:
		bonus_coins = 65
		pool = [
			{"id": "copper_pickaxe", "qty": 1},
			{"id": "wood_helmet", "qty": 1},
			{"id": "wood_armor", "qty": 1},
			{"id": "slime_egg", "qty": 1},
			{"id": "combo_scroll", "qty": 2},
			{"id": "copper_ore", "qty": 3}
		]
	var pick: Dictionary = pool[randi() % pool.size()]
	var drop_id: String = String(pick["id"])
	var drop_qty: int = int(pick["qty"])
	InventoryManager.add_coins(bonus_coins)
	_drop_chest_loot(area.global_position, drop_id, drop_qty)
	var item_name: String = DataRegistry.get_item_name(drop_id)
	EventBus.toast_requested.emit("★ 开启%s！爆出 【%s x%d】 + %d金币！" % [("金宝箱" if tier == "gold" else "银宝箱"), item_name, drop_qty, bonus_coins])

	# Reset repeatable town chest lid smoothly after 1.5s
	var closed_tex: String = String(entry.get("closed_tex", ""))
	var holder_ref: Node2D = entry.get("visual_holder", null)
	if get_tree() != null:
		get_tree().create_timer(1.5).timeout.connect(func() -> void:
			if is_instance_valid(holder_ref):
				_set_holder_sprite(holder_ref, closed_tex, Vector2(28.0, 22.0), spark_col)
		)


func _drop_chest_loot(origin_world: Vector2, item_id: String, qty: int) -> void:
	if entities_root == null:
		return
	var loot := LOOT_DROP_SCENE.instantiate() as Node2D
	if loot == null:
		return
	var spawn_world: Vector2 = origin_world + Vector2(randf_range(-16.0, 16.0), -18.0)
	loot.position = entities_root.to_local(spawn_world)
	if loot.has_method("setup_loot"):
		loot.setup_loot(item_id, qty)
	entities_root.call_deferred("add_child", loot)


func _on_interactable_body_entered(body: Node, entry: Dictionary) -> void:
	if body == null or not body.is_in_group("player"):
		return
	if not _overlapping_interactables.has(entry):
		_overlapping_interactables.append(entry)
	var prompt: Node2D = entry.get("prompt_panel", null)
	if is_instance_valid(prompt):
		prompt.visible = true
	_sync_active_interact_prompt()


func _on_interactable_body_exited(body: Node, entry: Dictionary) -> void:
	if body == null or not body.is_in_group("player"):
		return
	_overlapping_interactables.erase(entry)
	var prompt: Node2D = entry.get("prompt_panel", null)
	if is_instance_valid(prompt):
		prompt.visible = false
	_sync_active_interact_prompt()


func _on_quest_or_inv_changed(_a: Variant = null, _b: Variant = null) -> void:
	_refresh_npc_quest_markers()


func _on_inventory_changed() -> void:
	_refresh_npc_quest_markers()


func _refresh_npc_quest_markers() -> void:
	for npc_id in _npc_markers.keys():
		var marker: Label = _npc_markers[npc_id]
		if not is_instance_valid(marker):
			continue
		var q: Dictionary = QuestManager.get_quest_for_npc(String(npc_id))
		if q.is_empty():
			marker.visible = false
			continue
		var qid: String = String(q.get("id", ""))
		var st: String = QuestManager.get_quest_state(qid)
		if st == "not_started":
			marker.text = "!"
			PixelTheme.style_label(marker, 28, PixelTheme.COL_GOLD, 4)
			marker.visible = true
		elif st == "active":
			marker.text = "?"
			if QuestManager.can_complete_quest(qid):
				PixelTheme.style_label(marker, 28, PixelTheme.COL_SUCCESS, 4)
			else:
				PixelTheme.style_label(marker, 28, PixelTheme.COL_TEXT_MUTED, 4)
			marker.visible = true
		else:
			marker.visible = false


func spawn_player(spawn_pos: Vector2) -> Node2D:
	if not ResourceLoader.exists(PLAYER_SCENE_PATH):
		push_warning("WorldBase: missing %s" % PLAYER_SCENE_PATH)
		return null
	var scene := ResourceLoader.load(PLAYER_SCENE_PATH) as PackedScene
	if scene == null:
		return null
	var p := scene.instantiate() as Node2D
	if p == null:
		return null
	entities_root.add_child(p)
	if p.has_method("set_spawn_position"):
		p.set_spawn_position(spawn_pos)
	else:
		p.position = spawn_pos
	player = p

	if "current_hp" in p and "max_hp" in p and SaveManager.player_hp > 0:
		p.current_hp = clampi(SaveManager.player_hp, 1, int(p.max_hp))
		EventBus.player_hp_changed.emit(int(p.current_hp), int(p.max_hp))

	_configure_player_camera(p)
	return p


func _configure_player_camera(p: Node2D) -> void:
	var cam: Camera2D = _find_camera_recursive(p)
	if cam == null:
		cam = Camera2D.new()
		cam.name = "WorldCamera"
		p.add_child(cam)
	cam.enabled = true
	cam.zoom = Vector2(CAMERA_ZOOM_FACTOR, CAMERA_ZOOM_FACTOR)
	cam.limit_left = 0
	cam.limit_right = int(map_width)
	cam.limit_top = CAMERA_LIMIT_TOP
	cam.limit_bottom = CAMERA_LIMIT_BOTTOM
	cam.limit_smoothed = false


func _find_camera_recursive(root_node: Node) -> Camera2D:
	for child in root_node.get_children():
		if child is Camera2D:
			return child as Camera2D
		var nested: Camera2D = _find_camera_recursive(child)
		if nested != null:
			return nested
	return null


func spawn_resource_node(pos_bottom_center: Vector2, resource_type: String) -> Node2D:
	if not ResourceLoader.exists(RESOURCE_SCENE_PATH):
		return null
	var scene := ResourceLoader.load(RESOURCE_SCENE_PATH) as PackedScene
	if scene == null:
		return null
	var node := scene.instantiate() as Node2D
	if node == null:
		return null
	node.position = pos_bottom_center
	entities_root.add_child(node)
	if node.has_method("setup_resource"):
		node.setup_resource(resource_type)
	_align_node_bottom_to_y(node, pos_bottom_center.y)
	return node


func register_resource_spawn(pos_bottom_center: Vector2, resource_type: String, respawn_delay: float = 28.0) -> void:
	var inst: Node2D = spawn_resource_node(pos_bottom_center, resource_type)
	_respawn_entries.append({
		"kind": "resource",
		"id": resource_type,
		"pos": pos_bottom_center,
		"node": inst,
		"delay": respawn_delay,
		"timer": respawn_delay
	})


func spawn_monster(pos: Vector2, monster_id: String) -> Node2D:
	if not ResourceLoader.exists(MONSTER_SCENE_PATH):
		return null
	var scene := ResourceLoader.load(MONSTER_SCENE_PATH) as PackedScene
	if scene == null:
		return null
	var node := scene.instantiate() as Node2D
	if node == null:
		return null
	node.position = pos
	entities_root.add_child(node)
	if node.has_method("setup_monster"):
		node.setup_monster(monster_id)
	return node


func register_monster_spawn(pos: Vector2, monster_id: String, respawn_delay: float = 16.0) -> void:
	var inst: Node2D = spawn_monster(pos, monster_id)
	_respawn_entries.append({
		"kind": "monster",
		"id": monster_id,
		"pos": pos,
		"node": inst,
		"delay": respawn_delay,
		"timer": respawn_delay
	})


func spawn_boss_entity(pos: Vector2, monster_id: String = "venom_king_boss") -> Node2D:
	if not ResourceLoader.exists(BOSS_SCENE_PATH):
		return null
	var scene := ResourceLoader.load(BOSS_SCENE_PATH) as PackedScene
	if scene == null:
		return null
	var node := scene.instantiate() as Node2D
	if node == null:
		return null
	node.position = pos
	entities_root.add_child(node)
	if node.has_method("setup_monster"):
		node.setup_monster(monster_id)
	return node


func spawn_arena_boss(pos: Vector2, monster_id: String = "arena_demon_boss") -> Node2D:
	if not ResourceLoader.exists(ARENA_BOSS_SCENE_PATH):
		return null
	var scene := ResourceLoader.load(ARENA_BOSS_SCENE_PATH) as PackedScene
	if scene == null:
		return null
	var node := scene.instantiate() as Node2D
	if node == null:
		return null
	node.position = pos
	entities_root.add_child(node)
	if node.has_method("setup_monster"):
		node.setup_monster(monster_id)
	return node


func spawn_station(
	pos_bottom_center: Vector2,
	station_id: String,
	display_name: String,
	tex_path: String,
	fallback_col: Color,
	callback: Callable
) -> Dictionary:
	var area := Area2D.new()
	area.name = "Station_%s" % station_id
	area.position = pos_bottom_center
	area.collision_layer = LAYER_INTERACT
	area.collision_mask = LAYER_PLAYER
	area.monitoring = true
	area.monitorable = true

	var col := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(38.0, 42.0)
	col.shape = shape
	col.position = Vector2(0.0, -21.0)
	area.add_child(col)

	var visual_holder := Node2D.new()
	visual_holder.name = "VisualHolder"
	area.add_child(visual_holder)

	var name_pair: Dictionary = _make_hd_world_label(display_name, Vector2(0.0, -44.0), 104.0, 20, Color("#ffe39e"))
	area.add_child(name_pair["holder"])

	var st_pair: Dictionary = _make_hd_world_label("", Vector2(0.0, -56.0), 34.0, 26, PixelTheme.COL_SUCCESS)
	var status_marker: Label = st_pair["label"]
	status_marker.visible = false
	area.add_child(st_pair["holder"])

	var prompt: Node2D = _create_interact_prompt("[A/E] %s" % display_name, -66.0)
	area.add_child(prompt)

	var short_act: String = "熔炉" if station_id == "furnace" else ("孵化" if station_id == "incubator" else "使用")
	var entry: Dictionary = {
		"kind": "station",
		"id": station_id,
		"action_short": short_act,
		"area": area,
		"visual_holder": visual_holder,
		"prompt_panel": prompt,
		"prompt_base_y": -66.0,
		"quest_marker": status_marker,
		"quest_marker_holder": st_pair["holder"],
		"marker_base_y": -56.0,
		"callback": callback
	}
	set_station_texture(entry, tex_path, fallback_col)
	_interactables.append(entry)
	area.body_entered.connect(_on_interactable_body_entered.bind(entry))
	area.body_exited.connect(_on_interactable_body_exited.bind(entry))

	interact_root.add_child(area)
	return entry


func set_station_texture(entry: Dictionary, tex_path: String, fallback_col: Color) -> void:
	var holder: Node2D = entry.get("visual_holder", null)
	if not is_instance_valid(holder):
		return
	_set_holder_sprite(holder, tex_path, Vector2(28.0, 30.0), fallback_col)


func _set_holder_sprite(holder: Node2D, tex_path: String, fallback_size: Vector2, fallback_col: Color) -> void:
	for child in holder.get_children():
		child.queue_free()
	var tex: Texture2D = DataRegistry.load_texture(tex_path)
	if tex != null:
		var sp := Sprite2D.new()
		sp.texture = tex
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sp.position = Vector2(0.0, -float(tex.get_height()) * 0.5)
		holder.add_child(sp)
	else:
		var cr := ColorRect.new()
		cr.size = fallback_size
		cr.position = Vector2(-fallback_size.x * 0.5, -fallback_size.y)
		cr.color = fallback_col
		cr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.add_child(cr)


func _align_node_bottom_to_y(node: Node2D, surface_y: float) -> void:
	var max_bottom: float = 0.0
	var found: bool = false
	for child in node.get_children():
		if child is CollisionShape2D and child.shape != null:
			var rect: Rect2 = child.shape.get_rect()
			var b: float = child.position.y + rect.end.y
			if not found or b > max_bottom:
				max_bottom = b
				found = true
	if found:
		node.position.y = surface_y - max_bottom
