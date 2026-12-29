extends CharacterBody2D
## 2D side-scrolling player controller with platformer physics, tool harvesting,
## weapon combat, consumables, barricade placement, wood shield defense, and poison status.
## Contract: docs/CONTRACTS.md Section 2 & Section 6 (Layer 2 Player, mask Layer 1 Terrain).

const EntityVFX = preload("res://scripts/entities/EntityVFX.gd")
const PLACED_WALL_SCENE: PackedScene = preload("res://scenes/entities/PlacedWall.tscn")
const SPIKE_TRAP_SCENE: PackedScene = preload("res://scenes/entities/SpikeTrap.tscn")
const ARROW_TURRET_SCENE: PackedScene = preload("res://scenes/entities/ArrowTurret.tscn")
const PET_COMPANION_SCENE: PackedScene = preload("res://scenes/entities/PetCompanion.tscn")

const PLAYER_SPRITE_PATH: String = "res://assets/sprites/player_sheet.png"
const MOVE_SPEED: float = 115.0
const JUMP_VELOCITY: float = -248.0
const GRAVITY: float = 680.0
const MAX_FALL_SPEED: float = 360.0
const INVINCIBLE_DURATION: float = 0.6
const POISON_DAMAGE_PER_SEC: int = 2
const FALL_RESPAWN_Y: float = 600.0
const COYOTE_TIME: float = 0.09
const JUMP_BUFFER_TIME: float = 0.09

var max_hp: int = 100
var current_hp: int = 100

var _sprite: Sprite2D = null
var _collision_shape: CollisionShape2D = null
var _camera: Camera2D = null
var _action_area: Area2D = null
var _action_shape: CollisionShape2D = null
var _pet_node: Node2D = null
var _nodes_built: bool = false

var _spawn_position: Vector2 = Vector2.ZERO
var _has_spawn_position: bool = false
var _facing_dir: float = 1.0
var _attack_cooldown: float = 0.0
var _swing_anim_timer: float = 0.0
var _walk_anim_timer: float = 0.0
var _invincible_timer: float = 0.0
var _hurt_flash_timer: float = 0.0
var _knockback_vx: float = 0.0
var _coyote_timer: float = 0.0
var _jump_buffer_timer: float = 0.0
var _poison_timer: float = 0.0
var _poison_tick_acc: float = 0.0
var _is_poisoned: bool = false
var _is_dying: bool = false


func _ready() -> void:
	add_to_group("player")
	collision_layer = 2
	collision_mask = 1
	z_index = 10
	if not _has_spawn_position:
		_spawn_position = global_position
	_build_nodes()

	if SaveManager.player_hp > 0:
		current_hp = clampi(SaveManager.player_hp, 1, max_hp)
	else:
		current_hp = max_hp
	SaveManager.player_hp = current_hp
	EventBus.player_hp_changed.emit(current_hp, max_hp)
	EventBus.player_poison_changed.emit(false)

	if not EventBus.game_loaded.is_connected(_on_game_loaded):
		EventBus.game_loaded.connect(_on_game_loaded)
	if not EventBus.pet_changed.is_connected(_on_pet_changed):
		EventBus.pet_changed.connect(_on_pet_changed)

	_sync_pet_companion(PetManager.get_active_pet_id())


func _exit_tree() -> void:
	if _pet_node != null and is_instance_valid(_pet_node):
		_pet_node.queue_free()
	_pet_node = null


func set_spawn_position(pos: Vector2) -> void:
	_has_spawn_position = true
	_spawn_position = pos
	global_position = pos
	velocity = Vector2.ZERO
	_knockback_vx = 0.0
	if _pet_node != null and is_instance_valid(_pet_node):
		_pet_node.global_position = pos + Vector2(-_facing_dir * 20.0, -8.0)


func heal(amount: int) -> void:
	if amount <= 0:
		return
	var prev_hp: int = current_hp
	current_hp = clampi(current_hp + amount, 0, max_hp)
	var gained: int = current_hp - prev_hp
	SaveManager.player_hp = current_hp
	EventBus.player_hp_changed.emit(current_hp, max_hp)
	if gained > 0:
		EntityVFX.spawn_floating_text(
			get_parent(),
			global_position + Vector2(0.0, -32.0),
			"+%d" % gained,
			Color(0.32, 0.96, 0.44)
		)


