extends CharacterBody2D
## Authentic Pixel Survival Game 2 side-scrolling player controller:
## - Green Stamina bar with multi-jump (B button / Space), Blue MP bar, Red HP bar
## - Visible held weapon/tool sprite with explosive 3-phase arc swing + crescent trail
## - Visible equipped Helmet / Armor / Shield rendered directly on the character
## - Authentic PS2 weapon knockback, 15% Crits, Hitstop, Camera Shake, Auto-Attack & Ring Regen
## - Bomb quick-return to Pixel Town keeping all inventory loot

const EntityVFX = preload("res://scripts/entities/EntityVFX.gd")
const PLACED_WALL_SCENE: PackedScene = preload("res://scenes/entities/PlacedWall.tscn")
const SPIKE_TRAP_SCENE: PackedScene = preload("res://scenes/entities/SpikeTrap.tscn")
const ARROW_TURRET_SCENE: PackedScene = preload("res://scenes/entities/ArrowTurret.tscn")
const PET_COMPANION_SCENE: PackedScene = preload("res://scenes/entities/PetCompanion.tscn")

const PLAYER_SPRITE_PATH: String = "res://assets/sprites/hero_suit_man_sheet.png"
const MOVE_SPEED: float = 122.0
const JUMP_VELOCITY: float = -246.0
const AIR_JUMP_VELOCITY: float = -224.0
const GRAVITY: float = 680.0
const MAX_FALL_SPEED: float = 365.0
const INVINCIBLE_DURATION: float = 0.62
const POISON_DAMAGE_PER_TICK: int = 1
const POISON_TICK_INTERVAL: float = 2.5
const FALL_RESPAWN_Y: float = 820.0
const COYOTE_TIME: float = 0.09
const JUMP_BUFFER_TIME: float = 0.09
const BASE_MAX_HP: int = 5
const BASE_MAX_MP: int = 5
const BASE_MAX_STAMINA: int = 5
const CRIT_CHANCE: float = 0.16
const CRIT_MULTIPLIER: float = 1.65
const MOB_CRIT_CHANCE: float = 0.12

var max_hp: int = BASE_MAX_HP
var current_hp: int = BASE_MAX_HP
var max_mp: int = BASE_MAX_MP
var current_mp: int = BASE_MAX_MP
var max_stamina: int = BASE_MAX_STAMINA
var current_stamina: float = float(BASE_MAX_STAMINA)

var _sprite: Sprite2D = null
var _helmet_overlay: Sprite2D = null
var _body_overlay: Sprite2D = null
var _shield_overlay: Sprite2D = null
var _weapon_pivot: Node2D = null
var _weapon_sprite: Sprite2D = null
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
var _swing_anim_duration: float = 0.22
var _swing_flip_cadence: bool = false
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
var _ring_regen_acc: float = 0.0
var _stamina_emit_acc: float = 0.0

var _shake_intensity: float = 0.0
var _shake_timer: float = 0.0
var _shake_duration: float = 0.1
var _sprite_scale_vel: Vector2 = Vector2.ONE
var _cached_weapon_id: String = "__init__"


func _ready() -> void:
	add_to_group("player")
	collision_layer = 2
	collision_mask = 1
	z_index = 10
	if not _has_spawn_position:
		_spawn_position = global_position
	_build_nodes()
	_apply_active_hero_sprite()
	_refresh_equipment_stats_and_visuals(true)

	if SaveManager.player_hp > 0:
		current_hp = clampi(SaveManager.player_hp, 1, max_hp)
	else:
		current_hp = max_hp
	SaveManager.player_hp = current_hp
	current_mp = max_mp
	current_stamina = float(max_stamina)
	EventBus.player_hp_changed.emit(current_hp, max_hp)
	EventBus.player_mp_changed.emit(current_mp, max_mp)
	EventBus.player_stamina_changed.emit(current_stamina, max_stamina)
	EventBus.player_poison_changed.emit(false)

	if not EventBus.game_loaded.is_connected(_on_game_loaded):
		EventBus.game_loaded.connect(_on_game_loaded)
	if not EventBus.pet_changed.is_connected(_on_pet_changed):
		EventBus.pet_changed.connect(_on_pet_changed)
	if not EventBus.hero_changed.is_connected(_on_hero_changed):
		EventBus.hero_changed.connect(_on_hero_changed)
	if not EventBus.inventory_changed.is_connected(_on_inventory_or_hotbar_changed):
		EventBus.inventory_changed.connect(_on_inventory_or_hotbar_changed)
	if not EventBus.hotbar_selection_changed.is_connected(_on_hotbar_changed):
		EventBus.hotbar_selection_changed.connect(_on_hotbar_changed)
	if not EventBus.camera_shake_requested.is_connected(_on_camera_shake_requested):
		EventBus.camera_shake_requested.connect(_on_camera_shake_requested)
	if not EventBus.bomb_return_requested.is_connected(_on_bomb_return_requested):
		EventBus.bomb_return_requested.connect(_on_bomb_return_requested)

	_sync_held_weapon_visual()
	_sync_pet_companion(PetManager.get_active_pet_id())


