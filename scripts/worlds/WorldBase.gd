extends Node2D
## Shared side-scrolling world builder base for PixelTown, Grasslands, and Darklands.

const PixelTheme = preload("res://scripts/ui/PixelTheme.gd")

const PLAYER_SCENE_PATH: String = "res://scenes/entities/Player.tscn"
const RESOURCE_SCENE_PATH: String = "res://scenes/entities/ResourceNode.tscn"
const MONSTER_SCENE_PATH: String = "res://scenes/entities/Monster.tscn"
const BOSS_SCENE_PATH: String = "res://scenes/entities/BossVenomKing.tscn"
const ARENA_BOSS_SCENE_PATH: String = "res://scenes/entities/BossArenaDemon.tscn"

const GROUND_Y: float = 216.0
const VIEW_HEIGHT: float = 270.0
const LAYER_TERRAIN: int = 1
const LAYER_PLAYER: int = 2
const LAYER_INTERACT: int = 16

var map_id: String = ""
var map_width: float = 640.0
var player: Node2D = null

var bg_root: Node2D = null
var decor_root: Node2D = null
var terrain_root: Node2D = null
var interact_root: Node2D = null
var entities_root: Node2D = null

var _interactables: Array[Dictionary] = []
var _overlapping_interactables: Array[Dictionary] = []
var _npc_markers: Dictionary = {}
var _respawn_entries: Array[Dictionary] = []
var _pulse_time: float = 0.0


func _ready() -> void:
	_setup_layers()
	_build_world()
	EventBus.quest_updated.connect(_on_quest_or_inv_changed)
	EventBus.inventory_changed.connect(_on_inventory_changed)
	EventBus.game_loaded.connect(_on_inventory_changed)
	_refresh_npc_quest_markers()


func _exit_tree() -> void:
	if EventBus.quest_updated.is_connected(_on_quest_or_inv_changed):
		EventBus.quest_updated.disconnect(_on_quest_or_inv_changed)
	if EventBus.inventory_changed.is_connected(_on_inventory_changed):
		EventBus.inventory_changed.disconnect(_on_inventory_changed)
	if EventBus.game_loaded.is_connected(_on_inventory_changed):
		EventBus.game_loaded.disconnect(_on_inventory_changed)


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
	# Gentle float animation on quest markers & portal prompts
	for entry in _interactables:
		var prompt: Control = entry.get("prompt_panel", null)
		if is_instance_valid(prompt) and prompt.visible:
			var base_y: float = float(entry.get("prompt_base_y", -44.0))
			prompt.position.y = base_y + sin(_pulse_time * 5.0) * 1.5
		var marker: Label = entry.get("quest_marker", null)
		if is_instance_valid(marker) and marker.visible:
			var m_base_y: float = float(entry.get("marker_base_y", -36.0))
			marker.position.y = m_base_y + sin(_pulse_time * 4.0) * 1.5

	# Respawn dead monsters and harvested resource nodes
	for r_entry in _respawn_entries:
		var node_ref: Node = r_entry.get("node", null)
		if is_instance_valid(node_ref):
			continue
		var t: float = float(r_entry["timer"]) - delta
		if t <= 0.0:
			var spawn_pos: Vector2 = r_entry["pos"]
			# Avoid respawning right on top of the player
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


func _unhandled_input(event: InputEvent) -> void:
	if _is_modal_open():
		return
	if event.is_action_pressed("interact"):
		var target: Dictionary = _get_nearest_interactable()
		if not target.is_empty():
			get_viewport().set_input_as_handled()
			AudioManager.play_sfx("sfx_ui_click")
			var kind: String = String(target.get("kind", ""))
			if kind == "npc":
				EventBus.npc_interacted.emit(String(target.get("id", "")))
			elif kind == "portal":
				EventBus.scene_change_requested.emit(String(target.get("target_map", "pixel_town")))
			elif kind == "station":
				var cb: Variant = target.get("callback", null)
				if cb is Callable and (cb as Callable).is_valid():
					(cb as Callable).call()


func _is_modal_open() -> bool:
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


