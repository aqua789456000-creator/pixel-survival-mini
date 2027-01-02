extends Node2D
## Root scene assembler: manages WorldContainer, 8 UI overlays on CanvasLayer (incl. HeroSelectModal & WorldSelectModal),
## 5-map switching, modal state, PC keyboard shortcuts (C/I/P/F/M/H/ESC), and Android Back navigation.

const MAP_SCENES: Dictionary = {
	"pixel_town": "res://scenes/worlds/PixelTown.tscn",
	"grasslands": "res://scenes/worlds/Grasslands.tscn",
	"darklands": "res://scenes/worlds/Darklands.tscn",
	"arena": "res://scenes/worlds/ArenaWorld.tscn",
	"survival": "res://scenes/worlds/SurvivalWorld.tscn"
}

const HUD_SCENE_PATH: String = "res://scenes/ui/HUD.tscn"
const TOUCH_SCENE_PATH: String = "res://scenes/ui/TouchControls.tscn"
const HERO_MODAL_SCENE_PATH: String = "res://scenes/ui/HeroSelectModal.tscn"
const INV_MODAL_SCENE_PATH: String = "res://scenes/ui/InventoryCraftModal.tscn"
const NPC_MODAL_SCENE_PATH: String = "res://scenes/ui/NpcDialogModal.tscn"
const SMELT_PET_MODAL_SCENE_PATH: String = "res://scenes/ui/SmeltPetModal.tscn"
const WORLD_SELECT_MODAL_SCENE_PATH: String = "res://scenes/ui/WorldSelectModal.tscn"
const PAUSE_MENU_SCENE_PATH: String = "res://scenes/ui/PauseMenu.tscn"

var current_map_id: String = "pixel_town"
var current_world: Node2D = null

var _world_container: Node2D = null
var _ui_layer: CanvasLayer = null
var _hud: Control = null
var _touch_controls: Control = null
var _hero_modal: Control = null
var _inv_modal: Control = null
var _npc_modal: Control = null
var _smelt_pet_modal: Control = null
var _world_select_modal: Control = null
var _pause_menu: Control = null


func _ready() -> void:
	get_tree().set_auto_accept_quit(false)
	get_tree().set_quit_on_go_back(false)
	get_tree().set_meta("modal_open", false)

	_world_container = Node2D.new()
	_world_container.name = "WorldContainer"
	add_child(_world_container)

	_ui_layer = CanvasLayer.new()
	_ui_layer.name = "UILayer"
	_ui_layer.layer = 10
	add_child(_ui_layer)

	_mount_ui_scenes()
	_connect_signals()

	if SaveManager.has_save():
		SaveManager.load_game()

	var initial_map: String = SaveManager.current_map
	if not MAP_SCENES.has(initial_map):
		initial_map = "pixel_town"
	load_map(initial_map)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		SaveManager.save_game()
		get_tree().quit()
	elif what == NOTIFICATION_APPLICATION_PAUSED:
		SaveManager.save_game()
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if _any_non_pause_modal_open():
			_close_non_pause_modals()
			_sync_modal_meta()
		else:
			_toggle_pause_menu()


func _exit_tree() -> void:
	if EventBus.scene_change_requested.is_connected(_on_scene_change_requested):
		EventBus.scene_change_requested.disconnect(_on_scene_change_requested)
	if EventBus.combo_book_opened.is_connected(_on_combo_book_opened):
		EventBus.combo_book_opened.disconnect(_on_combo_book_opened)
	if EventBus.smelt_modal_requested.is_connected(_on_smelt_modal_requested):
		EventBus.smelt_modal_requested.disconnect(_on_smelt_modal_requested)
	if EventBus.world_selector_requested.is_connected(_on_world_selector_requested):
		EventBus.world_selector_requested.disconnect(_on_world_selector_requested)
	if EventBus.hero_modal_requested.is_connected(_toggle_hero_modal):
		EventBus.hero_modal_requested.disconnect(_toggle_hero_modal)


