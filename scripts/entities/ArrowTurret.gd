extends StaticBody2D
## Automatic wooden-iron crossbow turret that scans nearby monsters and fires pixel bolts.
## Also serves as a 120 HP destructible defense compatible with "placed_walls" take_wall_damage().
## Contract: docs/CONTRACTS.md Section 7.6 (StaticBody2D, Layer 1, groups "placed_traps" & "placed_walls").

const EntityVFX = preload("res://scripts/entities/EntityVFX.gd")

const TURRET_SPRITE_PATH: String = "res://assets/sprites/placed_arrow_turret.png"
const BOLT_SPEED: float = 380.0

var max_hp: int = 120
var current_hp: int = 120
var turret_damage: int = 14
var turret_interval: float = 1.1
var turret_range: float = 170.0

var _sprite: Sprite2D = null
var _collision_shape: CollisionShape2D = null
var _nodes_built: bool = false
var _fire_timer: float = 0.35
var _recoil_timer: float = 0.0
var _shake_timer: float = 0.0
var _flash_timer: float = 0.0
var _facing_dir: float = 1.0


func _ready() -> void:
	add_to_group("placed_traps")
	add_to_group("placed_walls")
	collision_layer = 1
	collision_mask = 0
	z_index = 5
	_build_nodes()
	queue_redraw()


func setup_turret(
	p_damage: int = 14,
	p_interval: float = 1.1,
	p_range: float = 170.0,
	p_max_hp: int = 120
) -> void:
	turret_damage = maxi(1, p_damage)
	turret_interval = maxf(0.25, p_interval)
	turret_range = maxf(40.0, p_range)
	max_hp = maxi(1, p_max_hp)
	current_hp = max_hp
	if _nodes_built:
		queue_redraw()


func take_wall_damage(amount: int) -> void:
	if amount <= 0 or current_hp <= 0:
		return
	current_hp = maxi(0, current_hp - amount)
	_shake_timer = 0.14
	_flash_timer = 0.10
	AudioManager.play_sfx("sfx_chop", 0.85)
	EntityVFX.spawn_floating_text(
		get_parent(),
		global_position + Vector2(0.0, -30.0),
		"-%d" % amount,
		Color(0.95, 0.72, 0.42)
	)
	queue_redraw()
	if current_hp <= 0:
		queue_free()


func _build_nodes() -> void:
	if _nodes_built:
		return
	_nodes_built = true

	_sprite = Sprite2D.new()
	_sprite.name = "Sprite2D"
	_sprite.position = Vector2(0.0, -12.0)
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var tex: Texture2D = DataRegistry.load_texture(TURRET_SPRITE_PATH)
	if tex == null:
		tex = EntityVFX.make_fallback_texture(24, 24, Color(0.48, 0.44, 0.36, 1.0))
	_sprite.texture = tex
	add_child(_sprite)

	_collision_shape = CollisionShape2D.new()
	_collision_shape.name = "CollisionShape2D"
	var rect := RectangleShape2D.new()
	rect.size = Vector2(20.0, 24.0)
	_collision_shape.shape = rect
	_collision_shape.position = Vector2(0.0, -12.0)
	add_child(_collision_shape)


func _physics_process(delta: float) -> void:
	if current_hp <= 0:
		return
	if get_tree() == null or get_tree().paused or bool(get_tree().get_meta("modal_open", false)):
		return

	_update_visuals(delta)

	if _fire_timer > 0.0:
		_fire_timer = maxf(0.0, _fire_timer - delta)
		return

	var target: Node2D = _find_nearest_monster()
	if target == null:
		return

	_fire_at(target)


func _fire_at(target: Node2D) -> void:
	_fire_timer = turret_interval
	_recoil_timer = 0.12
	var target_center: Vector2 = target.global_position + Vector2(0.0, -22.0 if target.is_in_group("boss") else -12.0)
	var muzzle_pos: Vector2 = global_position + Vector2(0.0, -15.0)
	var aim_vec: Vector2 = target_center - muzzle_pos
	_facing_dir = 1.0 if aim_vec.x >= 0.0 else -1.0
	if _sprite != null:
		_sprite.flip_h = (_facing_dir < 0.0)

	AudioManager.play_sfx("sfx_turret_shoot")
	EntityVFX.spawn_ally_bolt(
		get_parent(),
		muzzle_pos + Vector2(_facing_dir * 8.0, 0.0),
		aim_vec,
		BOLT_SPEED,
		turret_damage,
		0,
		0.0,
		Color(1.0, 0.92, 0.48, 1.0),
		turret_range + 50.0
	)


func _find_nearest_monster() -> Node2D:
	if get_tree() == null:
		return null
	var nearest: Node2D = null
	var best_dist: float = turret_range
	for node in get_tree().get_nodes_in_group("monsters"):
		if not (node is Node2D) or not is_instance_valid(node) or node.is_queued_for_deletion():
			continue
		var n2d := node as Node2D
		var d: float = global_position.distance_to(n2d.global_position)
		if d <= best_dist:
			best_dist = d
			nearest = n2d
	return nearest


func _update_visuals(delta: float) -> void:
	if _sprite == null:
		return
	var offset_x: float = 0.0
	if _shake_timer > 0.0:
		_shake_timer = maxf(0.0, _shake_timer - delta)
		if _shake_timer > 0.0:
			offset_x += sin(_shake_timer * 65.0) * 2.0
	if _recoil_timer > 0.0:
		_recoil_timer = maxf(0.0, _recoil_timer - delta)
		if _recoil_timer > 0.0:
			offset_x -= _facing_dir * 2.5
	_sprite.position.x = offset_x

	if _flash_timer > 0.0:
		_flash_timer = maxf(0.0, _flash_timer - delta)
		_sprite.modulate = Color(1.7, 1.4, 1.2, 1.0) if _flash_timer > 0.0 else Color.WHITE


func _draw() -> void:
	if current_hp >= max_hp or current_hp <= 0:
		return
	var bar_w: float = 22.0
	var bar_h: float = 3.0
	var bar_pos := Vector2(-bar_w * 0.5, -29.0)
	draw_rect(Rect2(bar_pos - Vector2(1.0, 1.0), Vector2(bar_w + 2.0, bar_h + 2.0)), Color(0.08, 0.08, 0.1, 0.9))
	var ratio: float = clampf(float(current_hp) / float(max_hp), 0.0, 1.0)
	draw_rect(Rect2(bar_pos, Vector2(bar_w * ratio, bar_h)), Color(0.42, 0.78, 0.95, 1.0))
