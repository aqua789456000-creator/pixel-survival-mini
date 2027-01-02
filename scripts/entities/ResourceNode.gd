extends Area2D
## Harvestable world resource node (trees, rocks, iron veins, herbs) with tool matching,
## hit shake feedback, loot drops, and timed respawn.
## Contract: docs/CONTRACTS.md Section 3.3 & Section 6 (Layer 4 ResourceLoot, group "resources").

const EntityVFX = preload("res://scripts/entities/EntityVFX.gd")
const LOOT_DROP_SCENE: PackedScene = preload("res://scenes/entities/LootDrop.tscn")

const RESPAWN_SECONDS: float = 18.0

@export var resource_type: String = "tree"

var max_hp: int = 18
var current_hp: int = 18

var _def: Dictionary = {}
var _sprite: Sprite2D = null
var _collision_shape: CollisionShape2D = null
var _nodes_built: bool = false
var _is_depleted: bool = false
var _respawn_timer: float = 0.0
var _shake_timer: float = 0.0
var _shake_dir: float = 1.0
var _flash_timer: float = 0.0
var _toast_cooldown: float = 0.0
var _sprite_height: float = 48.0


func _ready() -> void:
	add_to_group("resources")
	collision_layer = 8
	collision_mask = 0
	monitoring = false
	monitorable = true
	z_index = 2
	_build_nodes()
	_apply_resource_def()


func setup_resource(p_resource_type: String) -> void:
	resource_type = p_resource_type
	if _nodes_built:
		_apply_resource_def()


func hit_by_tool(tool_type: String, power: int, hit_from_x: float = 0.0) -> void:
	if _is_depleted:
		return
	var required_tool: String = String(_def.get("required_tool", "any"))
	_shake_dir = 1.0 if global_position.x >= hit_from_x else -1.0

	if required_tool != "any" and tool_type != required_tool:
		_shake_timer = 0.14
		if _toast_cooldown <= 0.0:
			_toast_cooldown = 1.0
			var tool_label: String = "斧头" if required_tool == "axe" else "镐子"
			EventBus.toast_requested.emit("需要%s才能采集！" % tool_label)
		return

	var dmg: int = maxi(1, power)
	current_hp = maxi(0, current_hp - dmg)
	_shake_timer = 0.22
	_flash_timer = 0.12
	if _sprite != null:
		_sprite.scale = Vector2(1.22, 0.84)

	var sfx_id: String = String(_def.get("sfx", "sfx_chop"))
	AudioManager.play_sfx(sfx_id)
	var spark_a: Color = Color("#b86f50")
	var spark_b: Color = Color("#63c74d")
	if resource_type in ["rock", "copper_rock", "coal_rock", "iron_rock"]:
		spark_a = Color("#feae34") if resource_type == "copper_rock" else Color("#c0cbdc")
		spark_b = Color("#fee761")
	elif resource_type == "poison_tree":
		spark_a = Color("#b55088")
		spark_b = Color("#63c74d")
	elif resource_type == "pot":
		spark_a = Color("#d77643")
		spark_b = Color("#ead4aa")
	EntityVFX.spawn_hit_sparks(
		get_parent(),
		global_position + Vector2(0.0, -_sprite_height * 0.48),
		spark_a,
		spark_b,
		8,
		_shake_dir,
		88.0
	)
	EntityVFX.spawn_floating_text(
		get_parent(),
		global_position + Vector2(0.0, -_sprite_height - 4.0),
		"-%d" % dmg,
		Color(1.0, 0.92, 0.56)
	)
	queue_redraw()

	if current_hp <= 0:
		EntityVFX.spawn_hit_sparks(
			get_parent(),
			global_position + Vector2(0.0, -_sprite_height * 0.5),
			spark_a,
			spark_b,
			14,
			0.0,
			115.0
		)
		EventBus.camera_shake_requested.emit(2.6, 0.10)
		if resource_type == "pot":
			InventoryManager.add_coins(randi_range(3, 8))
		_on_depleted()


func _build_nodes() -> void:
	if _nodes_built:
		return
	_nodes_built = true

	_sprite = Sprite2D.new()
	_sprite.name = "Sprite2D"
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_sprite)

	_collision_shape = CollisionShape2D.new()
	_collision_shape.name = "CollisionShape2D"
	var rect := RectangleShape2D.new()
	rect.size = Vector2(24.0, 40.0)
	_collision_shape.shape = rect
	add_child(_collision_shape)