func _exit_tree() -> void:
	if EventBus.game_loaded.is_connected(_on_game_loaded):
		EventBus.game_loaded.disconnect(_on_game_loaded)
	if EventBus.pet_changed.is_connected(_on_pet_changed):
		EventBus.pet_changed.disconnect(_on_pet_changed)
	if EventBus.hero_changed.is_connected(_on_hero_changed):
		EventBus.hero_changed.disconnect(_on_hero_changed)
	if EventBus.inventory_changed.is_connected(_on_inventory_or_hotbar_changed):
		EventBus.inventory_changed.disconnect(_on_inventory_or_hotbar_changed)
	if EventBus.hotbar_selection_changed.is_connected(_on_hotbar_changed):
		EventBus.hotbar_selection_changed.disconnect(_on_hotbar_changed)
	if EventBus.camera_shake_requested.is_connected(_on_camera_shake_requested):
		EventBus.camera_shake_requested.disconnect(_on_camera_shake_requested)
	if EventBus.bomb_return_requested.is_connected(_on_bomb_return_requested):
		EventBus.bomb_return_requested.disconnect(_on_bomb_return_requested)
	if _pet_node != null and is_instance_valid(_pet_node):
		_pet_node.queue_free()
	_pet_node = null


func _unhandled_input(event: InputEvent) -> void:
	if _is_input_blocked():
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed:
			if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
				var prev_slot: int = (InventoryManager.active_hotbar_index + 4) % 5
				InventoryManager.set_active_hotbar(prev_slot)
				AudioManager.play_sfx("sfx_ui_click", 1.12)
			elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				var next_slot: int = (InventoryManager.active_hotbar_index + 1) % 5
				InventoryManager.set_active_hotbar(next_slot)
				AudioManager.play_sfx("sfx_ui_click", 1.05)


func set_spawn_position(pos: Vector2) -> void:
	_has_spawn_position = true
	_spawn_position = pos
	global_position = pos
	velocity = Vector2.ZERO
	_knockback_vx = 0.0
	current_stamina = float(max_stamina)
	EventBus.player_stamina_changed.emit(current_stamina, max_stamina)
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
			global_position + Vector2(0.0, -34.0),
			"+%d" % gained,
			Color(0.32, 0.96, 0.44)
		)
		EntityVFX.spawn_hit_sparks(
			get_parent(),
			global_position + Vector2(0.0, -14.0),
			Color(0.36, 0.96, 0.48),
			Color.WHITE,
			6,
			0.0,
			65.0
		)


