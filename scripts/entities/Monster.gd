extends CharacterBody2D
## Standard enemy entity supporting green_slime (slime_hop), grass_beetle (patrol_charge),
## and venom_slime (venom_hop with poison contact).
## Contract: docs/CONTRACTS.md Section 3.2 & Section 6 (Layer 3 Monster, mask Layer 1 Terrain).

const EntityVFX = preload("res://scripts/entities/EntityVFX.gd")
const LOOT_DROP_SCENE: PackedScene = preload("res://scenes/entities/LootDrop.tscn")

const GRAVITY: float = 640.0
const MAX_FALL_SPEED: float = 340.0
const SFX_HEAR_DISTANCE: float = 240.0

@export var monster_id: String = "green_slime"

var max_hp: int = 20
var current_hp: int = 20
var contact_damage: int = 6
var move_speed: float = 48.0
var jump_velocity: float = -165.0
var jump_interval: float = 1.35
var ai_type: String = "slime_hop"
var contact_poison_duration: float = 0.0
var coin_drop: int = 4
var drops: Array = []
var relentless_aggro: bool = false

var _sprite: Sprite2D = null
var _collision_shape: CollisionShape2D = null
var _hurtbox_area: Area2D = null
var _nodes_built: bool = false
var _facing_dir: float = -1.0
var _patrol_dir: float = -1.0
var _jump_timer: float = 0.8
var _anim_timer: float = 0.0
var _hurt_flash_timer: float = 0.0
var _wall_attack_cooldown: float = 0.0
var _poison_dps: int = 0
var _poison_timer: float = 0.0
var _poison_tick_acc: float = 0.0
var _is_dead: bool = false
var _spawn_origin: Vector2 = Vector2.ZERO
var _spawn_origin_recorded: bool = false


func _ready() -> void:
	add_to_group("monsters")
	collision_layer = 4
	collision_mask = 1
	z_index = 8
	_patrol_dir = -1.0 if randf() < 0.5 else 1.0
	_facing_dir = _patrol_dir
	_build_nodes()
	_apply_monster_def()


func setup_monster(p_monster_id: String) -> void:
	monster_id = p_monster_id
	if _nodes_built:
		_apply_monster_def()


var _sprite_scale_bounce: Vector2 = Vector2.ONE


func take_hit(
	damage: int,
	knockback_dir: float,
	poison_dps: int = 0,
	poison_duration: float = 0.0
) -> void:
	take_hit_detailed(damage, knockback_dir, poison_dps, poison_duration, 145.0, false)


func take_hit_detailed(
	damage: int,
	knockback_dir: float,
	poison_dps: int = 0,
	poison_duration: float = 0.0,
	knockback_force: float = 145.0,
	is_crit: bool = false
) -> void:
	if _is_dead:
		return
	var dmg: int = maxi(1, damage)
	current_hp = maxi(0, current_hp - dmg)
	_hurt_flash_timer = 0.16
	_sprite_scale_bounce = Vector2(1.42, 0.64) if is_crit else Vector2(1.30, 0.74)

	if absf(knockback_dir) > 0.01 and knockback_force > 1.0:
		velocity.x = signf(knockback_dir) * knockback_force
		velocity.y = minf(velocity.y, -110.0 if knockback_force >= 180.0 else -88.0)

	AudioManager.play_sfx("sfx_hit_mob")
	var spark_col: Color = _get_monster_blood_color()
	EntityVFX.spawn_hit_sparks(
		get_parent(),
		global_position + Vector2(0.0, -14.0),
		Color(1.0, 0.90, 0.28) if is_crit else spark_col,
		Color.WHITE,
		12 if is_crit else 8,
		knockback_dir,
		125.0 if is_crit else 92.0
	)
	var text_col: Color = Color(1.0, 0.88, 0.22) if is_crit else (Color(0.82, 0.45, 1.0) if (poison_dps > 0 and poison_duration > 0.0) else Color.WHITE)
	var label_str: String = "★%d!" % dmg if is_crit else "-%d" % dmg
	EntityVFX.spawn_floating_text(
		get_parent(),
		global_position + Vector2(0.0, -30.0),
		label_str,
		text_col,
		is_crit
	)

	if poison_dps > 0 and poison_duration > 0.0:
		_poison_dps = maxi(_poison_dps, poison_dps)
		_poison_timer = maxf(_poison_timer, poison_duration)

	queue_redraw()
	if current_hp <= 0:
		EntityVFX.spawn_hit_sparks(get_parent(), global_position + Vector2(0.0, -14.0), spark_col, Color(1.0, 0.95, 0.65), 14, 0.0, 120.0)
		_die()


