extends Node2D
## Invulnerable combat pet companion that follows the player, auto-attacks nearby monsters,
## and optionally heals the owner on an interval.
## Contract: docs/CONTRACTS.md Section 7.6 (Node2D, group "pets", setup_pet(pet_id, owner)).

const EntityVFX = preload("res://scripts/entities/EntityVFX.gd")

const TELEPORT_DISTANCE: float = 220.0
const FOLLOW_LERP_SPEED: float = 7.5
const BOLT_SPEED: float = 340.0

@export var pet_id: String = "pet_green_slime"

var pet_name: String = "迷你绿史莱姆"
var attack_damage: int = 7
var attack_interval: float = 1.3
var attack_range: float = 110.0
var poison_dps: int = 0
var poison_duration: float = 0.0
var heal_owner_amount: int = 1
var heal_owner_interval: float = 8.0

var _owner: Node2D = null
var _sprite: Sprite2D = null
var _nodes_built: bool = false
var _attack_timer: float = 0.5
var _heal_timer: float = 8.0
var _anim_timer: float = 0.0
var _bob_time: float = 0.0
var _facing_dir: float = 1.0
var _lunge_offset: Vector2 = Vector2.ZERO


func _ready() -> void:
	add_to_group("pets")
	z_index = 11
	_build_nodes()
	_apply_pet_def()


func setup_pet(p_pet_id: String, p_owner: Node2D) -> void:
	pet_id = p_pet_id if not p_pet_id.is_empty() else "pet_green_slime"
	_owner = p_owner
	if _nodes_built:
		_apply_pet_def()


func _build_nodes() -> void:
	if _nodes_built:
		return
	_nodes_built = true

	_sprite = Sprite2D.new()
	_sprite.name = "Sprite2D"
	_sprite.hframes = 4
	_sprite.vframes = 1
	_sprite.frame = 0
	_sprite.position = Vector2(0.0, -8.0)
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_sprite)


func _apply_pet_def() -> void:
	var def: Dictionary = DataRegistry.get_pet(pet_id)
	if def.is_empty():
		def = DataRegistry.get_pet("pet_green_slime")
		pet_id = "pet_green_slime"

	pet_name = String(def.get("name", "迷你绿史莱姆"))
	attack_damage = maxi(1, int(def.get("attack_damage", 7)))
	attack_interval = maxf(0.3, float(def.get("attack_interval", 1.3)))
	attack_range = maxf(40.0, float(def.get("attack_range", 110.0)))
	poison_dps = int(def.get("poison_dps", 0))
	poison_duration = float(def.get("poison_duration", 0.0))
	heal_owner_amount = int(def.get("heal_owner_amount", 0))
	heal_owner_interval = float(def.get("heal_owner_interval", 0.0))

	_attack_timer = minf(_attack_timer, attack_interval * 0.45)
	if heal_owner_interval > 0.0:
		_heal_timer = heal_owner_interval

	if _sprite != null:
		var sheet_path: String = String(def.get("sprite_sheet", ""))
		var tex: Texture2D = DataRegistry.load_texture(sheet_path)
		if tex == null:
			var fallback_col := Color(0.35, 0.88, 0.42, 1.0) if pet_id == "pet_green_slime" else Color(0.65, 0.28, 0.88, 1.0)
			tex = EntityVFX.make_fallback_sheet(16, 16, 4, fallback_col)
		_sprite.texture = tex
		_sprite.hframes = 4
		_sprite.vframes = 1


func _physics_process(delta: float) -> void:
	if get_tree() == null or get_tree().paused or bool(get_tree().get_meta("modal_open", false)):
		return

	_bob_time += delta
	_lunge_offset = _lunge_offset.lerp(Vector2.ZERO, minf(1.0, delta * 12.0))

	if _owner == null or not is_instance_valid(_owner):
		_owner = _find_player()

	if _owner != null and is_instance_valid(_owner):
		_follow_owner(delta)
		_update_owner_heal(delta)

	_update_combat(delta)
	_update_visuals(delta)