func take_damage(
	raw_amount: int,
	knockback_dir: float = 0.0,
	apply_poison_sec: float = 0.0,
	can_crit: bool = true,
	is_boss_attack: bool = false
) -> void:
	if raw_amount <= 0 or _invincible_timer > 0.0 or _is_dying:
		return

	var is_mob_crit: bool = can_crit and (randf() < MOB_CRIT_CHANCE)
	var effective_raw: int = raw_amount
	if is_mob_crit:
		effective_raw = raw_amount * 2 if is_boss_attack else maxi(raw_amount + 1, int(ceil(float(raw_amount) * 1.6)))

	var defense: int = InventoryManager.get_total_defense() + HeroManager.get_active_defense_bonus()
	var actual_damage: int = maxi(0, effective_raw - defense)

	if actual_damage <= 0:
		_invincible_timer = 0.46
		_sprite_scale_vel = Vector2(1.18, 0.86)
		if absf(knockback_dir) > 0.01:
			_knockback_vx = signf(knockback_dir) * 95.0
			velocity.y = minf(velocity.y, -85.0)
		AudioManager.play_sfx("sfx_mine", 1.38)
		EntityVFX.spawn_hit_sparks(
			get_parent(),
			global_position + Vector2(0.0, -14.0),
			Color("#73eff7"),
			Color.WHITE,
			7,
			knockback_dir,
			88.0
		)
		EntityVFX.spawn_floating_text(
			get_parent(),
			global_position + Vector2(0.0, -34.0),
			"格挡!",
			Color("#73eff7")
		)
		return

	current_hp = maxi(0, current_hp - actual_damage)
	SaveManager.player_hp = current_hp
	_invincible_timer = INVINCIBLE_DURATION
	_hurt_flash_timer = 0.18
	_sprite_scale_vel = Vector2(1.36, 0.68) if is_mob_crit else Vector2(1.30, 0.74)

	if absf(knockback_dir) > 0.01:
		_knockback_vx = signf(knockback_dir) * (190.0 if is_mob_crit else 160.0)
		velocity.y = minf(velocity.y, -145.0 if is_mob_crit else -130.0)

	AudioManager.play_sfx("sfx_player_hurt", 0.86 if is_mob_crit else 1.0)
	EventBus.camera_shake_requested.emit(5.8 if is_mob_crit else 4.2, 0.22 if is_mob_crit else 0.17)
	EntityVFX.trigger_hitstop(get_tree(), 0.045 if is_mob_crit else 0.032)
	EntityVFX.spawn_hit_sparks(
		get_parent(),
		global_position + Vector2(0.0, -14.0),
		Color(1.0, 0.50, 0.16) if is_mob_crit else Color(1.0, 0.28, 0.30),
		Color(1.0, 0.92, 0.70),
		12 if is_mob_crit else 9,
		knockback_dir,
		118.0 if is_mob_crit else 102.0
	)
	EntityVFX.spawn_floating_text(
		get_parent(),
		global_position + Vector2(0.0, -34.0),
		("暴击 -%d!" % actual_damage) if is_mob_crit else ("-%d" % actual_damage),
		Color(1.0, 0.52, 0.14) if is_mob_crit else Color(1.0, 0.26, 0.26),
		is_mob_crit
	)
	EventBus.player_damaged.emit(actual_damage, current_hp, max_hp)
	EventBus.player_hp_changed.emit(current_hp, max_hp)

	if apply_poison_sec > 0.0 and current_hp > 0:
		if HeroManager.is_poison_immune():
			EntityVFX.spawn_floating_text(
				get_parent(),
				global_position + Vector2(0.0, -48.0),
				"剧毒免疫!",
				Color("#73eff7")
			)
		else:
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

	# Visible equipped gear overlays rendered directly on player (authentic PS2 feature!)
	_body_overlay = Sprite2D.new()
	_body_overlay.name = "ArmorOverlay"
	_body_overlay.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_body_overlay.scale = Vector2(0.72, 0.68)
	_body_overlay.position = Vector2(0.0, 4.0)
	_body_overlay.z_index = 1
	_body_overlay.visible = false
	_sprite.add_child(_body_overlay)

	_helmet_overlay = Sprite2D.new()
	_helmet_overlay.name = "HelmetOverlay"
	_helmet_overlay.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_helmet_overlay.scale = Vector2(0.88, 0.80)
	_helmet_overlay.position = Vector2(0.0, -8.5)
	_helmet_overlay.z_index = 2
	_helmet_overlay.visible = false
	_sprite.add_child(_helmet_overlay)

	_shield_overlay = Sprite2D.new()
	_shield_overlay.name = "ShieldOverlay"
	_shield_overlay.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_shield_overlay.scale = Vector2(0.66, 0.66)
	_shield_overlay.position = Vector2(-6.0, 4.0)
	_shield_overlay.z_index = 3
	_shield_overlay.visible = false
	_sprite.add_child(_shield_overlay)

	# Dynamic held weapon / tool pivot for crisp high-impact swings
	_weapon_pivot = Node2D.new()
	_weapon_pivot.name = "WeaponPivot"
	_weapon_pivot.position = Vector2(5.0, -12.0)
	_weapon_pivot.z_index = 4
	add_child(_weapon_pivot)

	_weapon_sprite = Sprite2D.new()
	_weapon_sprite.name = "WeaponSprite"
	_weapon_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_weapon_sprite.position = Vector2(7.0, -7.0)
	_weapon_sprite.scale = Vector2(1.08, 1.08)
	_weapon_pivot.add_child(_weapon_sprite)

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
	_camera.position_smoothing_speed = 8.5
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
	swing_rect.size = Vector2(40.0, 34.0)
	_action_shape.shape = swing_rect
	_action_shape.position = Vector2(16.0, -14.0)
	_action_area.add_child(_action_shape)
	add_child(_action_area)


func _on_camera_shake_requested(intensity: float, duration: float) -> void:
	if intensity >= _shake_intensity or _shake_timer <= 0.0:
		_shake_intensity = maxf(_shake_intensity, intensity)
		_shake_duration = maxf(0.04, duration)
		_shake_timer = _shake_duration


func _on_bomb_return_requested() -> void:
	if _is_dying:
		return
	AudioManager.play_sfx("sfx_bomb")
	EventBus.camera_shake_requested.emit(6.5, 0.25)
	EntityVFX.spawn_shockwave(get_parent(), global_position + Vector2(0.0, -12.0), Color(1.0, 0.56, 0.16, 0.95), 48.0)
	EntityVFX.spawn_hit_sparks(get_parent(), global_position + Vector2(0.0, -14.0), Color(1.0, 0.65, 0.2), Color.WHITE, 14, 0.0, 125.0)
	_clear_poison()
	current_hp = max_hp
	current_stamina = float(max_stamina)
	SaveManager.player_hp = current_hp
	EventBus.set_auto_attack(false)
	EventBus.player_hp_changed.emit(current_hp, max_hp)
	EventBus.player_stamina_changed.emit(current_stamina, max_stamina)
	EventBus.toast_requested.emit("★ 自爆回城成功！全部战利品已带回像素镇！")
	EventBus.scene_change_requested.emit("pixel_town")


