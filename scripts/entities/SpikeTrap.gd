extends Area2D
## Ground wooden spike trap that periodically damages and briefly slows/knocks back monsters.
## Contract: docs/CONTRACTS.md Section 7.6 (Area2D, Layer 4 / Mask 4 Monster, group "placed_traps").

const EntityVFX = preload("res://scripts/entities/EntityVFX.gd")

const TRAP_SPRITE_PATH: String = "res://assets/sprites/placed_spike_trap.png"
const TRIGGER_INTERVAL: float = 0.7
const DURABILITY_COST_PER_TRIGGER: int = 5

var max_hp: int = 90
var current_hp: int = 90
var trap_damage: int = 10

var _sprite: Sprite2D = null
var _collision_shape: CollisionShape2D = null
var _nodes_built: bool = false
var _trigger_cooldown: float = 0.0
var _flash_timer: float = 0.0


func _ready() -> void:
	add_to_group("placed_traps")
	collision_layer = 8
	collision_mask = 4
	monitoring = true
	monitorable = false
	z_index = 4
	_build_nodes()
	queue_redraw()


func setup_trap(p_damage: int = 10, p_max_hp: int = 90) -> void:
	trap_damage = maxi(1, p_damage)
	max_hp = maxi(1, p_max_hp)
	current_hp = max_hp
	if _nodes_built:
		queue_redraw()


func _build_nodes() -> void:
	if _nodes_built:
		return
	_nodes_built = true

	_sprite = Sprite2D.new()
	_sprite.name = "Sprite2D"
	_sprite.position = Vector2(0.0, -8.0)
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var tex: Texture2D = DataRegistry.load_texture(TRAP_SPRITE_PATH)
	if tex == null:
		tex = EntityVFX.make_fallback_texture(24, 16, Color(0.62, 0.44, 0.24, 1.0))
	_sprite.texture = tex
	add_child(_sprite)

	_collision_shape = CollisionShape2D.new()
	_collision_shape.name = "CollisionShape2D"
	var rect := RectangleShape2D.new()
	rect.size = Vector2(24.0, 16.0)
	_collision_shape.shape = rect
	_collision_shape.position = Vector2(0.0, -8.0)
	add_child(_collision_shape)


func _physics_process(delta: float) -> void:
	if current_hp <= 0:
		return
	if get_tree() == null or get_tree().paused or bool(get_tree().get_meta("modal_open", false)):
		return

	if _flash_timer > 0.0:
		_flash_timer = maxf(0.0, _flash_timer - delta)
		if _sprite != null:
			_sprite.modulate = Color(1.8, 1.2, 1.1, 1.0) if _flash_timer > 0.0 else Color.WHITE

	if _trigger_cooldown > 0.0:
		_trigger_cooldown = maxf(0.0, _trigger_cooldown - delta)
		return

	var victims: Array[Node] = _collect_overlapping_monsters()
	if victims.is_empty():
		return

	_trigger_cooldown = TRIGGER_INTERVAL
	_flash_timer = 0.14
	for mob in victims:
		if not is_instance_valid(mob) or mob.is_queued_for_deletion():
			continue
		if mob.has_method("take_hit"):
			var mob_pos: Vector2 = (mob as Node2D).global_position
			var kb_dir: float = signf(mob_pos.x - global_position.x)
			if absf(kb_dir) < 0.01:
				kb_dir = 1.0
			mob.take_hit(trap_damage, kb_dir * 0.45, 0, 0.0)
			# Brief slow on monster velocity
			if mob is CharacterBody2D:
				var cb := mob as CharacterBody2D
				cb.velocity.x *= 0.35

	current_hp = maxi(0, current_hp - DURABILITY_COST_PER_TRIGGER)
	queue_redraw()
	if current_hp <= 0:
		queue_free()


func _collect_overlapping_monsters() -> Array[Node]:
	var victims: Array[Node] = []
	for body in get_overlapping_bodies():
		if body.is_in_group("monsters") and not victims.has(body):
			victims.append(body)

	# Proximity supplement so traps reliably trigger even on initial spawn frames
	if get_tree() != null:
		for node in get_tree().get_nodes_in_group("monsters"):
			if not (node is Node2D) or victims.has(node) or node.is_queued_for_deletion():
				continue
			var n2d := node as Node2D
			var half_w: float = 26.0 if node.is_in_group("boss") else 16.0
			var dx: float = absf(n2d.global_position.x - global_position.x)
			var dy: float = absf(n2d.global_position.y - global_position.y)
			if dx <= half_w and dy <= 18.0:
				victims.append(node)
	return victims


func _draw() -> void:
	if current_hp >= max_hp or current_hp <= 0:
		return
	var bar_w: float = 22.0
	var bar_h: float = 3.0
	var bar_pos := Vector2(-bar_w * 0.5, -21.0)
	draw_rect(Rect2(bar_pos - Vector2(1.0, 1.0), Vector2(bar_w + 2.0, bar_h + 2.0)), Color(0.08, 0.08, 0.1, 0.9))
	var ratio: float = clampf(float(current_hp) / float(max_hp), 0.0, 1.0)
	draw_rect(Rect2(bar_pos, Vector2(bar_w * ratio, bar_h)), Color(0.92, 0.56, 0.24, 1.0))