func _mount_ui_scenes() -> void:
	_hud = _instantiate_ui(HUD_SCENE_PATH, "HUD")
	_touch_controls = _instantiate_ui(TOUCH_SCENE_PATH, "TouchControls")
	_hero_modal = _instantiate_ui(HERO_MODAL_SCENE_PATH, "HeroSelectModal")
	_inv_modal = _instantiate_ui(INV_MODAL_SCENE_PATH, "InventoryCraftModal")
	_npc_modal = _instantiate_ui(NPC_MODAL_SCENE_PATH, "NpcDialogModal")
	_smelt_pet_modal = _instantiate_ui(SMELT_PET_MODAL_SCENE_PATH, "SmeltPetModal")
	_world_select_modal = _instantiate_ui(WORLD_SELECT_MODAL_SCENE_PATH, "WorldSelectModal")
	_pause_menu = _instantiate_ui(PAUSE_MENU_SCENE_PATH, "PauseMenu")

	if is_instance_valid(_hud):
		if _hud.has_signal("hero_button_pressed"):
			_hud.hero_button_pressed.connect(_toggle_hero_modal)
		if _hud.has_signal("inventory_button_pressed"):
			_hud.inventory_button_pressed.connect(_toggle_inventory_modal)
		if _hud.has_signal("smelt_pet_button_pressed"):
			_hud.smelt_pet_button_pressed.connect(_toggle_smelt_pet_modal.bind("smelt"))
		if _hud.has_signal("world_select_button_pressed"):
			_hud.world_select_button_pressed.connect(_on_world_selector_requested)
		if _hud.has_signal("pause_button_pressed"):
			_hud.pause_button_pressed.connect(_toggle_pause_menu)
		if _hud.has_signal("touch_toggle_pressed"):
			_hud.touch_toggle_pressed.connect(_on_touch_toggle_pressed)
		if is_instance_valid(_touch_controls) and _touch_controls.has_method("is_touch_enabled") and _hud.has_method("set_touch_indicator"):
			_hud.set_touch_indicator(bool(_touch_controls.is_touch_enabled()))

	for modal in [_hero_modal, _inv_modal, _npc_modal, _smelt_pet_modal, _world_select_modal, _pause_menu]:
		if is_instance_valid(modal):
			if modal.has_signal("modal_opened"):
				modal.modal_opened.connect(_on_any_modal_opened.bind(modal))
			if modal.has_signal("modal_closed"):
				modal.modal_closed.connect(_sync_modal_meta)


func _on_touch_toggle_pressed() -> void:
	if is_instance_valid(_touch_controls) and _touch_controls.has_method("toggle_touch_enabled"):
		var active: bool = bool(_touch_controls.toggle_touch_enabled())
		if is_instance_valid(_hud) and _hud.has_method("set_touch_indicator"):
			_hud.set_touch_indicator(active)
		EventBus.toast_requested.emit("虚拟触控按键：%s" % ("已开启" if active else "已隐藏"))


func _instantiate_ui(scene_path: String, fallback_name: String) -> Control:
	if not ResourceLoader.exists(scene_path):
		push_warning("Main: missing UI scene %s" % scene_path)
		return null
	var packed := ResourceLoader.load(scene_path) as PackedScene
	if packed == null:
		return null
	var inst := packed.instantiate() as Control
	if inst != null:
		inst.name = fallback_name
		_ui_layer.add_child(inst)
	return inst


func _connect_signals() -> void:
	EventBus.scene_change_requested.connect(_on_scene_change_requested)
	EventBus.combo_book_opened.connect(_on_combo_book_opened)
	EventBus.smelt_modal_requested.connect(_on_smelt_modal_requested)
	EventBus.world_selector_requested.connect(_on_world_selector_requested)
	EventBus.hero_modal_requested.connect(_toggle_hero_modal)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		AudioManager.play_sfx("sfx_ui_click")
		if _any_non_pause_modal_open():
			_close_non_pause_modals()
			_sync_modal_meta()
		elif _is_modal_visible(_pause_menu):
			_close_modal_safe(_pause_menu)
			_sync_modal_meta()
		else:
			if is_instance_valid(_pause_menu) and _pause_menu.has_method("open_modal"):
				_pause_menu.open_modal()
		return

	if event.is_action_pressed("inventory"):
		get_viewport().set_input_as_handled()
		if _is_modal_visible(_pause_menu):
			return
		AudioManager.play_sfx("sfx_ui_click")
		_toggle_inventory_modal()
		return

	if event is InputEventKey:
		var kev := event as InputEventKey
		if kev.pressed and not kev.echo:
			if kev.physical_keycode == KEY_C:
				if not _is_modal_visible(_pause_menu):
					get_viewport().set_input_as_handled()
					AudioManager.play_sfx("sfx_ui_click")
					_toggle_hero_modal()
				return
			elif kev.physical_keycode == KEY_P:
				if not _is_modal_visible(_pause_menu):
					get_viewport().set_input_as_handled()
					AudioManager.play_sfx("sfx_ui_click")
					_toggle_smelt_pet_modal("smelt")
				return
			elif kev.physical_keycode == KEY_F:
				if not _any_modal_open():
					get_viewport().set_input_as_handled()
					AudioManager.play_sfx("sfx_ui_click")
					EventBus.set_auto_attack(not EventBus.auto_attack_enabled)
				return
			elif kev.physical_keycode == KEY_M:
				if not _is_modal_visible(_pause_menu):
					get_viewport().set_input_as_handled()
					AudioManager.play_sfx("sfx_ui_click")
					if current_map_id == "pixel_town":
						_on_world_selector_requested()
					else:
						EventBus.toast_requested.emit("请在像素镇打开选图面板，或按 H 立即回城！")
				return

	if event.is_action_pressed("return_town"):
		if _any_modal_open():
			return
		get_viewport().set_input_as_handled()
		AudioManager.play_sfx("sfx_ui_click")
		if current_map_id != "pixel_town":
			EventBus.bomb_return_requested.emit()
		else:
			EventBus.toast_requested.emit("已在像素镇中")
		return