func _get_monster_blood_color() -> Color:
	match monster_id:
		"pink_slime":
			return Color("#f6757a")
		"fira":
			return Color("#f77622")
		"mummy":
			return Color("#ead4aa")
		"venom_slime":
			return Color("#b55088")
		"grass_beetle":
			return Color("#d77643")
		_:
			return Color("#63c74d")


func _build_nodes() -> void:
	if _nodes_built:
		return
	_nodes_built = true

	_sprite = Sprite2D.new()
	_sprite.name = "Sprite2D"
	_sprite.hframes = 4
	_sprite.vframes = 1
	_sprite.frame = 0
	_sprite.position = Vector2(0.0, -16.0)
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_sprite)

	_collision_shape = CollisionShape2D.new()
	_collision_shape.name = "CollisionShape2D"
	var rect := RectangleShape2D.new()
	rect.size = Vector2(18.0, 18.0)
	_collision_shape.shape = rect
	_collision_shape.position = Vector2(0.0, -9.0)
	add_child(_collision_shape)

	_hurtbox_area = Area2D.new()
	_hurtbox_area.name = "ContactArea"
	_hurtbox_area.collision_layer = 0
	_hurtbox_area.collision_mask = 2
	_hurtbox_area.monitoring = true
	_hurtbox_area.monitorable = false
	var hurt_shape := CollisionShape2D.new()
	var hurt_rect := RectangleShape2D.new()
	hurt_rect.size = Vector2(20.0, 18.0)
	hurt_shape.shape = hurt_rect
	hurt_shape.position = Vector2(0.0, -9.0)
	_hurtbox_area.add_child(hurt_shape)
	add_child(_hurtbox_area)


func _apply_monster_def() -> void:
	var def: Dictionary = DataRegistry.get_monster(monster_id)
	if def.is_empty():
		def = DataRegistry.get_monster("green_slime")
		monster_id = "green_slime"

	max_hp = maxi(1, int(def.get("max_hp", 20)))
	current_hp = max_hp
	contact_damage = maxi(1, int(def.get("damage", 6)))
	move_speed = float(def.get("move_speed", 48.0))
	jump_velocity = float(def.get("jump_velocity", -165.0))
	jump_interval = maxf(0.35, float(def.get("jump_interval", 1.35)))
	ai_type = String(def.get("ai_type", "slime_hop"))
	contact_poison_duration = float(def.get("poison_duration", 0.0))
	coin_drop = int(def.get("coin_drop", 4))
	drops = def.get("drops", [])
	_jump_timer = randf_range(0.35, jump_interval)

	var fw: int = int(def.get("frame_width", 32))
	var fh: int = int(def.get("frame_height", 32))
	var fallback_col := _get_monster_blood_color()

	if _sprite != null:
		var sheet_path: String = String(def.get("sprite_sheet", ""))
		var tex: Texture2D = DataRegistry.load_texture(sheet_path)
		if tex == null:
			tex = EntityVFX.make_fallback_sheet(fw, fh, 4, fallback_col)
		_sprite.texture = tex
		_sprite.hframes = 4
		_sprite.vframes = 1
		_sprite.position = Vector2(0.0, -float(fh) * 0.5)

	queue_redraw()