func take_damage(
	raw_amount: int,
	knockback_dir: float = 0.0,
	apply_poison_sec: float = 0.0
) -> void:
	if raw_amount <= 0 or _invincible_timer > 0.0 or _is_dying:
		return

	var defense: int = InventoryManager.get_total_defense()
	var actual_damage: int = maxi(1, raw_amount - defense)
	current_hp = maxi(0, current_hp - actual_damage)
	SaveManager.player_hp = current_hp
	_invincible_timer = INVINCIBLE_DURATION
	_hurt_flash_timer = 0.16

	if absf(knockback_dir) > 0.01:
		_knockback_vx = signf(knockback_dir) * 145.0
		velocity.y = minf(velocity.y, -115.0)

	AudioManager.play_sfx("sfx_player_hurt")
	EntityVFX.spawn_floating_text(
		get_parent(),
		global_position + Vector2(0.0, -32.0),
		"-%d" % actual_damage,
		Color(1.0, 0.28, 0.28)
	)
	EventBus.player_damaged.emit(actual_damage, current_hp, max_hp)
	EventBus.player_hp_changed.emit(current_hp, max_hp)

	if apply_poison_sec > 0.0 and current_hp > 0:
		_apply_poison(apply_poison_sec)

	if current_hp <= 0:
		_handle_death()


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
	var tex: Texture2D = DataRegistry.load_texture(PLAYER_SPRITE_PATH)
	if tex == null:
		tex = EntityVFX.make_fallback_sheet(32, 32, 4, Color(0.28, 0.62, 0.94, 1.0))
	_sprite.texture = tex
	add_child(_sprite)

	_collision_shape = CollisionShape2D.new()
	_collision_shape.name = "CollisionShape2D"
	var body_rect := RectangleShape2D.new()
	body_rect.size = Vector2(12.0, 24.0)
	_collision_shape.shape = body_rect
	_collision_shape.position = Vector2(0.0, -12.0)
	add_child(_collision_shape)

	_camera = Camera2D.new()
	_camera.name = "Camera2D"
	_camera.position = Vector2(0.0, -24.0)
	_camera.enabled = true
	_camera.position_smoothing_enabled = true
	_camera.position_smoothing_speed = 7.5
	add_child(_camera)

	_action_area = Area2D.new()
	_action_area.name = "ActionArea"
	_action_area.collision_layer = 0
	_action_area.collision_mask = 4 | 8
	_action_area.monitoring = true
	_action_area.monitorable = false
	_action_shape = CollisionShape2D.new()
	_action_shape.name = "ActionShape"
	var swing_rect := RectangleShape2D.new()
	swing_rect.size = Vector2(34.0, 30.0)
	_action_shape.shape = swing_rect
	_action_shape.position = Vector2(14.0, -14.0)
	_action_area.add_child(_action_shape)
	add_child(_action_area)


func _on_game_loaded() -> void:
	if SaveManager.player_hp > 0:
		current_hp = clampi(SaveManager.player_hp, 1, max_hp)
	else:
		current_hp = max_hp
	_clear_poison()
	EventBus.player_hp_changed.emit(current_hp, max_hp)
	_sync_pet_companion(PetManager.get_active_pet_id())


func _on_pet_changed(active_pet_id: String) -> void:
	_sync_pet_companion(active_pet_id)


func _sync_pet_companion(active_pet_id: String) -> void:
	if active_pet_id.is_empty():
		if _pet_node != null and is_instance_valid(_pet_node):
			_pet_node.queue_free()
		_pet_node = null
		return

	if _pet_node != null and is_instance_valid(_pet_node) and not _pet_node.is_queued_for_deletion():
		if _pet_node.has_method("setup_pet"):
			_pet_node.setup_pet(active_pet_id, self)
		return

	var parent_node: Node = get_parent()
	if parent_node == null:
		return

	var pet := PET_COMPANION_SCENE.instantiate() as Node2D
	if pet == null:
		return
	var spawn_world: Vector2 = global_position + Vector2(-_facing_dir * 22.0, -10.0)
	pet.position = (parent_node as Node2D).to_local(spawn_world) if parent_node is Node2D else spawn_world
	if pet.has_method("setup_pet"):
		pet.setup_pet(active_pet_id, self)
	_pet_node = pet
	parent_node.call_deferred("add_child", pet)