func load_map(map_id: String) -> void:
	var target_id: String = map_id if MAP_SCENES.has(map_id) else "pixel_town"
	_close_all_modals()

	current_map_id = target_id
	SaveManager.current_map = target_id
	EventBus.set_auto_attack(false)

	EventBus.boss_hp_changed.emit("", 0, 1, false)
	EventBus.player_poison_changed.emit(false)
	EventBus.arena_status_changed.emit(0, 0.0, false, false)
	EventBus.survival_status_changed.emit(false, 0.0, 0, false)
	if is_instance_valid(_hud):
		if _hud.has_method("hide_boss_bar"):
			_hud.hide_boss_bar()
		if _hud.has_method("hide_mode_banners"):
			_hud.hide_mode_banners()

	for child in _world_container.get_children():
		_world_container.remove_child(child)
		child.queue_free()
	current_world = null

	var scene_path: String = String(MAP_SCENES[target_id])
	if ResourceLoader.exists(scene_path):
		var packed := ResourceLoader.load(scene_path) as PackedScene
		if packed != null:
			var world_inst := packed.instantiate() as Node2D
			if world_inst != null:
				_world_container.add_child(world_inst)
				current_world = world_inst

	if is_instance_valid(_hud) and _hud.has_method("set_map_name"):
		_hud.set_map_name(target_id)


func _toggle_hero_modal() -> void:
	if _is_modal_visible(_hero_modal):
		_close_modal_safe(_hero_modal)
	else:
		_close_all_modals()
		if is_instance_valid(_hero_modal) and _hero_modal.has_method("open_modal"):
			_hero_modal.open_modal()
	_sync_modal_meta()


func _toggle_inventory_modal() -> void:
	if _is_modal_visible(_inv_modal):
		_close_modal_safe(_inv_modal)
	else:
		_close_all_modals()
		if is_instance_valid(_inv_modal) and _inv_modal.has_method("open_modal"):
			_inv_modal.open_modal(false)
	_sync_modal_meta()


func _toggle_smelt_pet_modal(default_tab: String = "smelt") -> void:
	if _is_modal_visible(_smelt_pet_modal):
		_close_modal_safe(_smelt_pet_modal)
	else:
		_close_all_modals()
		if is_instance_valid(_smelt_pet_modal) and _smelt_pet_modal.has_method("open_modal"):
			_smelt_pet_modal.open_modal(default_tab)
	_sync_modal_meta()


func _toggle_pause_menu() -> void:
	if _is_modal_visible(_pause_menu):
		_close_modal_safe(_pause_menu)
	else:
		_close_all_modals()
		if is_instance_valid(_pause_menu) and _pause_menu.has_method("open_modal"):
			_pause_menu.open_modal()
	_sync_modal_meta()


func _on_combo_book_opened() -> void:
	_close_all_modals()
	if is_instance_valid(_inv_modal) and _inv_modal.has_method("open_modal"):
		_inv_modal.open_modal(true)
	_sync_modal_meta()


func _on_smelt_modal_requested(default_tab: String) -> void:
	_close_all_modals()
	if is_instance_valid(_smelt_pet_modal) and _smelt_pet_modal.has_method("open_modal"):
		_smelt_pet_modal.open_modal(default_tab)
	_sync_modal_meta()


func _on_world_selector_requested() -> void:
	if _is_modal_visible(_world_select_modal):
		_close_modal_safe(_world_select_modal)
	else:
		_close_all_modals()
		if is_instance_valid(_world_select_modal) and _world_select_modal.has_method("open_modal"):
			_world_select_modal.open_modal()
	_sync_modal_meta()


func _on_any_modal_opened(opened_modal: Control) -> void:
	for m in [_hero_modal, _inv_modal, _npc_modal, _smelt_pet_modal, _world_select_modal, _pause_menu]:
		if m != opened_modal and _is_modal_visible(m):
			_close_modal_safe(m)
	_sync_modal_meta()


func _any_non_pause_modal_open() -> bool:
	return (
		_is_modal_visible(_hero_modal)
		or _is_modal_visible(_inv_modal)
		or _is_modal_visible(_npc_modal)
		or _is_modal_visible(_smelt_pet_modal)
		or _is_modal_visible(_world_select_modal)
	)


func _close_non_pause_modals() -> void:
	_close_modal_safe(_hero_modal)
	_close_modal_safe(_inv_modal)
	_close_modal_safe(_npc_modal)
	_close_modal_safe(_smelt_pet_modal)
	_close_modal_safe(_world_select_modal)


func _close_all_modals() -> void:
	_close_non_pause_modals()
	_close_modal_safe(_pause_menu)
	_sync_modal_meta()


func _close_modal_safe(modal: Control) -> void:
	if is_instance_valid(modal) and modal.has_method("close_modal"):
		modal.close_modal()


func _is_modal_visible(modal: Control) -> bool:
	return is_instance_valid(modal) and modal.visible


func _any_modal_open() -> bool:
	return _any_non_pause_modal_open() or _is_modal_visible(_pause_menu)


func _sync_modal_meta() -> void:
	get_tree().set_meta("modal_open", _any_modal_open())


func _on_scene_change_requested(map_id: String) -> void:
	var target_id: String = map_id if MAP_SCENES.has(map_id) else "pixel_town"
	SaveManager.current_map = target_id
	call_deferred("load_map", target_id)