func _physics_process(delta: float) -> void:
	if _is_dead:
		return
	if not _spawn_origin_recorded:
		_spawn_origin = global_position
		_spawn_origin_recorded = true
	if get_tree() == null or get_tree().paused or bool(get_tree().get_meta("modal_open", false)):
		return

	if global_position.y > 820.0:
		global_position = _spawn_origin
		velocity = Vector2.ZERO

	_update_poison(delta)
	if _is_dead:
		return

	if _wall_attack_cooldown > 0.0:
		_wall_attack_cooldown = maxf(0.0, _wall_attack_cooldown - delta)

	var player: Node2D = _find_player()
	var hop_aggro_venom: float = 2400.0 if relentless_aggro else 260.0
	var hop_aggro_slime: float = 2400.0 if relentless_aggro else 220.0
	if ai_type == "flying_chase":
		_ai_flying_chase(delta, player)
	else:
		match ai_type:
			"patrol_charge":
				_ai_patrol_charge(delta, player)
			"venom_hop":
				_ai_slime_hop(delta, player, hop_aggro_venom, 1.55)
			_:
				_ai_slime_hop(delta, player, hop_aggro_slime, 1.40)
		velocity.y = minf(velocity.y + GRAVITY * delta, MAX_FALL_SPEED)

	move_and_slide()

	_handle_wall_collisions()
	_check_player_contact(player)
	_sprite_scale_bounce = _sprite_scale_bounce.lerp(Vector2.ONE, minf(1.0, delta * 15.0))
	if _sprite != null:
		_sprite.scale = _sprite_scale_bounce
	_update_visuals(delta)


func _ai_flying_chase(delta: float, player: Node2D) -> void:
	var aggro: float = 2400.0 if relentless_aggro else 250.0
	if player != null and global_position.distance_to(player.global_position) <= aggro:
		var target_pos: Vector2 = player.global_position + Vector2(0.0, -14.0)
		var to_p: Vector2 = (target_pos - global_position).normalized()
		_facing_dir = 1.0 if to_p.x >= 0.0 else -1.0
		velocity = velocity.move_toward(to_p * move_speed * 1.15, 210.0 * delta)
	else:
		var hover_y: float = (_spawn_origin.y - 24.0) + sin(_anim_timer * 2.5) * 14.0
		velocity.x = move_toward(velocity.x, _patrol_dir * move_speed * 0.65, 160.0 * delta)
		velocity.y = move_toward(velocity.y, (hover_y - global_position.y) * 2.2, 160.0 * delta)
		if absf(global_position.x - _spawn_origin.x) > 80.0:
			_patrol_dir = -signf(global_position.x - _spawn_origin.x)
		_facing_dir = _patrol_dir


func _ai_slime_hop(delta: float, player: Node2D, aggro_range: float, hop_speed_mult: float) -> void:
	if is_on_floor():
		velocity.x = move_toward(velocity.x, 0.0, 260.0 * delta)
		_jump_timer -= delta
		if _jump_timer <= 0.0:
			var dir: float = _patrol_dir
			var dist_to_player: float = 9999.0
			if player != null:
				dist_to_player = global_position.distance_to(player.global_position)
				if dist_to_player <= aggro_range:
					var dx: float = player.global_position.x - global_position.x
					dir = 1.0 if dx >= 0.0 else -1.0
				elif randf() < 0.35:
					_patrol_dir = -_patrol_dir
					dir = _patrol_dir
			_facing_dir = dir
			velocity.y = jump_velocity
			velocity.x = dir * move_speed * hop_speed_mult
			_jump_timer = jump_interval * randf_range(0.85, 1.15)
			if player != null and dist_to_player <= SFX_HEAR_DISTANCE:
				var pitch: float = 1.12 if ai_type == "venom_hop" else -1.0
				AudioManager.play_sfx("sfx_slime_jump", pitch)
	else:
		if is_on_wall():
			_patrol_dir = -_patrol_dir