func _apply_resource_def() -> void:
	_def = DataRegistry.get_resource_node_def(resource_type)
	if _def.is_empty():
		_def = DataRegistry.get_resource_node_def("tree")
		resource_type = "tree"

	max_hp = maxi(1, int(_def.get("max_hp", 18)))
	current_hp = max_hp
	_is_depleted = false
	_respawn_timer = 0.0

	var sprite_w: int = 32
	var sprite_h: int = 48
	var fallback_color := Color(0.24, 0.56, 0.24, 1.0)
	var col_size := Vector2(24.0, 42.0)

	match resource_type:
		"tree":
			sprite_w = 32
			sprite_h = 48
			fallback_color = Color(0.24, 0.56, 0.24, 1.0)
			col_size = Vector2(24.0, 42.0)
		"poison_tree":
			sprite_w = 32
			sprite_h = 48
			fallback_color = Color(0.42, 0.22, 0.52, 1.0)
			col_size = Vector2(24.0, 42.0)
		"rock":
			sprite_w = 24
			sprite_h = 24
			fallback_color = Color(0.50, 0.52, 0.56, 1.0)
			col_size = Vector2(22.0, 22.0)
		"copper_rock":
			sprite_w = 24
			sprite_h = 24
			fallback_color = Color(0.75, 0.44, 0.24, 1.0)
			col_size = Vector2(22.0, 22.0)
		"coal_rock":
			sprite_w = 24
			sprite_h = 24
			fallback_color = Color(0.18, 0.18, 0.24, 1.0)
			col_size = Vector2(22.0, 22.0)
		"iron_rock":
			sprite_w = 24
			sprite_h = 24
			fallback_color = Color(0.42, 0.48, 0.58, 1.0)
			col_size = Vector2(22.0, 22.0)
		"herb":
			sprite_w = 16
			sprite_h = 16
			fallback_color = Color(0.32, 0.78, 0.36, 1.0)
			col_size = Vector2(18.0, 16.0)
		"pot":
			sprite_w = 16
			sprite_h = 16
			fallback_color = Color(0.78, 0.44, 0.24, 1.0)
			col_size = Vector2(18.0, 16.0)

	_sprite_height = float(sprite_h)

	if _sprite != null:
		var sprite_path: String = String(_def.get("sprite", ""))
		var tex: Texture2D = DataRegistry.load_texture(sprite_path)
		if tex == null:
			tex = EntityVFX.make_fallback_texture(sprite_w, sprite_h, fallback_color)
		_sprite.texture = tex
		_sprite.position = Vector2(0.0, -float(sprite_h) * 0.5)
		_sprite.scale = Vector2.ONE
		_sprite.visible = true
		_sprite.modulate = Color.WHITE

	if _collision_shape != null:
		var rect := RectangleShape2D.new()
		rect.size = col_size
		_collision_shape.shape = rect
		_collision_shape.position = Vector2(0.0, -col_size.y * 0.5)
		_collision_shape.set_deferred("disabled", false)

	queue_redraw()


func _on_depleted() -> void:
	_is_depleted = true
	_respawn_timer = RESPAWN_SECONDS
	if _sprite != null:
		_sprite.visible = false
	if _collision_shape != null:
		_collision_shape.set_deferred("disabled", true)

	var parent_node: Node = get_parent()
	var drops: Array = _def.get("drops", [])
	for drop_entry in drops:
		if not (drop_entry is Dictionary):
			continue
		var drop_dict: Dictionary = drop_entry
		var chance: float = float(drop_dict.get("chance", 1.0))
		if randf() <= chance:
			var min_amt: int = int(drop_dict.get("min", 1))
			var max_amt: int = int(drop_dict.get("max", min_amt))
			var qty: int = randi_range(min_amt, maxi(min_amt, max_amt))
			var drop_item_id: String = String(drop_dict.get("item_id", ""))
			if qty > 0 and not drop_item_id.is_empty() and parent_node != null:
				var loot := LOOT_DROP_SCENE.instantiate() as Node2D
				if loot != null:
					var spawn_world: Vector2 = global_position + Vector2(randf_range(-6.0, 6.0), -10.0)
					loot.position = (parent_node as Node2D).to_local(spawn_world) if parent_node is Node2D else spawn_world
					if loot.has_method("setup_loot"):
						loot.setup_loot(drop_item_id, qty)
					parent_node.call_deferred("add_child", loot)

	EventBus.resource_harvested.emit(resource_type, global_position)
	queue_redraw()


func _process(delta: float) -> void:
	if _toast_cooldown > 0.0:
		_toast_cooldown = maxf(0.0, _toast_cooldown - delta)

	if _is_depleted:
		_respawn_timer -= delta
		if _respawn_timer <= 0.0:
			_respawn_node()
		return

	if _shake_timer > 0.0:
		_shake_timer = maxf(0.0, _shake_timer - delta)
		if _sprite != null:
			_sprite.position.x = sin(_shake_timer * 68.0) * 3.2 * _shake_dir if _shake_timer > 0.0 else 0.0
	if _sprite != null and _sprite.scale != Vector2.ONE:
		_sprite.scale = _sprite.scale.lerp(Vector2.ONE, minf(1.0, delta * 18.0))

	if _flash_timer > 0.0:
		_flash_timer = maxf(0.0, _flash_timer - delta)
		if _sprite != null:
			_sprite.modulate = Color(2.2, 2.2, 2.2, 1.0) if _flash_timer > 0.0 else Color.WHITE


func _respawn_node() -> void:
	_is_depleted = false
	current_hp = max_hp
	if _sprite != null:
		_sprite.visible = true
		_sprite.position.x = 0.0
		_sprite.modulate = Color.WHITE
	if _collision_shape != null:
		_collision_shape.set_deferred("disabled", false)
	queue_redraw()


func _draw() -> void:
	if _is_depleted or current_hp >= max_hp or current_hp <= 0:
		return
	var bar_w: float = 20.0
	var bar_h: float = 3.0
	var bar_pos := Vector2(-bar_w * 0.5, -_sprite_height - 6.0)
	draw_rect(Rect2(bar_pos - Vector2(1.0, 1.0), Vector2(bar_w + 2.0, bar_h + 2.0)), Color(0.08, 0.08, 0.12, 0.9))
	var ratio: float = clampf(float(current_hp) / float(max_hp), 0.0, 1.0)
	draw_rect(Rect2(bar_pos, Vector2(bar_w * ratio, bar_h)), Color(0.92, 0.78, 0.25, 1.0))