func _on_inventory_or_hotbar_changed() -> void:
	_refresh_equipment_stats_and_visuals(false)
	_sync_held_weapon_visual()


func _on_hotbar_changed(_slot_index: int) -> void:
	_sync_held_weapon_visual()


func _apply_active_hero_sprite() -> void:
	if _sprite == null:
		return
	var hero_def: Dictionary = HeroManager.get_active_hero_def()
	var sheet_path: String = String(hero_def.get("sprite_sheet", PLAYER_SPRITE_PATH))
	var tex: Texture2D = DataRegistry.load_texture(sheet_path)
	if tex == null:
		tex = DataRegistry.load_texture(PLAYER_SPRITE_PATH)
	if tex == null:
		tex = EntityVFX.make_fallback_sheet(32, 32, 4, Color(0.28, 0.62, 0.94, 1.0))
	_sprite.texture = tex
	_sprite.hframes = 4
	_sprite.vframes = 1


func _on_hero_changed(_hero_id: String) -> void:
	_apply_active_hero_sprite()
	var prev_max_hp: int = max_hp
	_refresh_equipment_stats_and_visuals(true)
	if SaveManager.current_map == "pixel_town":
		current_hp = max_hp
		current_mp = max_mp
		current_stamina = float(max_stamina)
	elif max_hp > prev_max_hp:
		current_hp = clampi(current_hp + (max_hp - prev_max_hp), 1, max_hp)
	else:
		current_hp = clampi(current_hp, 1, max_hp)
	SaveManager.player_hp = current_hp
	EventBus.player_hp_changed.emit(current_hp, max_hp)
	EventBus.player_mp_changed.emit(current_mp, max_mp)
	EventBus.player_stamina_changed.emit(current_stamina, max_stamina)
	EntityVFX.spawn_hit_sparks(
		get_parent(),
		global_position + Vector2(0.0, -16.0),
		Color("#73eff7"),
		Color("#fee761"),
		10,
		0.0,
		82.0
	)


func _refresh_equipment_stats_and_visuals(initial: bool) -> void:
	var new_max_hp: int = HeroManager.get_active_base_hp() + InventoryManager.get_max_hp_bonus()
	var new_max_mp: int = HeroManager.get_active_base_mp()
	var new_max_sta: int = HeroManager.get_active_base_stamina() + InventoryManager.get_max_stamina_bonus()
	var hp_changed: bool = (new_max_hp != max_hp)
	var mp_changed: bool = (new_max_mp != max_mp)
	var sta_changed: bool = (new_max_sta != max_stamina)
	if new_max_hp > max_hp and not initial:
		current_hp += (new_max_hp - max_hp)
	max_hp = new_max_hp
	current_hp = clampi(current_hp, 0, max_hp)
	max_mp = new_max_mp
	current_mp = clampi(current_mp, 0, max_mp)
	max_stamina = new_max_sta
	current_stamina = minf(current_stamina, float(max_stamina))
	if not initial:
		if hp_changed:
			SaveManager.player_hp = current_hp
			EventBus.player_hp_changed.emit(current_hp, max_hp)
		if mp_changed:
			EventBus.player_mp_changed.emit(current_mp, max_mp)
		if sta_changed:
			EventBus.player_stamina_changed.emit(current_stamina, max_stamina)

	_apply_equip_sprite(_helmet_overlay, InventoryManager.get_equip_slot_item_id("helmet"))
	_apply_equip_sprite(_body_overlay, InventoryManager.get_equip_slot_item_id("body"))
	_apply_equip_sprite(_shield_overlay, InventoryManager.get_equip_slot_item_id("shield"))


func _apply_equip_sprite(sp: Sprite2D, item_id: String) -> void:
	if sp == null:
		return
	if item_id.is_empty():
		sp.visible = false
		sp.texture = null
		return
	var tex: Texture2D = DataRegistry.load_texture(DataRegistry.get_item_icon_path(item_id))
	sp.texture = tex
	sp.visible = (tex != null)


func _sync_held_weapon_visual() -> void:
	if _weapon_sprite == null:
		return
	var item_id: String = InventoryManager.get_active_item_id()
	if item_id == _cached_weapon_id:
		return
	_cached_weapon_id = item_id
	if item_id.is_empty():
		_weapon_sprite.visible = false
		return
	var def: Dictionary = DataRegistry.get_item(item_id)
	var cat: String = String(def.get("category", ""))
	if cat in ["weapon", "tool"]:
		var tex: Texture2D = DataRegistry.load_texture(DataRegistry.get_item_icon_path(item_id))
		_weapon_sprite.texture = tex
		_weapon_sprite.visible = (tex != null)
	else:
		_weapon_sprite.visible = false