func _ai_patrol_charge(delta: float, player: Node2D) -> void:
	var charging: bool = false
	var target_dir: float = _patrol_dir

	if player != null:
		var dx: float = player.global_position.x - global_position.x
		var dy: float = absf(player.global_position.y - global_position.y)
		if relentless_aggro:
			target_dir = 1.0 if dx >= 0.0 else -1.0
			_patrol_dir = target_dir
			charging = absf(dx) <= 220.0
		elif absf(dx) <= 140.0 and dy <= 64.0:
			charging = true
			target_dir = 1.0 if dx >= 0.0 else -1.0

	if is_on_floor():
		if is_on_wall():
			var hit_placed_wall: bool = _is_touching_placed_wall()
			if not hit_placed_wall:
				_patrol_dir = -_patrol_dir
				if not charging:
					target_dir = _patrol_dir
		elif not _has_floor_ahead(target_dir):
			if charging:
				# Stop at cliff edge when charging so beetle doesn't suicide off platforms
				velocity.x = move_toward(velocity.x, 0.0, 320.0 * delta)
				return
			else:
				_patrol_dir = -_patrol_dir
				target_dir = _patrol_dir

	_facing_dir = target_dir
	var desired_speed: float = move_speed * (1.45 if charging else 0.78)
	velocity.x = move_toward(velocity.x, target_dir * desired_speed, 320.0 * delta)


func _has_floor_ahead(dir: float) -> bool:
	var world_2d: World2D = get_world_2d()
	if world_2d == null:
		return true
	var space_state: PhysicsDirectSpaceState2D = world_2d.direct_space_state
	if space_state == null:
		return true
	var start: Vector2 = global_position + Vector2(dir * 12.0, -4.0)
	var end: Vector2 = start + Vector2(0.0, 18.0)
	var query := PhysicsRayQueryParameters2D.create(start, end, 1)
	query.exclude = [get_rid()]
	var hit: Dictionary = space_state.intersect_ray(query)
	return not hit.is_empty()


func _is_touching_placed_wall() -> bool:
	for i in range(get_slide_collision_count()):
		var col := get_slide_collision(i)
		if col == null:
			continue
		var collider: Object = col.get_collider()
		if collider is Node and (collider as Node).is_in_group("placed_walls"):
			return true
	return false


func _handle_wall_collisions() -> void:
	if _wall_attack_cooldown > 0.0:
		return
	for i in range(get_slide_collision_count()):
		var col := get_slide_collision(i)
		if col == null:
			continue
		var collider: Object = col.get_collider()
		if collider is Node and (collider as Node).is_in_group("placed_walls"):
			if collider.has_method("take_wall_damage"):
				collider.take_wall_damage(maxi(5, contact_damage * 2))
				_wall_attack_cooldown = 0.85
				velocity.x = -_facing_dir * 45.0
				break


func _check_player_contact(player: Node2D) -> void:
	if _hurtbox_area != null:
		for body in _hurtbox_area.get_overlapping_bodies():
			if body.is_in_group("player") and body.has_method("take_damage"):
				var kb: float = signf(body.global_position.x - global_position.x)
				if absf(kb) < 0.01:
					kb = _facing_dir
				body.take_damage(contact_damage, kb, contact_poison_duration)
				return
	if player != null and player.has_method("take_damage"):
		var delta_vec: Vector2 = (player.global_position + Vector2(0.0, -12.0)) - (global_position + Vector2(0.0, -10.0))
		if delta_vec.length() <= 15.0:
			var kb: float = signf(delta_vec.x)
			if absf(kb) < 0.01:
				kb = _facing_dir
			player.take_damage(contact_damage, kb, contact_poison_duration)


func _update_poison(delta: float) -> void:
	if _poison_timer <= 0.0:
		return
	_poison_timer -= delta
	_poison_tick_acc += delta
	if _poison_tick_acc >= 1.0:
		_poison_tick_acc -= 1.0
		var dot: int = maxi(1, _poison_dps)
		current_hp = maxi(0, current_hp - dot)
		EntityVFX.spawn_floating_text(
			get_parent(),
			global_position + Vector2(0.0, -32.0),
			"-%d" % dot,
			Color(0.75, 0.35, 1.0)
		)
		queue_redraw()
		if current_hp <= 0:
			_die()
			return
	if _poison_timer <= 0.0:
		_poison_timer = 0.0
		_poison_dps = 0
		_poison_tick_acc = 0.0
		queue_redraw()