func _physics_process(delta: float) -> void:
	if _attack_cooldown > 0.0:
		_attack_cooldown = maxf(0.0, _attack_cooldown - delta)
	if _swing_anim_timer > 0.0:
		_swing_anim_timer = maxf(0.0, _swing_anim_timer - delta)
	if _invincible_timer > 0.0:
		_invincible_timer = maxf(0.0, _invincible_timer - delta)
	if _hurt_flash_timer > 0.0:
		_hurt_flash_timer = maxf(0.0, _hurt_flash_timer - delta)

	if global_position.y > FALL_RESPAWN_Y:
		global_position = _spawn_position
		velocity = Vector2.ZERO
		_knockback_vx = 0.0

	var blocked: bool = _is_input_blocked()
	if not blocked:
		_update_poison(delta)
		_handle_hotbar_input()

	_update_movement(delta, blocked)

	if not blocked:
		_handle_action_input()

	_update_visuals(delta)


func _is_input_blocked() -> bool:
	if get_tree() == null:
		return true
	if get_tree().paused:
		return true
	if bool(get_tree().get_meta("modal_open", false)):
		return true
	return false


func _handle_hotbar_input() -> void:
	for i in range(5):
		var action_name: String = "hotbar_%d" % (i + 1)
		if Input.is_action_just_pressed(action_name):
			InventoryManager.set_active_hotbar(i)
			AudioManager.play_sfx("sfx_ui_click")


func _update_movement(delta: float, blocked: bool) -> void:
	var move_dir: float = 0.0
	if not blocked:
		move_dir = Input.get_axis("move_left", "move_right")
		if absf(move_dir) > 0.05:
			_facing_dir = 1.0 if move_dir > 0.0 else -1.0
			if _action_shape != null:
				_action_shape.position.x = _facing_dir * 14.0

	if is_on_floor():
		_coyote_timer = COYOTE_TIME
	else:
		_coyote_timer = maxf(0.0, _coyote_timer - delta)

	if not blocked and Input.is_action_just_pressed("jump"):
		_jump_buffer_timer = JUMP_BUFFER_TIME
	else:
		_jump_buffer_timer = maxf(0.0, _jump_buffer_timer - delta)

	# Drop through one-way platforms when holding move_down + pressing jump
	var dropped_through: bool = false
	if not blocked and is_on_floor() and Input.is_action_pressed("move_down") and Input.is_action_just_pressed("jump"):
		if _is_standing_on_one_way_platform():
			position.y += 5.0
			velocity.y = maxf(velocity.y, 65.0)
			_coyote_timer = 0.0
			_jump_buffer_timer = 0.0
			dropped_through = true

	if not dropped_through and _jump_buffer_timer > 0.0 and _coyote_timer > 0.0:
		velocity.y = JUMP_VELOCITY
		_coyote_timer = 0.0
		_jump_buffer_timer = 0.0
		AudioManager.play_sfx("sfx_slime_jump")

	# Variable jump height for crisp platforming feel
	if not blocked and Input.is_action_just_released("jump") and velocity.y < -80.0:
		velocity.y *= 0.55

	velocity.y = minf(velocity.y + GRAVITY * delta, MAX_FALL_SPEED)

	var target_vx: float = move_dir * MOVE_SPEED
	_knockback_vx = move_toward(_knockback_vx, 0.0, 520.0 * delta)
	var accel: float = 950.0 if is_on_floor() else 650.0
	velocity.x = move_toward(velocity.x, target_vx + _knockback_vx, accel * delta)

	move_and_slide()