func _on_game_loaded() -> void:
	_apply_active_hero_sprite()
	_refresh_equipment_stats_and_visuals(true)
	if SaveManager.player_hp > 0:
		current_hp = clampi(SaveManager.player_hp, 1, max_hp)
	else:
		current_hp = max_hp
	_clear_poison()
	current_mp = max_mp
	current_stamina = float(max_stamina)
	EventBus.player_hp_changed.emit(current_hp, max_hp)
	EventBus.player_mp_changed.emit(current_mp, max_mp)
	EventBus.player_stamina_changed.emit(current_stamina, max_stamina)
	_sync_held_weapon_visual()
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
		_update_stamina_and_regen(delta)
		_handle_hotbar_input()

	_update_movement(delta, blocked)

	if not blocked:
		_handle_action_input()

	_update_camera_shake(delta)
	_update_visuals(delta)


func _update_stamina_and_regen(delta: float) -> void:
	var regen_rate: float = 1.65 if is_on_floor() else 0.50
	if _is_poisoned:
		regen_rate *= 0.45
	var prev: float = current_stamina
	current_stamina = minf(float(max_stamina), current_stamina + regen_rate * delta)
	_stamina_emit_acc += delta
	if _stamina_emit_acc >= 0.08 or (prev < float(max_stamina) and current_stamina >= float(max_stamina)):
		_stamina_emit_acc = 0.0
		EventBus.player_stamina_changed.emit(current_stamina, max_stamina)

	# Silver Ring passive HP regeneration (authentic +1 HP / 8s)
	var ring_cd: float = InventoryManager.get_ring_hp_regen_interval()
	if ring_cd > 0.0 and current_hp > 0 and current_hp < max_hp:
		_ring_regen_acc += delta
		if _ring_regen_acc >= ring_cd:
			_ring_regen_acc = 0.0
			heal(1)
	else:
		_ring_regen_acc = 0.0


func _update_camera_shake(delta: float) -> void:
	if _camera == null:
		return
	if _shake_timer > 0.0:
		_shake_timer = maxf(0.0, _shake_timer - delta)
		var falloff: float = _shake_timer / maxf(0.01, _shake_duration)
		var amp: float = _shake_intensity * falloff
		_camera.offset = Vector2(randf_range(-amp, amp), randf_range(-amp, amp))
	else:
		_shake_intensity = 0.0
		_camera.offset = Vector2.ZERO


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
				_action_shape.position.x = _facing_dir * 16.0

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
			velocity.y = maxf(velocity.y, 70.0)
			_coyote_timer = 0.0
			_jump_buffer_timer = 0.0
			dropped_through = true

	# Authentic PS2 Stamina Jump: Ground jump OR mid-air stamina jump (costs 1 green stamina pip!)
	if not dropped_through and _jump_buffer_timer > 0.0:
		if _coyote_timer > 0.0:
			velocity.y = JUMP_VELOCITY
			_coyote_timer = 0.0
			_jump_buffer_timer = 0.0
			current_stamina = maxf(0.0, current_stamina - 0.55)
			EventBus.player_stamina_changed.emit(current_stamina, max_stamina)
			_sprite_scale_vel = Vector2(0.82, 1.24)
			AudioManager.play_sfx("sfx_jump")
			EntityVFX.spawn_hit_sparks(get_parent(), global_position, Color(0.88, 0.94, 0.88), Color.WHITE, 4, 0.0, 42.0)
		elif current_stamina >= 1.0:
			velocity.y = AIR_JUMP_VELOCITY
			_jump_buffer_timer = 0.0
			current_stamina = maxf(0.0, current_stamina - 1.0)
			EventBus.player_stamina_changed.emit(current_stamina, max_stamina)
			_sprite_scale_vel = Vector2(0.80, 1.26)
			AudioManager.play_sfx("sfx_jump", 1.15)
			EntityVFX.spawn_hit_sparks(get_parent(), global_position, Color(0.45, 0.95, 0.55), Color.WHITE, 5, 0.0, 52.0)

	# Variable jump height for crisp platforming feel
	if not blocked and Input.is_action_just_released("jump") and velocity.y < -85.0:
		velocity.y *= 0.58

	velocity.y = minf(velocity.y + GRAVITY * delta, MAX_FALL_SPEED)

	var target_vx: float = move_dir * MOVE_SPEED * HeroManager.get_speed_multiplier()
	_knockback_vx = move_toward(_knockback_vx, 0.0, 540.0 * delta)
	var accel: float = 1050.0 if is_on_floor() else 720.0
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
	var held: bool = Input.is_action_pressed("attack") or EventBus.auto_attack_enabled
	if not just_pressed and not held:
		return

	# Prevent swinging when clicking a HUD/UI control with mouse left button
	var viewport: Viewport = get_viewport()
	if viewport != null and viewport.gui_get_hovered_control() != null:
		if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and not Input.is_key_pressed(KEY_J) and not EventBus.auto_attack_enabled:
			return

	# Authentic PS2: pressing Attack near an NPC / Portal / Chest / Furnace interacts when no monster is right in front!
	if just_pressed and not EventBus.auto_attack_enabled:
		var world_node: Node = get_parent()
		if world_node != null and world_node.get_parent() != null and world_node.get_parent().has_method("try_trigger_interactable_from_a"):
			if not _has_monster_in_swing_range():
				if bool(world_node.get_parent().try_trigger_interactable_from_a()):
					_attack_cooldown = 0.22
					return

	var item_def: Dictionary = InventoryManager.get_active_item_def()
	var category: String = String(item_def.get("category", ""))

	# Single-click actions should not repeat while held or during Auto-Attack
	if category in ["consumable", "placeable", "book", "egg"]:
		if not just_pressed:
			return

	_use_active_item(item_def)


