extends CharacterBody2D
## Dropped item pickup with bounce physics, gentle bobbing, and player magnetism.
## Contract: docs/CONTRACTS.md Section 6 (Layer 4 ResourceLoot, mask Layer 1 Terrain).

const EntityVFX = preload("res://scripts/entities/EntityVFX.gd")

const GRAVITY: float = 580.0
const MAX_FALL_SPEED: float = 300.0
const MAGNET_RADIUS: float = 28.0
const PICKUP_RADIUS: float = 16.0
const MAGNET_SPEED: float = 165.0

@export var item_id: String = "wood"
@export var amount: int = 1

var _sprite: Sprite2D = null
var _collision_shape: CollisionShape2D = null
var _count_label: Label = null
var _nodes_built: bool = false
var _bob_time: float = 0.0
var _pickup_delay: float = 0.22
var _picked_up: bool = false


func _ready() -> void:
	add_to_group("loot_drops")
	collision_layer = 8
	collision_mask = 1
	z_index = 12
	_build_nodes()
	_refresh_visuals()
	# Give a lively upward bounce upon spawning
	velocity = Vector2(randf_range(-52.0, 52.0), randf_range(-160.0, -115.0))


func setup_loot(p_item_id: String, p_amount: int = 1) -> void:
	item_id = p_item_id
	amount = maxi(1, p_amount)
	if _nodes_built:
		_refresh_visuals()


func _build_nodes() -> void:
	if _nodes_built:
		return
	_nodes_built = true

	_sprite = Sprite2D.new()
	_sprite.name = "Sprite2D"
	_sprite.position = Vector2(0.0, -8.0)
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_sprite)

	_count_label = Label.new()
	_count_label.name = "CountLabel"
	_count_label.position = Vector2(-10.0, -21.0)
	_count_label.custom_minimum_size = Vector2(20.0, 10.0)
	_count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_count_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_count_label.add_theme_font_size_override("font_size", 7)
	_count_label.add_theme_color_override("font_color", Color(1.0, 0.96, 0.72))
	_count_label.add_theme_color_override("font_outline_color", Color(0.06, 0.06, 0.1))
	_count_label.add_theme_constant_override("outline_size", 2)
	add_child(_count_label)

	_collision_shape = CollisionShape2D.new()
	_collision_shape.name = "CollisionShape2D"
	var rect := RectangleShape2D.new()
	rect.size = Vector2(10.0, 10.0)
	_collision_shape.shape = rect
	_collision_shape.position = Vector2(0.0, -5.0)
	add_child(_collision_shape)


func _refresh_visuals() -> void:
	if _sprite == null:
		return
	var icon_path: String = DataRegistry.get_item_icon_path(item_id)
	var tex: Texture2D = DataRegistry.load_texture(icon_path)
	if tex == null:
		tex = EntityVFX.make_fallback_texture(16, 16, Color(0.95, 0.78, 0.30, 1.0))
	_sprite.texture = tex
	if _count_label != null:
		_count_label.text = ("x%d" % amount) if amount > 1 else ""
		_count_label.visible = amount > 1


func _physics_process(delta: float) -> void:
	if _picked_up:
		return
	if global_position.y > 700.0:
		queue_free()
		return

	_bob_time += delta
	if _pickup_delay > 0.0:
		_pickup_delay = maxf(0.0, _pickup_delay - delta)

	var player: Node2D = _find_player()
	var magnetized: bool = false

	if player != null and _pickup_delay <= 0.0:
		var target_pos: Vector2 = player.global_position + Vector2(0.0, -12.0)
		var dist: float = global_position.distance_to(target_pos)
		if dist <= PICKUP_RADIUS:
			_try_pickup()
			return
		elif dist <= MAGNET_RADIUS:
			magnetized = true
			var dir: Vector2 = (target_pos - global_position).normalized()
			velocity = dir * MAGNET_SPEED
			move_and_slide()
			if global_position.distance_to(target_pos) <= PICKUP_RADIUS:
				_try_pickup()
				return

	if not magnetized:
		velocity.y = minf(velocity.y + GRAVITY * delta, MAX_FALL_SPEED)
		if is_on_floor():
			velocity.x = move_toward(velocity.x, 0.0, 220.0 * delta)
		move_and_slide()

	if _sprite != null:
		var bob_offset: float = sin(_bob_time * 4.8) * 2.0 if is_on_floor() else 0.0
		_sprite.position.y = -8.0 + bob_offset


func _try_pickup() -> void:
	if _picked_up or amount <= 0:
		return
	var leftover: int = InventoryManager.add_item(item_id, amount)
	var picked: int = amount - leftover
	if picked > 0:
		AudioManager.play_sfx("sfx_pickup")
		EventBus.item_picked_up.emit(item_id, picked)
		var item_def: Dictionary = DataRegistry.get_item(item_id)
		var item_name: String = String(item_def.get("name", item_id))
		EntityVFX.spawn_floating_text(
			get_parent(),
			global_position + Vector2(0.0, -16.0),
			"+%d %s" % [picked, item_name],
			Color(0.98, 0.96, 0.62)
		)
		if leftover <= 0:
			_picked_up = true
			queue_free()
		else:
			amount = leftover
			_pickup_delay = 0.8
			_refresh_visuals()
	else:
		# Inventory full; pause magnetism briefly to avoid busy loop
		_pickup_delay = 1.0


func _find_player() -> Node2D:
	if get_tree() == null:
		return null
	var players: Array[Node] = get_tree().get_nodes_in_group("player")
	if players.is_empty():
		return null
	return players[0] as Node2D
