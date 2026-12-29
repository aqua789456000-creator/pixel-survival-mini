extends StaticBody2D
## Placeable wooden barricade that blocks monsters and breaks when its durability reaches zero.
## Contract: docs/CONTRACTS.md Section 6 (StaticBody2D, Layer 1 Terrain, group "placed_walls").

const EntityVFX = preload("res://scripts/entities/EntityVFX.gd")

const WALL_SPRITE_PATH: String = "res://assets/sprites/placed_wood_wall.png"

var max_hp: int = 50
var current_hp: int = 50

var _sprite: Sprite2D = null
var _collision_shape: CollisionShape2D = null
var _nodes_built: bool = false
var _shake_timer: float = 0.0
var _flash_timer: float = 0.0


func _ready() -> void:
	add_to_group("placed_walls")
	collision_layer = 1
	collision_mask = 0
	z_index = 4
	_build_nodes()
	queue_redraw()


func setup_wall(p_max_hp: int = 50) -> void:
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
	AudioManager.play_sfx("sfx_chop", 0.88)
	EntityVFX.spawn_floating_text(
		get_parent(),
		global_position + Vector2(0.0, -34.0),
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
	_sprite.position = Vector2(0.0, -16.0)
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var tex: Texture2D = DataRegistry.load_texture(WALL_SPRITE_PATH)
	if tex == null:
		tex = EntityVFX.make_fallback_texture(16, 32, Color(0.58, 0.36, 0.18, 1.0))
	_sprite.texture = tex
	add_child(_sprite)

	_collision_shape = CollisionShape2D.new()
	_collision_shape.name = "CollisionShape2D"
	var rect := RectangleShape2D.new()
	rect.size = Vector2(16.0, 32.0)
	_collision_shape.shape = rect
	_collision_shape.position = Vector2(0.0, -16.0)
	add_child(_collision_shape)


func _process(delta: float) -> void:
	if _shake_timer > 0.0:
		_shake_timer = maxf(0.0, _shake_timer - delta)
		if _sprite != null:
			_sprite.position.x = sin(_shake_timer * 65.0) * 2.0 if _shake_timer > 0.0 else 0.0
	if _flash_timer > 0.0:
		_flash_timer = maxf(0.0, _flash_timer - delta)
		if _sprite != null:
			_sprite.modulate = Color(1.7, 1.4, 1.2, 1.0) if _flash_timer > 0.0 else Color.WHITE


func _draw() -> void:
	if current_hp >= max_hp or current_hp <= 0:
		return
	var bar_w: float = 18.0
	var bar_h: float = 3.0
	var bar_pos := Vector2(-bar_w * 0.5, -37.0)
	draw_rect(Rect2(bar_pos - Vector2(1.0, 1.0), Vector2(bar_w + 2.0, bar_h + 2.0)), Color(0.08, 0.08, 0.1, 0.9))
	var ratio: float = clampf(float(current_hp) / float(max_hp), 0.0, 1.0)
	draw_rect(Rect2(bar_pos, Vector2(bar_w * ratio, bar_h)), Color(0.88, 0.62, 0.28, 1.0))