func _has_monster_in_swing_range() -> bool:
	if get_tree() == null:
		return false
	var active_def: Dictionary = InventoryManager.get_active_item_def()
	var w_reach: float = float(active_def.get("reach_bonus", 0.0))
	for node in get_tree().get_nodes_in_group("monsters"):
		if not (node is Node2D) or not is_instance_valid(node) or node.is_queued_for_deletion():
			continue
		var n2d := node as Node2D
		var extra_reach: float = (20.0 if node.is_in_group("boss") else 0.0) + w_reach
		var dx: float = (n2d.global_position.x - global_position.x) * _facing_dir
		var dy: float = absf(n2d.global_position.y - global_position.y)
		if dx >= -10.0 and dx <= (42.0 + extra_reach) and dy <= (38.0 + extra_reach):
			return true
	return false


func _use_active_item(item_def: Dictionary) -> void:
	var item_id: String = String(item_def.get("id", ""))
	var category: String = String(item_def.get("category", ""))
	var raw_cd: float = float(item_def.get("cooldown", 0.32))
	var cooldown: float = maxf(0.14, raw_cd / HeroManager.get_attack_speed_multiplier())
	var atk_bonus: int = InventoryManager.get_total_attack_bonus() + HeroManager.get_active_attack_bonus()
	var harvest_mult: float = HeroManager.get_harvest_multiplier()
	var kb_mult: float = HeroManager.get_knockback_multiplier()

	match category:
		"tool":
			_attack_cooldown = cooldown
			_swing_anim_duration = minf(0.22, cooldown * 0.72)
			_swing_anim_timer = _swing_anim_duration
			_swing_flip_cadence = not _swing_flip_cadence
			_sprite_scale_vel = Vector2(1.16, 0.90)
			AudioManager.play_sfx("sfx_swing")
			EntityVFX.spawn_slash_arc(
				get_parent(),
				global_position + Vector2(_facing_dir * 13.0, -14.0),
				_facing_dir,
				Color(0.96, 0.92, 0.74, 0.88),
				20.0
			)
			var tool_type: String = String(item_def.get("tool_type", ""))
			var power: int = maxi(1, int(round(float(item_def.get("power", 6)) * harvest_mult)))
			var atk: int = int(item_def.get("attack", 4)) + atk_bonus
			var kb: float = float(item_def.get("knockback", 0.0)) * kb_mult
			_hit_resources_in_sector(tool_type, power, false)
			_hit_monsters_in_sector(atk, 0, 0.0, kb)

		"weapon":
			_attack_cooldown = cooldown
			_swing_anim_duration = minf(0.24, cooldown * 0.78)
			_swing_anim_timer = _swing_anim_duration
			_swing_flip_cadence = not _swing_flip_cadence
			_sprite_scale_vel = Vector2(1.22, 0.86)
			# Snappy micro-lunge forward on ground swings for tactile action feel
			if is_on_floor():
				velocity.x += _facing_dir * 26.0
			AudioManager.play_sfx("sfx_swing")
			var atk: int = int(item_def.get("attack", 6)) + atk_bonus
			var kb: float = float(item_def.get("knockback", 165.0)) * kb_mult
			var poison_dps: int = int(item_def.get("poison_dps", 0))
			var poison_dur: float = float(item_def.get("poison_duration", 0.0))
			var w_crit: float = float(item_def.get("crit_bonus", 0.0))
			var w_reach: float = float(item_def.get("reach_bonus", 0.0))
			var w_lifesteal: float = float(item_def.get("lifesteal_chance", 0.0))
			var arc_col := Color(1.0, 0.96, 0.78, 0.95)
			var arc_radius: float = float(item_def.get("slash_radius", 24.0))
			if item_def.has("slash_color"):
				arc_col = Color(String(item_def["slash_color"]))
				arc_col.a = 0.96
			elif item_id == "flame_greatsword":
				arc_col = Color(1.0, 0.44, 0.12, 0.98)
				arc_radius = 30.0
			elif poison_dps > 0:
				arc_col = Color(0.58, 1.0, 0.36, 0.96)
				arc_radius = 27.0
			EntityVFX.spawn_slash_arc(
				get_parent(),
				global_position + Vector2(_facing_dir * (16.0 + w_reach * 0.35), -14.0),
				_facing_dir,
				arc_col,
				arc_radius
			)
			_hit_monsters_in_sector(atk, poison_dps, poison_dur, kb, w_reach, w_crit, w_lifesteal)
			_hit_resources_in_sector("weapon", maxi(3, atk), true)

		"consumable":
			_attack_cooldown = 0.40
			if current_hp >= max_hp:
				EventBus.toast_requested.emit("生命值已满，无需使用！")
				return
			if InventoryManager.remove_item(item_id, 1):
				var heal_amt: int = int(item_def.get("heal_amount", 5)) + HeroManager.get_heal_bonus()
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
			_attack_cooldown = 0.30
			_swing_anim_duration = 0.16
			_swing_anim_timer = 0.16
			_sprite_scale_vel = Vector2(1.14, 0.92)
			AudioManager.play_sfx("sfx_swing", 1.16)
			EntityVFX.spawn_slash_arc(
				get_parent(),
				global_position + Vector2(_facing_dir * 11.0, -14.0),
				_facing_dir,
				Color(0.90, 0.92, 0.98, 0.72),
				15.0
			)
			_hit_resources_in_sector("hand", 3, true)
			_hit_monsters_in_sector(2 + atk_bonus, 0, 0.0, 85.0 * kb_mult)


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
	EntityVFX.spawn_hit_sparks(parent_node, place_pos + Vector2(0.0, -10.0), Color(0.84, 0.62, 0.36), Color.WHITE, 7, 0.0, 65.0)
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

	if get_tree() != null:
		for node in get_tree().get_nodes_in_group("resources"):
			if not (node is Node2D) or targets.has(node):
				continue
			var n2d := node as Node2D
			var dx: float = (n2d.global_position.x - global_position.x) * _facing_dir
			var dy: float = absf(n2d.global_position.y - global_position.y)
			if dx >= -8.0 and dx <= 38.0 and dy <= 36.0:
				targets.append(node)

	var hit_any: bool = false
	for res_node in targets:
		if not is_instance_valid(res_node) or not res_node.has_method("hit_by_tool"):
			continue
		if any_tool_only:
			var r_type: String = String(res_node.get("resource_type")) if "resource_type" in res_node else ""
			var r_def: Dictionary = DataRegistry.get_resource_node_def(r_type)
			if not r_def.is_empty() and String(r_def.get("required_tool", "any")) != "any":
				continue
		res_node.hit_by_tool(tool_type, power, global_position.x)
		hit_any = true

	if hit_any:
		EventBus.camera_shake_requested.emit(1.8, 0.08)