func build_sky_bands(bands: Array) -> void:
	# bands: Array of {"y": float, "h": float, "color": Color}
	for band in bands:
		var rect := ColorRect.new()
		rect.position = Vector2(-64.0, float(band["y"]))
		rect.size = Vector2(map_width + 128.0, float(band["h"]))
		rect.color = band["color"]
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bg_root.add_child(rect)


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
	# Stepped pixel hill for authentic retro silhouette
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
	_add_invisible_wall(Vector2(-12.0, 100.0), Vector2(24.0, 520.0), "LeftBound")
	_add_invisible_wall(Vector2(width + 12.0, 100.0), Vector2(24.0, 520.0), "RightBound")
	_add_invisible_wall(Vector2(width * 0.5, -140.0), Vector2(width + 64.0, 24.0), "TopBound")
	_add_invisible_wall(Vector2(width * 0.5, 320.0), Vector2(width + 64.0, 24.0), "SafetyFloor")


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
	var depth: float = 96.0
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

	# Top 16px surface strip
	_add_tiled_strip(terrain_root, Vector2(x_start, GROUND_Y), Vector2(w, 16.0), top_tex_path, top_fallback)
	# Sub-surface dirt/rock fill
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


func add_world_banner(pos: Vector2, title: String, subtitle: String = "", width_px: float = 280.0, border_col: Color = PixelTheme.COL_GOLD) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.position = Vector2(pos.x - width_px * 0.5, pos.y)
	panel.custom_minimum_size = Vector2(width_px, 0.0)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", PixelTheme.make_panel_style(Color(0.09, 0.08, 0.15, 0.85), border_col, 1, 6, 3))

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 1)
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(vbox)

	var t_lbl := Label.new()
	t_lbl.text = title
	t_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	PixelTheme.style_label(t_lbl, 9, border_col)
	t_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(t_lbl)

	if not subtitle.is_empty():
		var s_lbl := Label.new()
		s_lbl.text = subtitle
		s_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		s_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		PixelTheme.style_label(s_lbl, 8, PixelTheme.COL_TEXT_MUTED)
		s_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vbox.add_child(s_lbl)

	decor_root.add_child(panel)
	return panel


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

	var tex: Texture2D = DataRegistry.load_texture(tex_path)
	if tex != null:
		var sp := Sprite2D.new()
		sp.texture = tex
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sp.position = Vector2(0.0, -float(tex.get_height()) * 0.5)
		area.add_child(sp)
	else:
		var cr := ColorRect.new()
		cr.size = Vector2(32.0, 48.0)
		cr.position = Vector2(-16.0, -48.0)
		cr.color = fallback_col
		cr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		area.add_child(cr)

	var name_lbl := Label.new()
	name_lbl.text = label_text
	name_lbl.position = Vector2(-46.0, -60.0)
	name_lbl.size = Vector2(92.0, 12.0)
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	PixelTheme.style_label(name_lbl, 8, Color("#e8f4ff"))
	name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	area.add_child(name_lbl)

	var prompt := _create_interact_prompt("[E] %s" % label_text, -74.0)
	area.add_child(prompt)

	var entry: Dictionary = {
		"kind": "portal",
		"target_map": target_map_id,
		"area": area,
		"prompt_panel": prompt,
		"prompt_base_y": -74.0
	}
	_interactables.append(entry)
	area.body_entered.connect(_on_interactable_body_entered.bind(entry))
	area.body_exited.connect(_on_interactable_body_exited.bind(entry))

	interact_root.add_child(area)
	return area