func _is_standing_on_one_way_platform() -> bool:
	for i in range(get_slide_collision_count()):
		var col := get_slide_collision(i)
		if col == null or col.get_normal().y >= -0.5:
			continue
		var collider: Object = col.get_collider()
		if collider is CollisionObject2D:
			var col_obj := collider as CollisionObject2D
			var shape_idx: int = col.get_collider_shape_index()
			var owner_id: int = col_obj.shape_find_owner(shape_idx)
			if owner_id != -1 and col_obj.is_shape_owner_one_way_collision_enabled(owner_id):
				return true
	return false


func _handle_action_input() -> void:
	if _attack_cooldown > 0.0:
		return
	var just_pressed: bool = Input.is_action_just_pressed("attack")
	var held: bool = Input.is_action_pressed("attack")
	if not just_pressed and not held:
		return

	# Prevent swinging when clicking a HUD/UI control with mouse left button
	var viewport: Viewport = get_viewport()
	if viewport != null and viewport.gui_get_hovered_control() != null:
		if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and not Input.is_key_pressed(KEY_J):
			return

	var item_def: Dictionary = InventoryManager.get_active_item_def()
	var category: String = String(item_def.get("category", ""))

	# Single-click actions should not repeat while mouse/key is held down
	if category in ["consumable", "placeable", "book", "egg"]:
		if not just_pressed:
			return

	_use_active_item(item_def)


func _use_active_item(item_def: Dictionary) -> void:
	var item_id: String = String(item_def.get("id", ""))
	var category: String = String(item_def.get("category", ""))
	var cooldown: float = maxf(0.16, float(item_def.get("cooldown", 0.35)))

	match category:
		"tool":
			_attack_cooldown = cooldown
			_swing_anim_timer = 0.18
			AudioManager.play_sfx("sfx_swing")
			EntityVFX.spawn_slash_arc(
				get_parent(),
				global_position + Vector2(_facing_dir * 12.0, -14.0),
				_facing_dir,
				Color(0.95, 0.90, 0.72, 0.85),
				17.0
			)
			var tool_type: String = String(item_def.get("tool_type", ""))
			var power: int = int(item_def.get("power", 6))
			var atk: int = int(item_def.get("attack", 4))
			_hit_resources_in_sector(tool_type, power, false)
			_hit_monsters_in_sector(atk, 0, 0.0)

		"weapon":
			_attack_cooldown = cooldown
			_swing_anim_timer = 0.20
			AudioManager.play_sfx("sfx_swing")
			var atk: int = int(item_def.get("attack", 6))
			var poison_dps: int = int(item_def.get("poison_dps", 0))
			var poison_dur: float = float(item_def.get("poison_duration", 0.0))
			var arc_col := Color(1.0, 0.96, 0.80, 0.92)
			var arc_radius: float = 21.0
			if item_id == "flame_greatsword":
				arc_col = Color(1.0, 0.46, 0.14, 0.96)
				arc_radius = 24.0
			elif poison_dps > 0:
				arc_col = Color(0.68, 0.98, 0.42, 0.95)
			elif item_id == "stone_sword":
				arc_col = Color(0.86, 0.92, 1.0, 0.92)
			EntityVFX.spawn_slash_arc(
				get_parent(),
				global_position + Vector2(_facing_dir * 14.0, -14.0),
				_facing_dir,
				arc_col,
				arc_radius
			)
			_hit_monsters_in_sector(atk, poison_dps, poison_dur)
			_hit_resources_in_sector("weapon", maxi(3, atk), true)

		"consumable":
			_attack_cooldown = 0.40
			if current_hp >= max_hp:
				EventBus.toast_requested.emit("生命值已满，无需喝药！")
				return
			if InventoryManager.remove_item(item_id, 1):
				var heal_amt: int = int(item_def.get("heal_amount", 35))
				heal(heal_amt)
				AudioManager.play_sfx("sfx_pickup")

		"placeable":
			_attack_cooldown = 0.35
			_try_place_item(item_id, item_def)

		"book":
			_attack_cooldown = 0.30
			AudioManager.play_sfx("sfx_ui_click")
			EventBus.combo_book_opened.emit()

		"egg":
			_attack_cooldown = 0.30
			AudioManager.play_sfx("sfx_ui_click")
			EventBus.smelt_modal_requested.emit("pet")

		_:
			# Bare hand or non-usable material: light punch & herb gathering
			_attack_cooldown = 0.32
			_swing_anim_timer = 0.15
			AudioManager.play_sfx("sfx_swing", 1.16)
			EntityVFX.spawn_slash_arc(
				get_parent(),
				global_position + Vector2(_facing_dir * 10.0, -14.0),
				_facing_dir,
				Color(0.90, 0.90, 0.95, 0.65),
				13.0
			)
			_hit_resources_in_sector("hand", 3, true)
			_hit_monsters_in_sector(2, 0, 0.0)