func _hit_monsters_in_sector(
	damage: int,
	poison_dps: int,
	poison_duration: float,
	knockback_force: float = 165.0,
	reach_bonus: float = 0.0,
	weapon_crit_bonus: float = 0.0,
	weapon_lifesteal: float = 0.0
) -> void:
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
			var extra_reach: float = (20.0 if node.is_in_group("boss") else 0.0) + reach_bonus
			var dx: float = (n2d.global_position.x - global_position.x) * _facing_dir
			var dy: float = absf(n2d.global_position.y - global_position.y)
			if dx >= -10.0 and dx <= (42.0 + extra_reach) and dy <= (38.0 + extra_reach):
				targets.append(node)

	var crit_rate: float = clampf(
		HeroManager.get_crit_chance() + InventoryManager.get_total_crit_bonus() + weapon_crit_bonus,
		0.05,
		0.90
	)
	var lifesteal_rate: float = clampf(
		InventoryManager.get_total_lifesteal_chance() + weapon_lifesteal,
		0.0,
		0.75
	)
	var landed_hits: int = 0
	var landed_crit: bool = false
	for mob in targets:
		if not is_instance_valid(mob) or not mob.has_method("take_hit"):
			continue
		var is_crit: bool = (randf() < crit_rate)
		var final_dmg: int = maxi(1, int(round(float(damage) * CRIT_MULTIPLIER))) if is_crit else damage
		if mob.has_method("take_hit_detailed"):
			mob.take_hit_detailed(final_dmg, _facing_dir, poison_dps, poison_duration, knockback_force, is_crit)
		else:
			mob.take_hit(final_dmg, _facing_dir, poison_dps, poison_duration)
		landed_hits += 1
		if is_crit:
			landed_crit = true

	if landed_hits > 0:
		if lifesteal_rate > 0.0 and current_hp < max_hp and randf() < lifesteal_rate:
			current_hp = mini(max_hp, current_hp + 1)
			SaveManager.player_hp = current_hp
			EventBus.player_hp_changed.emit(current_hp, max_hp)
			EntityVFX.spawn_floating_text(
				get_parent(),
				global_position + Vector2(0.0, -44.0),
				"吸血 +1",
				Color("#ff77a8")
			)
			EntityVFX.spawn_hit_sparks(
				get_parent(),
				global_position + Vector2(0.0, -14.0),
				Color("#ff77a8"),
				Color("#fee761"),
				6,
				0.0,
				70.0
			)
		if landed_crit:
			AudioManager.play_sfx("sfx_crit")
			EventBus.camera_shake_requested.emit(4.2, 0.14)
			EntityVFX.trigger_hitstop(get_tree(), 0.052)
		else:
			EventBus.camera_shake_requested.emit(2.4, 0.09)
			EntityVFX.trigger_hitstop(get_tree(), 0.030)