func spawn_npc(
	pos_bottom_center: Vector2,
	npc_id: String,
	display_name: String,
	tex_path: String,
	fallback_col: Color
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
	shape.size = Vector2(38.0, 42.0)
	col.shape = shape
	col.position = Vector2(0.0, -21.0)
	area.add_child(col)

	var tex: Texture2D = DataRegistry.load_texture(tex_path)
	if tex != null:
		var sp := Sprite2D.new()
		sp.texture = tex
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sp.position = Vector2(0.0, -float(tex.get_height()) * 0.5)
		area.add_child(sp)
	else:
		var cr := ColorRect.new()
		cr.size = Vector2(20.0, 30.0)
		cr.position = Vector2(-10.0, -30.0)
		cr.color = fallback_col
		cr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		area.add_child(cr)

	var name_lbl := Label.new()
	name_lbl.text = display_name
	name_lbl.position = Vector2(-42.0, -44.0)
	name_lbl.size = Vector2(84.0, 12.0)
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	PixelTheme.style_label(name_lbl, 8, Color("#fff3c4"))
	name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	area.add_child(name_lbl)

	var q_marker := Label.new()
	q_marker.text = ""
	q_marker.position = Vector2(-10.0, -58.0)
	q_marker.size = Vector2(20.0, 14.0)
	q_marker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	PixelTheme.style_label(q_marker, 11, PixelTheme.COL_GOLD)
	q_marker.visible = false
	q_marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	area.add_child(q_marker)
	_npc_markers[npc_id] = q_marker

	var prompt := _create_interact_prompt("[E] %s" % display_name, -66.0)
	area.add_child(prompt)

	var entry: Dictionary = {
		"kind": "npc",
		"id": npc_id,
		"area": area,
		"prompt_panel": prompt,
		"prompt_base_y": -66.0,
		"quest_marker": q_marker,
		"marker_base_y": -58.0
	}
	_interactables.append(entry)
	area.body_entered.connect(_on_interactable_body_entered.bind(entry))
	area.body_exited.connect(_on_interactable_body_exited.bind(entry))

	interact_root.add_child(area)
	return area


func _create_interact_prompt(text_str: String, y_pos: float) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.visible = false
	panel.position = Vector2(-44.0, y_pos)
	panel.custom_minimum_size = Vector2(88.0, 14.0)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", PixelTheme.make_panel_style(Color(0.09, 0.08, 0.16, 0.92), PixelTheme.COL_GOLD, 1, 4, 1))
	var lbl := Label.new()
	lbl.text = text_str
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	PixelTheme.style_label(lbl, 8, PixelTheme.COL_GOLD)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(lbl)
	return panel


func _on_interactable_body_entered(body: Node, entry: Dictionary) -> void:
	if body == null or not body.is_in_group("player"):
		return
	if not _overlapping_interactables.has(entry):
		_overlapping_interactables.append(entry)
	var prompt: Control = entry.get("prompt_panel", null)
	if is_instance_valid(prompt):
		prompt.visible = true


func _on_interactable_body_exited(body: Node, entry: Dictionary) -> void:
	if body == null or not body.is_in_group("player"):
		return
	_overlapping_interactables.erase(entry)
	var prompt: Control = entry.get("prompt_panel", null)
	if is_instance_valid(prompt):
		prompt.visible = false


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
			PixelTheme.style_label(marker, 11, PixelTheme.COL_GOLD)
			marker.visible = true
		elif st == "active":
			marker.text = "?"
			if QuestManager.can_complete_quest(qid):
				PixelTheme.style_label(marker, 11, PixelTheme.COL_SUCCESS)
			else:
				PixelTheme.style_label(marker, 11, PixelTheme.COL_TEXT_MUTED)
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

	# Sync saved HP safely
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
		cam.position_smoothing_enabled = false
		p.add_child(cam)
	cam.enabled = true
	cam.limit_left = 0
	cam.limit_right = int(map_width)
	cam.limit_top = -32
	cam.limit_bottom = int(VIEW_HEIGHT)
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
	shape.size = Vector2(38.0, 40.0)
	col.shape = shape
	col.position = Vector2(0.0, -20.0)
	area.add_child(col)

	var visual_holder := Node2D.new()
	visual_holder.name = "VisualHolder"
	area.add_child(visual_holder)

	var name_lbl := Label.new()
	name_lbl.text = display_name
	name_lbl.position = Vector2(-46.0, -44.0)
	name_lbl.size = Vector2(92.0, 12.0)
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	PixelTheme.style_label(name_lbl, 8, Color("#ffe39e"))
	name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	area.add_child(name_lbl)

	var status_marker := Label.new()
	status_marker.text = ""
	status_marker.position = Vector2(-12.0, -58.0)
	status_marker.size = Vector2(24.0, 14.0)
	status_marker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	PixelTheme.style_label(status_marker, 10, PixelTheme.COL_SUCCESS)
	status_marker.visible = false
	status_marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	area.add_child(status_marker)

	var prompt := _create_interact_prompt("[E] %s" % display_name, -66.0)
	area.add_child(prompt)

	var entry: Dictionary = {
		"kind": "station",
		"id": station_id,
		"area": area,
		"visual_holder": visual_holder,
		"prompt_panel": prompt,
		"prompt_base_y": -66.0,
		"quest_marker": status_marker,
		"marker_base_y": -58.0,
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
		cr.size = Vector2(28.0, 30.0)
		cr.position = Vector2(-14.0, -30.0)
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
	if found and max_bottom > 1.0:
		node.position.y = surface_y - max_bottom
	else:
		node.position.y = surface_y