func _follow_owner(delta: float) -> void:
	var owner_dir: float = 1.0
	if "_facing_dir" in _owner:
		owner_dir = float(_owner.get("_facing_dir"))
	var hover_y: float = -18.0 if pet_id == "pet_venom_imp" else -2.0
	var desired_pos: Vector2 = _owner.global_position + Vector2(-owner_dir * 22.0, hover_y)
	var dist_to_owner: float = global_position.distance_to(_owner.global_position)

	if dist_to_owner > TELEPORT_DISTANCE:
		global_position = desired_pos
	else:
		var prev_x: float = global_position.x
		global_position = global_position.lerp(desired_pos, minf(1.0, delta * FOLLOW_LERP_SPEED))
		var move_dx: float = global_position.x - prev_x
		if absf(move_dx) > 0.2:
			_facing_dir = 1.0 if move_dx > 0.0 else -1.0
		else:
			_facing_dir = owner_dir


func _update_owner_heal(delta: float) -> void:
	if heal_owner_amount <= 0 or heal_owner_interval <= 0.0:
		return
	_heal_timer -= delta
	if _heal_timer > 0.0:
		return
	_heal_timer = heal_owner_interval
	if _owner == null or not is_instance_valid(_owner) or not _owner.has_method("heal"):
		return
	var cur_hp: int = int(_owner.get("current_hp")) if "current_hp" in _owner else 0
	var max_hp_val: int = int(_owner.get("max_hp")) if "max_hp" in _owner else 0
	if cur_hp > 0 and cur_hp < max_hp_val:
		_owner.heal(heal_owner_amount)


func _update_combat(delta: float) -> void:
	if _attack_timer > 0.0:
		_attack_timer = maxf(0.0, _attack_timer - delta)
		return

	var target: Node2D = _find_nearest_monster()
	if target == null:
		return

	_attack_timer = attack_interval
	var target_center: Vector2 = target.global_position + Vector2(0.0, -22.0 if target.is_in_group("boss") else -12.0)
	var pet_center: Vector2 = global_position + Vector2(0.0, -8.0)
	var aim_vec: Vector2 = target_center - pet_center
	_facing_dir = 1.0 if aim_vec.x >= 0.0 else -1.0

	if pet_id == "pet_venom_imp" or poison_dps > 0:
		AudioManager.play_sfx("sfx_turret_shoot", 1.32)
		EntityVFX.spawn_ally_bolt(
			get_parent(),
			pet_center,
			aim_vec,
			BOLT_SPEED,
			attack_damage,
			poison_dps,
			poison_duration,
			Color(0.68, 0.96, 0.36, 1.0),
			attack_range + 45.0
		)
	else:
		# Melee lunge attack for mini green slime
		_lunge_offset = aim_vec.normalized() * minf(16.0, aim_vec.length() * 0.45)
		AudioManager.play_sfx("sfx_slime_jump", 1.35)
		EntityVFX.spawn_slash_arc(
			get_parent(),
			target_center,
			_facing_dir,
			Color(0.42, 0.96, 0.48, 0.9),
			12.0
		)
		if target.has_method("take_hit"):
			target.take_hit(attack_damage, _facing_dir * 0.55, poison_dps, poison_duration)


func _find_nearest_monster() -> Node2D:
	if get_tree() == null:
		return null
	var nearest: Node2D = null
	var best_dist: float = attack_range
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
	_sprite.flip_h = (_facing_dir < 0.0)
	_anim_timer += delta * (7.5 if pet_id == "pet_venom_imp" else 5.5)
	_sprite.frame = int(_anim_timer) % 4
	var bob_y: float = sin(_bob_time * (6.5 if pet_id == "pet_venom_imp" else 8.0)) * (3.0 if pet_id == "pet_venom_imp" else 2.2)
	if pet_id == "pet_green_slime":
		bob_y = -absf(bob_y)
	_sprite.position = Vector2(0.0, -8.0 + bob_y) + _lunge_offset


func _find_player() -> Node2D:
	if get_tree() == null:
		return null
	var players: Array[Node] = get_tree().get_nodes_in_group("player")
	if players.is_empty():
		return null
	return players[0] as Node2D