func _try_place_item(item_id: String, item_def: Dictionary) -> void:
	var parent_node: Node = get_parent()
	if parent_node == null:
		return
	var place_type: String = String(item_def.get("place_type", item_id))
	var place_pos := Vector2(global_position.x + _facing_dir * 22.0, global_position.y)

	var check_group: String = "placed_traps" if place_type == "spike_trap" else "placed_walls"
	var min_spacing: float = 14.0 if place_type == "arrow_turret" else 12.0
	if get_tree() != null:
		for node in get_tree().get_nodes_in_group(check_group):
			if node is Node2D and (node as Node2D).global_position.distance_to(place_pos) < min_spacing:
				EventBus.toast_requested.emit("此处已有防御设施！")
				return

	if not InventoryManager.remove_item(item_id, 1):
		return

	var placed: Node2D = null
	var label_text: String = "放置木墙"
	var label_y: float = -34.0

	match place_type:
		"spike_trap":
			placed = SPIKE_TRAP_SCENE.instantiate() as Node2D
			if placed != null and placed.has_method("setup_trap"):
				placed.setup_trap(int(item_def.get("trap_damage", 10)), int(item_def.get("trap_hp", 90)))
			label_text = "放置木刺陷阱"
			label_y = -24.0
		"arrow_turret":
			placed = ARROW_TURRET_SCENE.instantiate() as Node2D
			if placed != null and placed.has_method("setup_turret"):
				placed.setup_turret(
					int(item_def.get("turret_damage", 14)),
					float(item_def.get("turret_interval", 1.1)),
					float(item_def.get("turret_range", 170.0)),
					int(item_def.get("trap_hp", 120))
				)
			label_text = "放置自动弩塔"
			label_y = -30.0
		_:
			placed = PLACED_WALL_SCENE.instantiate() as Node2D
			if placed != null and placed.has_method("setup_wall"):
				placed.setup_wall(int(item_def.get("wall_hp", 50)))

	if placed == null:
		return

	placed.position = (parent_node as Node2D).to_local(place_pos) if parent_node is Node2D else place_pos
	parent_node.call_deferred("add_child", placed)
	AudioManager.play_sfx("sfx_chop")
	EntityVFX.spawn_floating_text(
		parent_node,
		place_pos + Vector2(0.0, label_y),
		label_text,
		Color(0.95, 0.85, 0.55)
	)


func _hit_resources_in_sector(tool_type: String, power: int, any_tool_only: bool) -> void:
	var targets: Array[Node] = []
	if _action_area != null:
		for area in _action_area.get_overlapping_areas():
			if area.is_in_group("resources") and not targets.has(area):
				targets.append(area)
		for body in _action_area.get_overlapping_bodies():
			if body.is_in_group("resources") and not targets.has(body):
				targets.append(body)

	# Forward-sector group check as reliable supplement
	if get_tree() != null:
		for node in get_tree().get_nodes_in_group("resources"):
			if not (node is Node2D) or targets.has(node):
				continue
			var n2d := node as Node2D
			var dx: float = (n2d.global_position.x - global_position.x) * _facing_dir
			var dy: float = absf(n2d.global_position.y - global_position.y)
			if dx >= -8.0 and dx <= 34.0 and dy <= 34.0:
				targets.append(node)

	for res_node in targets:
		if not is_instance_valid(res_node) or not res_node.has_method("hit_by_tool"):
			continue
		if any_tool_only:
			var r_type: String = String(res_node.get("resource_type")) if "resource_type" in res_node else ""
			var r_def: Dictionary = DataRegistry.get_resource_node_def(r_type)
			if String(r_def.get("required_tool", "any")) != "any":
				continue
		res_node.hit_by_tool(tool_type, power, global_position.x)