func _update_visuals(delta: float) -> void:
	if _sprite == null:
		return
	_sprite.flip_h = (_facing_dir < 0.0)

	if ai_type == "patrol_charge":
		_anim_timer += delta * (9.0 if absf(velocity.x) > move_speed else 5.0)
		_sprite.frame = int(_anim_timer) % 4
	else:
		if not is_on_floor():
			_sprite.frame = 2 if velocity.y < 0.0 else 3
		elif _jump_timer < 0.22:
			_sprite.frame = 1
		else:
			_anim_timer += delta * 2.5
			_sprite.frame = int(_anim_timer) % 2

	if _hurt_flash_timer > 0.0:
		_hurt_flash_timer = maxf(0.0, _hurt_flash_timer - delta)
		_sprite.modulate = Color(2.4, 2.4, 2.4, 1.0)
	elif _poison_timer > 0.0:
		_sprite.modulate = Color(0.85, 0.55, 1.0, 1.0)
	else:
		_sprite.modulate = Color.WHITE


func _die() -> void:
	if _is_dead:
		return
	_is_dead = true

	if coin_drop > 0:
		var scaled_coins: int = maxi(1, int(round(float(coin_drop) * HeroManager.get_coin_multiplier())))
		InventoryManager.add_coins(scaled_coins)

	var parent_node: Node = get_parent()
	var bonus_loot: bool = HeroManager.has_bonus_loot()
	for drop_entry in drops:
		if not (drop_entry is Dictionary):
			continue
		var drop_dict: Dictionary = drop_entry
		var chance: float = float(drop_dict.get("chance", 1.0))
		if randf() <= chance:
			var min_amt: int = int(drop_dict.get("min", 1))
			var max_amt: int = int(drop_dict.get("max", min_amt))
			var qty: int = randi_range(min_amt, maxi(min_amt, max_amt))
			if bonus_loot and randf() < 0.25:
				qty += 1
			var drop_item_id: String = String(drop_dict.get("item_id", ""))
			if qty > 0 and not drop_item_id.is_empty() and parent_node != null:
				var loot := LOOT_DROP_SCENE.instantiate() as Node2D
				if loot != null:
					var spawn_world: Vector2 = global_position + Vector2(randf_range(-8.0, 8.0), -10.0)
					loot.position = (parent_node as Node2D).to_local(spawn_world) if parent_node is Node2D else spawn_world
					if loot.has_method("setup_loot"):
						loot.setup_loot(drop_item_id, qty)
					parent_node.call_deferred("add_child", loot)

	EventBus.monster_killed.emit(monster_id, global_position)
	queue_free()


func _find_player() -> Node2D:
	if get_tree() == null:
		return null
	var players: Array[Node] = get_tree().get_nodes_in_group("player")
	if players.is_empty():
		return null
	return players[0] as Node2D


func _draw() -> void:
	if _is_dead or max_hp <= 0:
		return
	var bar_w: float = 22.0
	var bar_h: float = 3.0
	var bar_pos := Vector2(-bar_w * 0.5, -34.0)
	draw_rect(Rect2(bar_pos - Vector2(1.0, 1.0), Vector2(bar_w + 2.0, bar_h + 2.0)), Color(0.06, 0.06, 0.1, 0.92))
	var ratio: float = clampf(float(current_hp) / float(max_hp), 0.0, 1.0)
	var fill_col: Color = Color(0.75, 0.32, 0.95, 1.0) if _poison_timer > 0.0 else Color(0.92, 0.24, 0.26, 1.0)
	draw_rect(Rect2(bar_pos, Vector2(bar_w * ratio, bar_h)), fill_col)