func _apply_poison(duration_sec: float) -> void:
	if HeroManager.is_poison_immune():
		return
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
	if HeroManager.is_poison_immune():
		_clear_poison()
		return
	_poison_timer -= delta
	_poison_tick_acc += delta
	if _poison_tick_acc >= POISON_TICK_INTERVAL:
		_poison_tick_acc -= POISON_TICK_INTERVAL
		current_hp = maxi(0, current_hp - POISON_DAMAGE_PER_TICK)
		SaveManager.player_hp = current_hp
		EntityVFX.spawn_floating_text(
			get_parent(),
			global_position + Vector2(0.0, -34.0),
			"-%d" % POISON_DAMAGE_PER_TICK,
			Color(0.58, 0.96, 0.34)
		)
		EventBus.player_damaged.emit(POISON_DAMAGE_PER_TICK, current_hp, max_hp)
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
	EventBus.set_auto_attack(false)
	EventBus.player_died.emit()
	_clear_poison()
	current_hp = max_hp
	current_stamina = float(max_stamina)
	SaveManager.player_hp = current_hp
	_invincible_timer = 1.0
	_knockback_vx = 0.0
	velocity = Vector2.ZERO
	EventBus.player_hp_changed.emit(current_hp, max_hp)
	EventBus.player_stamina_changed.emit(current_stamina, max_stamina)
	EventBus.toast_requested.emit("力竭倒下，已安全送回像素镇！")
	EventBus.scene_change_requested.emit("pixel_town")
	_is_dying = false


func _update_visuals(delta: float) -> void:
	if _sprite == null:
		return
	_sprite.flip_h = (_facing_dir < 0.0)
	_sprite_scale_vel = _sprite_scale_vel.lerp(Vector2.ONE, minf(1.0, delta * 18.0))
	_sprite.scale = _sprite_scale_vel

	# Flip equipped shield/helmet overlays cleanly with facing direction
	if _helmet_overlay != null:
		_helmet_overlay.flip_h = _sprite.flip_h
	if _body_overlay != null:
		_body_overlay.flip_h = _sprite.flip_h
	if _shield_overlay != null:
		_shield_overlay.flip_h = _sprite.flip_h
		_shield_overlay.position.x = -6.0 * _facing_dir

	# Dynamic held weapon/tool swing arc!
	if _weapon_pivot != null and _weapon_sprite != null:
		_weapon_pivot.position = Vector2(_facing_dir * 5.0, -12.0)
		_weapon_pivot.scale.x = _facing_dir
		if _swing_anim_timer > 0.0:
			var prog: float = 1.0 - (_swing_anim_timer / maxf(0.05, _swing_anim_duration))
			var deg: float
			if prog < 0.18:
				# Snappy anticipation wind-up
				deg = lerpf(-15.0, -68.0, prog / 0.18)
			elif prog < 0.56:
				# Explosive full-arc strike!
				var u: float = (prog - 0.18) / 0.38
				deg = lerpf(-68.0, 118.0, 1.0 - pow(1.0 - u, 3.0))
			else:
				# Crisp follow-through settle
				var u2: float = (prog - 0.56) / 0.44
				deg = lerpf(118.0, 12.0, u2)
			_weapon_pivot.rotation_degrees = deg
			var reach_boost: float = 1.28 if (prog >= 0.18 and prog <= 0.58) else 1.08
			_weapon_sprite.scale = Vector2(reach_boost, reach_boost)
		else:
			var bob: float = sin(_walk_anim_timer * 2.2) * 5.0 if absf(velocity.x) > 10.0 else 0.0
			_weapon_pivot.rotation_degrees = -14.0 + bob
			_weapon_sprite.scale = Vector2(1.02, 1.02)

	if _swing_anim_timer > 0.0:
		_sprite.frame = 3
	elif not is_on_floor():
		_sprite.frame = 2
	elif absf(velocity.x) > 12.0:
		_walk_anim_timer += delta * 9.0
		_sprite.frame = 1 if (int(_walk_anim_timer) % 2 == 0) else 2
	else:
		_walk_anim_timer = 0.0
		_sprite.frame = 0

	var base_col := Color.WHITE
	if _hurt_flash_timer > 0.0:
		base_col = Color(2.6, 2.6, 2.6, 1.0)
	elif _is_poisoned:
		base_col = Color(0.62, 1.0, 0.56, 1.0)

	if _invincible_timer > 0.0 and _hurt_flash_timer <= 0.0:
		base_col.a = 0.55 if (int(_invincible_timer * 18.0) % 2 == 0) else 1.0
	_sprite.modulate = base_col