func _hit_monsters_in_sector(damage: int, poison_dps: int, poison_duration: float) -> void:
	var targets: Array[Node] = []
	if _action_area != null:
		for body in _action_area.get_overlapping_bodies():
			if body.is_in_group("monsters") and not targets.has(body):
				targets.append(body)

	if get_tree() != null:
		for node in get_tree().get_nodes_in_group("monsters"):
			if not (node is Node2D) or targets.has(node):
				continue
			var n2d := node as Node2D
			var extra_reach: float = 18.0 if node.is_in_group("boss") else 0.0
			var dx: float = (n2d.global_position.x - global_position.x) * _facing_dir
			var dy: float = absf(n2d.global_position.y - global_position.y)
			if dx >= -10.0 and dx <= (36.0 + extra_reach) and dy <= (34.0 + extra_reach):
				targets.append(node)

	for mob in targets:
		if is_instance_valid(mob) and mob.has_method("take_hit"):
			mob.take_hit(damage, _facing_dir, poison_dps, poison_duration)


func _apply_poison(duration_sec: float) -> void:
	_poison_timer = maxf(_poison_timer, duration_sec)
	if not _is_poisoned:
		_is_poisoned = true
		_poison_tick_acc = 0.0
		EventBus.player_poison_changed.emit(true)


func _clear_poison() -> void:
	_poison_timer = 0.0
	_poison_tick_acc = 0.0
	if _is_poisoned:
		_is_poisoned = false
		EventBus.player_poison_changed.emit(false)


func _update_poison(delta: float) -> void:
	if not _is_poisoned or _is_dying:
		return
	_poison_timer -= delta
	_poison_tick_acc += delta
	if _poison_tick_acc >= 1.0:
		_poison_tick_acc -= 1.0
		current_hp = maxi(0, current_hp - POISON_DAMAGE_PER_SEC)
		SaveManager.player_hp = current_hp
		EntityVFX.spawn_floating_text(
			get_parent(),
			global_position + Vector2(0.0, -34.0),
			"-%d" % POISON_DAMAGE_PER_SEC,
			Color(0.58, 0.96, 0.34)
		)
		EventBus.player_damaged.emit(POISON_DAMAGE_PER_SEC, current_hp, max_hp)
		EventBus.player_hp_changed.emit(current_hp, max_hp)
		if current_hp <= 0:
			_handle_death()
			return
	if _poison_timer <= 0.0:
		_clear_poison()


func _handle_death() -> void:
	if _is_dying:
		return
	_is_dying = true
	EventBus.player_died.emit()
	_clear_poison()
	current_hp = max_hp
	SaveManager.player_hp = current_hp
	_invincible_timer = 1.0
	_knockback_vx = 0.0
	velocity = Vector2.ZERO
	EventBus.player_hp_changed.emit(current_hp, max_hp)
	EventBus.toast_requested.emit("力竭倒下，已送回像素镇！")
	EventBus.scene_change_requested.emit("pixel_town")
	_is_dying = false


func _update_visuals(delta: float) -> void:
	if _sprite == null:
		return
	_sprite.flip_h = (_facing_dir < 0.0)

	if _swing_anim_timer > 0.0:
		_sprite.frame = 3
	elif not is_on_floor():
		_sprite.frame = 2
	elif absf(velocity.x) > 12.0:
		_walk_anim_timer += delta * 8.0
		_sprite.frame = 1 if (int(_walk_anim_timer) % 2 == 0) else 2
	else:
		_walk_anim_timer = 0.0
		_sprite.frame = 0

	var base_col := Color.WHITE
	if _hurt_flash_timer > 0.0:
		base_col = Color(2.4, 2.4, 2.4, 1.0)
	elif _is_poisoned:
		base_col = Color(0.62, 1.0, 0.56, 1.0)

	if _invincible_timer > 0.0 and _hurt_flash_timer <= 0.0:
		base_col.a = 0.55 if (int(_invincible_timer * 18.0) % 2 == 0) else 1.0
	_sprite.modulate = base_col
