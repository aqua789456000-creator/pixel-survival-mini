extends Control
## Authentic Pixel Survival Game 2 HD 1280x720+ HUD:
## - Top-Left: Red HP Bar, Blue MP Bar, Green Stamina Multi-Jump Bar (with pips), ATK/DEF/Coins/Tokens, Pet & Poison badges
## - Top-Center: 24h Day/Night Sun-Moon Clock + Map Pill, Boss HP Bar, Arena/Survival Banner, Crisp Toasts
## - Top-Right: Backpack, Furnace/Pet, AUTO Attack Toggle, Bomb Return (or World Select in Town), Menu, Touch Toggle
## - Bottom-Center: 5-Slot Crisp Pixel Hotbar with Active Item ATK/Description Strip
## - Full-Screen Red Damage Flash Vignette

const PixelTheme = preload("res://scripts/ui/PixelTheme.gd")

signal hero_button_pressed()
signal inventory_button_pressed()
signal smelt_pet_button_pressed()
signal pause_button_pressed()
signal touch_toggle_pressed()
signal world_select_button_pressed()

const MAX_TOASTS: int = 2
const TOAST_DURATION: float = 2.4
const STATUS_BAR_W: float = 236.0
const BOSS_BAR_W: float = 440.0

var _hero_portrait: TextureRect = null
var _hero_name_label: Label = null
var _hp_fill: ColorRect = null
var _hp_label: Label = null
var _mp_fill: ColorRect = null
var _mp_label: Label = null
var _sta_fill: ColorRect = null
var _sta_label: Label = null
var _sta_pip_layer: Control = null
var _stats_label: Label = null
var _coins_label: Label = null
var _pet_label: Label = null
var _poison_badge: PanelContainer = null

var _clock_panel: PanelContainer = null
var _clock_label: Label = null
var _current_map_id: String = "pixel_town"
var _clock_hour: int = 10
var _clock_phase: String = "白天"

var _boss_panel: PanelContainer = null
var _boss_name_label: Label = null
var _boss_hp_fill: ColorRect = null
var _boss_hp_label: Label = null

var _mode_panel: PanelContainer = null
var _mode_label: Label = null
var _active_mode_kind: String = ""

var _btn_auto: Button = null
var _btn_bomb_or_world: Button = null
var _touch_toggle_btn: Button = null

var _hotbar_buttons: Array[Button] = []
var _hotbar_icon_hosts: Array[Control] = []
var _hotbar_count_labels: Array[Label] = []
var _active_item_label: Label = null
var _pc_hint: Label = null

var _toast_box: VBoxContainer = null
var _toasts: Array[Dictionary] = []

var _damage_vignette: ColorRect = null
var _damage_flash_alpha: float = 0.0

var _current_hp: int = 5
var _max_hp: int = 5
var _current_mp: int = 5
var _max_mp: int = 5
var _current_sta: float = 5.0
var _max_sta: int = 5


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_damage_vignette()
	_build_top_left_status()
	_build_top_center_stack()
	_build_top_right_actions()
	_build_bottom_hotbar()

	EventBus.player_hp_changed.connect(_on_player_hp_changed)
	EventBus.player_mp_changed.connect(_on_player_mp_changed)
	EventBus.player_stamina_changed.connect(_on_player_stamina_changed)
	EventBus.player_damaged.connect(_on_player_damaged)
	EventBus.player_poison_changed.connect(_on_player_poison_changed)
	EventBus.boss_hp_changed.connect(_on_boss_hp_changed)
	EventBus.inventory_changed.connect(_refresh_inventory_hud)
	EventBus.hotbar_selection_changed.connect(_on_hotbar_selection_changed)
	EventBus.game_loaded.connect(_refresh_all)
	EventBus.toast_requested.connect(_on_toast_requested)
	EventBus.craft_attempted.connect(_on_craft_attempted)
	EventBus.quest_updated.connect(_on_quest_updated)
	EventBus.item_picked_up.connect(_on_item_picked_up)
	EventBus.pet_changed.connect(_on_pet_changed)
	EventBus.egg_hatched.connect(_on_pet_changed)
	EventBus.hero_changed.connect(_on_hero_changed)
	EventBus.hero_unlocked.connect(_on_hero_changed)
	EventBus.arena_status_changed.connect(_on_arena_status_changed)
	EventBus.survival_status_changed.connect(_on_survival_status_changed)
	EventBus.time_of_day_changed.connect(_on_time_of_day_changed)
	EventBus.auto_attack_changed.connect(_on_auto_attack_changed)

	_max_hp = HeroManager.get_active_base_hp() + InventoryManager.get_max_hp_bonus()
	_current_hp = clampi(SaveManager.player_hp, 1, _max_hp) if SaveManager.player_hp > 0 else _max_hp
	_max_mp = HeroManager.get_active_base_mp()
	_current_mp = _max_mp
	_max_sta = HeroManager.get_active_base_stamina() + InventoryManager.get_max_stamina_bonus()
	_current_sta = float(_max_sta)
	_refresh_all()


func _exit_tree() -> void:
	var pairs: Array = [
		[EventBus.player_hp_changed, _on_player_hp_changed],
		[EventBus.player_mp_changed, _on_player_mp_changed],
		[EventBus.player_stamina_changed, _on_player_stamina_changed],
		[EventBus.player_damaged, _on_player_damaged],
		[EventBus.player_poison_changed, _on_player_poison_changed],
		[EventBus.boss_hp_changed, _on_boss_hp_changed],
		[EventBus.inventory_changed, _refresh_inventory_hud],
		[EventBus.hotbar_selection_changed, _on_hotbar_selection_changed],
		[EventBus.game_loaded, _refresh_all],
		[EventBus.toast_requested, _on_toast_requested],
		[EventBus.craft_attempted, _on_craft_attempted],
		[EventBus.quest_updated, _on_quest_updated],
		[EventBus.item_picked_up, _on_item_picked_up],
		[EventBus.pet_changed, _on_pet_changed],
		[EventBus.egg_hatched, _on_pet_changed],
		[EventBus.hero_changed, _on_hero_changed],
		[EventBus.hero_unlocked, _on_hero_changed],
		[EventBus.arena_status_changed, _on_arena_status_changed],
		[EventBus.survival_status_changed, _on_survival_status_changed],
		[EventBus.time_of_day_changed, _on_time_of_day_changed],
		[EventBus.auto_attack_changed, _on_auto_attack_changed]
	]
	for p in pairs:
		if p[0].is_connected(p[1]):
			p[0].disconnect(p[1])


func _process(delta: float) -> void:
	if _damage_flash_alpha > 0.0 and is_instance_valid(_damage_vignette):
		_damage_flash_alpha = maxf(0.0, _damage_flash_alpha - delta * 2.2)
		_damage_vignette.color = Color(0.95, 0.14, 0.18, _damage_flash_alpha)

	for i in range(_toasts.size() - 1, -1, -1):
		var t: Dictionary = _toasts[i]
		var left: float = float(t["time_left"]) - delta
		t["time_left"] = left
		var node: Control = t["node"]
		if not is_instance_valid(node):
			_toasts.remove_at(i)
			continue
		if left <= 0.0:
			node.queue_free()
			_toasts.remove_at(i)
		elif left < 0.5:
			node.modulate.a = clampf(left / 0.5, 0.0, 1.0)


func _build_damage_vignette() -> void:
	_damage_vignette = ColorRect.new()
	_damage_vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	_damage_vignette.color = Color(0.95, 0.14, 0.18, 0.0)
	_damage_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_damage_vignette)


func _build_top_left_status() -> void:
	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	panel.position = Vector2(14.0, 12.0)
	panel.custom_minimum_size = Vector2(332.0, 0.0)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", PixelTheme.make_panel_style(Color(0.09, 0.08, 0.15, 0.88), PixelTheme.COL_BORDER_LIGHT, 3, 10, 8))
	add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 5)
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(vbox)

	# Row 0: Active Hero Portrait & Name Badge
	var hero_row := HBoxContainer.new()
	hero_row.add_theme_constant_override("separation", 8)
	hero_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(hero_row)

	var pframe := Panel.new()
	pframe.custom_minimum_size = Vector2(32.0, 32.0)
	pframe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pframe.add_theme_stylebox_override("panel", PixelTheme.make_panel_style(Color("#12101e"), PixelTheme.COL_GOLD, 2, 0, 0))
	hero_row.add_child(pframe)

	_hero_portrait = TextureRect.new()
	_hero_portrait.position = Vector2(2.0, 2.0)
	_hero_portrait.size = Vector2(28.0, 28.0)
	_hero_portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_hero_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_hero_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_hero_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pframe.add_child(_hero_portrait)

	_hero_name_label = Label.new()
	_hero_name_label.text = "西装男 (2/8)"
	_hero_name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	PixelTheme.style_label(_hero_name_label, 17, PixelTheme.COL_GOLD, 3)
	_hero_name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hero_row.add_child(_hero_name_label)

	var is_mobile: bool = OS.has_feature("mobile") or OS.get_name() == "Android"
	var btn_swap_hero := Button.new()
	btn_swap_hero.text = "换人" if is_mobile else "换人[C]"
	btn_swap_hero.custom_minimum_size = Vector2(64.0 if is_mobile else 78.0, 28.0)
	PixelTheme.style_button(btn_swap_hero, PixelTheme.COL_CYAN, 14, Color("#1d3e52"))
	btn_swap_hero.pressed.connect(func() -> void:
		AudioManager.play_sfx("sfx_ui_click")
		hero_button_pressed.emit()
	)
	hero_row.add_child(btn_swap_hero)

	# Row 1: HP Bar (Red) + Poison Badge
	var hp_row := HBoxContainer.new()
	hp_row.add_theme_constant_override("separation", 8)
	hp_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(hp_row)

	var hp_tag := Label.new()
	hp_tag.text = "HP"
	hp_tag.custom_minimum_size = Vector2(40.0, 0.0)
	PixelTheme.style_label(hp_tag, 17, PixelTheme.COL_HP_RED, 3)
	hp_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hp_row.add_child(hp_tag)

	var hp_bg := Panel.new()
	hp_bg.custom_minimum_size = Vector2(STATUS_BAR_W + 4.0, 24.0)
	hp_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hp_bg.add_theme_stylebox_override("panel", PixelTheme.make_panel_style(PixelTheme.COL_HP_BG, Color("#8a2b40"), 2, 0, 0))
	hp_row.add_child(hp_bg)

	_hp_fill = ColorRect.new()
	_hp_fill.position = Vector2(2.0, 2.0)
	_hp_fill.size = Vector2(STATUS_BAR_W, 20.0)
	_hp_fill.color = PixelTheme.COL_HP_RED
	_hp_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hp_bg.add_child(_hp_fill)

	_hp_label = Label.new()
	_hp_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hp_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	PixelTheme.style_label(_hp_label, 16, Color.WHITE, 3)
	_hp_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hp_bg.add_child(_hp_label)

	_poison_badge = PanelContainer.new()
	_poison_badge.visible = false
	_poison_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_poison_badge.add_theme_stylebox_override("panel", PixelTheme.make_panel_style(PixelTheme.COL_POISON, Color("#f7b2ff"), 2, 6, 1))
	var p_lbl := Label.new()
	p_lbl.text = "中毒!"
	PixelTheme.style_label(p_lbl, 15, Color.WHITE, 2)
	p_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_poison_badge.add_child(p_lbl)
	hp_row.add_child(_poison_badge)

	# Row 2: MP Bar (Blue)
	var mp_row := HBoxContainer.new()
	mp_row.add_theme_constant_override("separation", 8)
	mp_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(mp_row)

	var mp_tag := Label.new()
	mp_tag.text = "MP"
	mp_tag.custom_minimum_size = Vector2(40.0, 0.0)
	PixelTheme.style_label(mp_tag, 15, PixelTheme.COL_MP_BLUE, 3)
	mp_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mp_row.add_child(mp_tag)

	var mp_bg := Panel.new()
	mp_bg.custom_minimum_size = Vector2(STATUS_BAR_W + 4.0, 20.0)
	mp_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mp_bg.add_theme_stylebox_override("panel", PixelTheme.make_panel_style(PixelTheme.COL_MP_BG, Color("#2c5ea8"), 2, 0, 0))
	mp_row.add_child(mp_bg)

	_mp_fill = ColorRect.new()
	_mp_fill.position = Vector2(2.0, 2.0)
	_mp_fill.size = Vector2(STATUS_BAR_W, 16.0)
	_mp_fill.color = PixelTheme.COL_MP_BLUE
	_mp_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mp_bg.add_child(_mp_fill)

	_mp_label = Label.new()
	_mp_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_mp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_mp_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	PixelTheme.style_label(_mp_label, 14, Color.WHITE, 2)
	_mp_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mp_bg.add_child(_mp_label)

	# Row 3: Stamina Bar (Green — authentic PS2 multi-jump bar!)
	var sta_row := HBoxContainer.new()
	sta_row.add_theme_constant_override("separation", 8)
	sta_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(sta_row)

	var sta_tag := Label.new()
	sta_tag.text = "体力"
	sta_tag.custom_minimum_size = Vector2(40.0, 0.0)
	PixelTheme.style_label(sta_tag, 15, PixelTheme.COL_STAMINA_GREEN, 3)
	sta_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sta_row.add_child(sta_tag)

	var sta_bg := Panel.new()
	sta_bg.custom_minimum_size = Vector2(STATUS_BAR_W + 4.0, 22.0)
	sta_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sta_bg.add_theme_stylebox_override("panel", PixelTheme.make_panel_style(PixelTheme.COL_STAMINA_BG, Color("#2c8248"), 2, 0, 0))
	sta_row.add_child(sta_bg)

	_sta_fill = ColorRect.new()
	_sta_fill.position = Vector2(2.0, 2.0)
	_sta_fill.size = Vector2(STATUS_BAR_W, 18.0)
	_sta_fill.color = PixelTheme.COL_STAMINA_GREEN
	_sta_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sta_bg.add_child(_sta_fill)

	_sta_pip_layer = Control.new()
	_sta_pip_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_sta_pip_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sta_bg.add_child(_sta_pip_layer)

	_sta_label = Label.new()
	_sta_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_sta_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sta_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	PixelTheme.style_label(_sta_label, 15, Color.WHITE, 2)
	_sta_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sta_bg.add_child(_sta_label)

	# Row 4: ATK, DEF, Coins & Survival Tokens
	var info_row := HBoxContainer.new()
	info_row.add_theme_constant_override("separation", 12)
	info_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(info_row)

	_stats_label = Label.new()
	_stats_label.text = "ATK:4  DEF:0"
	PixelTheme.style_label(_stats_label, 16, PixelTheme.COL_CYAN, 2)
	_stats_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info_row.add_child(_stats_label)

	_coins_label = Label.new()
	_coins_label.text = "币:20"
	PixelTheme.style_label(_coins_label, 16, PixelTheme.COL_GOLD, 2)
	_coins_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info_row.add_child(_coins_label)

	# Row 5: Active Pet Companion
	_pet_label = Label.new()
	_pet_label.text = ""
	_pet_label.visible = false
	PixelTheme.style_label(_pet_label, 15, Color("#ff99cc"), 2)
	_pet_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(_pet_label)


func _build_top_center_stack() -> void:
	var top_center := VBoxContainer.new()
	top_center.anchor_left = 0.5
	top_center.anchor_right = 0.5
	top_center.anchor_top = 0.0
	top_center.anchor_bottom = 0.0
	top_center.offset_left = -245.0
	top_center.offset_right = 245.0
	top_center.offset_top = 12.0
	top_center.offset_bottom = 260.0
	top_center.add_theme_constant_override("separation", 6)
	top_center.alignment = BoxContainer.ALIGNMENT_BEGIN
	top_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(top_center)

	# 24h Clock + Map Name pill
	var clock_wrap := HBoxContainer.new()
	clock_wrap.alignment = BoxContainer.ALIGNMENT_CENTER
	clock_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_center.add_child(clock_wrap)

	_clock_panel = PanelContainer.new()
	_clock_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_clock_panel.add_theme_stylebox_override("panel", PixelTheme.make_panel_style(Color(0.09, 0.08, 0.16, 0.88), PixelTheme.COL_GOLD, 2, 14, 5))
	clock_wrap.add_child(_clock_panel)

	_clock_label = Label.new()
	_clock_label.text = "☀ 10:00 白天 · 像素镇"
	_clock_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	PixelTheme.style_label(_clock_label, 18, PixelTheme.COL_GOLD, 3)
	_clock_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_clock_panel.add_child(_clock_label)

	# Mode banner (Arena / Survival)
	var mode_wrap := HBoxContainer.new()
	mode_wrap.alignment = BoxContainer.ALIGNMENT_CENTER
	mode_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_center.add_child(mode_wrap)

	_mode_panel = PanelContainer.new()
	_mode_panel.visible = false
	_mode_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mode_panel.add_theme_stylebox_override("panel", PixelTheme.make_panel_style(Color(0.12, 0.08, 0.18, 0.92), PixelTheme.COL_GOLD, 2, 14, 5))
	mode_wrap.add_child(_mode_panel)

	_mode_label = Label.new()
	_mode_label.text = ""
	_mode_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	PixelTheme.style_label(_mode_label, 18, PixelTheme.COL_GOLD, 3)
	_mode_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mode_panel.add_child(_mode_label)

	# Boss HP Bar
	_boss_panel = PanelContainer.new()
	_boss_panel.visible = false
	_boss_panel.custom_minimum_size = Vector2(BOSS_BAR_W + 24.0, 0.0)
	_boss_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_panel.add_theme_stylebox_override("panel", PixelTheme.make_panel_style(Color(0.14, 0.06, 0.16, 0.94), PixelTheme.COL_POISON, 3, 10, 6))
	top_center.add_child(_boss_panel)

	var b_vbox := VBoxContainer.new()
	b_vbox.add_theme_constant_override("separation", 4)
	b_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_panel.add_child(b_vbox)

	_boss_name_label = Label.new()
	_boss_name_label.text = "剧毒史莱姆王"
	_boss_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	PixelTheme.style_label(_boss_name_label, 20, Color("#f7b2ff"), 3)
	_boss_name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b_vbox.add_child(_boss_name_label)

	var bar_bg := Panel.new()
	bar_bg.custom_minimum_size = Vector2(BOSS_BAR_W + 4.0, 26.0)
	bar_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar_bg.add_theme_stylebox_override("panel", PixelTheme.make_panel_style(Color("#2a1026"), Color("#993884"), 2, 0, 0))
	b_vbox.add_child(bar_bg)

	_boss_hp_fill = ColorRect.new()
	_boss_hp_fill.position = Vector2(2.0, 2.0)
	_boss_hp_fill.size = Vector2(BOSS_BAR_W, 22.0)
	_boss_hp_fill.color = Color("#d93870")
	_boss_hp_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar_bg.add_child(_boss_hp_fill)

	_boss_hp_label = Label.new()
	_boss_hp_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_boss_hp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boss_hp_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	PixelTheme.style_label(_boss_hp_label, 17, Color.WHITE, 3)
	_boss_hp_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar_bg.add_child(_boss_hp_label)

	# Toast Notification Queue
	_toast_box = VBoxContainer.new()
	_toast_box.add_theme_constant_override("separation", 5)
	_toast_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_center.add_child(_toast_box)


func _build_top_right_actions() -> void:
	var is_mobile: bool = OS.has_feature("mobile") or OS.get_name() == "Android"
	var row := HBoxContainer.new()
	row.anchor_left = 1.0
	row.anchor_right = 1.0
	row.anchor_top = 0.0
	row.anchor_bottom = 0.0
	row.offset_left = -520.0
	row.offset_right = -14.0
	row.offset_top = 12.0
	row.offset_bottom = 58.0
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_theme_constant_override("separation", 5 if is_mobile else 6)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(row)

	var btn_hero := Button.new()
	btn_hero.text = "人物" if is_mobile else "人物(C)"
	btn_hero.custom_minimum_size = Vector2(62.0 if is_mobile else 80.0, 42.0)
	PixelTheme.style_button(btn_hero, PixelTheme.COL_CYAN, 16, Color("#1f455c"))
	btn_hero.pressed.connect(func() -> void:
		AudioManager.play_sfx("sfx_ui_click")
		hero_button_pressed.emit()
	)
	row.add_child(btn_hero)

	var btn_inv := Button.new()
	btn_inv.text = "背包" if is_mobile else "背包(I)"
	btn_inv.custom_minimum_size = Vector2(62.0 if is_mobile else 80.0, 42.0)
	PixelTheme.style_button(btn_inv, PixelTheme.COL_GOLD, 16, Color("#3a3352"))
	btn_inv.pressed.connect(func() -> void:
		AudioManager.play_sfx("sfx_ui_click")
		inventory_button_pressed.emit()
	)
	row.add_child(btn_inv)

	var btn_smelt := Button.new()
	btn_smelt.text = "炉宠" if is_mobile else "炉宠(P)"
	btn_smelt.custom_minimum_size = Vector2(62.0 if is_mobile else 80.0, 42.0)
	PixelTheme.style_button(btn_smelt, PixelTheme.COL_POISON, 16, Color("#3a284a"))
	btn_smelt.pressed.connect(func() -> void:
		AudioManager.play_sfx("sfx_ui_click")
		smelt_pet_button_pressed.emit()
	)
	row.add_child(btn_smelt)

	_btn_auto = Button.new()
	_btn_auto.text = "自动" if is_mobile else "自动(F)"
	_btn_auto.custom_minimum_size = Vector2(62.0 if is_mobile else 80.0, 42.0)
	PixelTheme.style_button(_btn_auto, PixelTheme.COL_BORDER_LIGHT, 15)
	_btn_auto.pressed.connect(func() -> void:
		AudioManager.play_sfx("sfx_ui_click")
		EventBus.set_auto_attack(not EventBus.auto_attack_enabled)
	)
	row.add_child(_btn_auto)

	_btn_bomb_or_world = Button.new()
	_btn_bomb_or_world.text = "选图" if is_mobile else "选图(M)"
	_btn_bomb_or_world.custom_minimum_size = Vector2(64.0 if is_mobile else 84.0, 42.0)
	PixelTheme.style_button(_btn_bomb_or_world, PixelTheme.COL_CYAN, 15, Color("#22485c"))
	_btn_bomb_or_world.pressed.connect(func() -> void:
		AudioManager.play_sfx("sfx_ui_click")
		if _current_map_id == "pixel_town":
			world_select_button_pressed.emit()
		else:
			EventBus.bomb_return_requested.emit()
	)
	row.add_child(_btn_bomb_or_world)

	var btn_menu := Button.new()
	btn_menu.text = "菜单"
	btn_menu.custom_minimum_size = Vector2(56.0 if is_mobile else 62.0, 42.0)
	PixelTheme.style_button(btn_menu, PixelTheme.COL_BORDER_LIGHT, 16)
	btn_menu.pressed.connect(func() -> void:
		AudioManager.play_sfx("sfx_ui_click")
		pause_button_pressed.emit()
	)
	row.add_child(btn_menu)

	_touch_toggle_btn = Button.new()
	_touch_toggle_btn.text = "触控"
	_touch_toggle_btn.visible = is_mobile
	_touch_toggle_btn.custom_minimum_size = Vector2(56.0, 42.0)
	PixelTheme.style_button(_touch_toggle_btn, PixelTheme.COL_BORDER_LIGHT, 15)
	_touch_toggle_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("sfx_ui_click")
		touch_toggle_pressed.emit()
	)
	row.add_child(_touch_toggle_btn)


func _build_bottom_hotbar() -> void:
	var bottom_wrap := VBoxContainer.new()
	bottom_wrap.anchor_left = 0.5
	bottom_wrap.anchor_right = 0.5
	bottom_wrap.anchor_top = 1.0
	bottom_wrap.anchor_bottom = 1.0
	bottom_wrap.offset_left = -360.0
	bottom_wrap.offset_right = 360.0
	bottom_wrap.offset_top = -134.0
	bottom_wrap.offset_bottom = -8.0
	bottom_wrap.add_theme_constant_override("separation", 4)
	bottom_wrap.alignment = BoxContainer.ALIGNMENT_END
	bottom_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bottom_wrap)

	_active_item_label = Label.new()
	_active_item_label.text = ""
	_active_item_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	PixelTheme.style_label(_active_item_label, 18, PixelTheme.COL_GOLD, 3)
	_active_item_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom_wrap.add_child(_active_item_label)

	var hb_center := HBoxContainer.new()
	hb_center.alignment = BoxContainer.ALIGNMENT_CENTER
	hb_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom_wrap.add_child(hb_center)

	var bottom_panel := PanelContainer.new()
	bottom_panel.add_theme_stylebox_override("panel", PixelTheme.make_panel_style(Color(0.09, 0.08, 0.16, 0.90), PixelTheme.COL_BORDER_LIGHT, 3, 8, 6))
	hb_center.add_child(bottom_panel)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 8)
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	bottom_panel.add_child(hbox)

	for i in range(InventoryManager.HOTBAR_SIZE):
		var slot_btn := Button.new()
		slot_btn.custom_minimum_size = Vector2(60.0, 60.0)
		slot_btn.focus_mode = Control.FOCUS_NONE
		slot_btn.pressed.connect(_on_hotbar_slot_clicked.bind(i))
		hbox.add_child(slot_btn)
		_hotbar_buttons.append(slot_btn)

		var icon_host := Control.new()
		icon_host.position = Vector2(8.0, 8.0)
		icon_host.size = Vector2(44.0, 44.0)
		icon_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot_btn.add_child(icon_host)
		_hotbar_icon_hosts.append(icon_host)

		var key_lbl := Label.new()
		key_lbl.text = str(i + 1)
		key_lbl.position = Vector2(5.0, 2.0)
		PixelTheme.style_label(key_lbl, 14, PixelTheme.COL_TEXT_MUTED, 2)
		key_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot_btn.add_child(key_lbl)

		var cnt_lbl := Label.new()
		cnt_lbl.position = Vector2(4.0, 36.0)
		cnt_lbl.size = Vector2(52.0, 22.0)
		cnt_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		PixelTheme.style_label(cnt_lbl, 16, Color.WHITE, 3)
		cnt_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot_btn.add_child(cnt_lbl)
		_hotbar_count_labels.append(cnt_lbl)

	if not OS.has_feature("mobile") and OS.get_name() != "Android":
		_pc_hint = Label.new()
		_pc_hint.text = "WASD移动 · 空格连跳 · S+空格下穿吊桥/平台 · 左键/J攻击 · E交互 · 滚轮/1-5切栏 · C人物 · I背包 · H回城"
		_pc_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		PixelTheme.style_label(_pc_hint, 14, Color("#cbd6f2"), 2)
		_pc_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bottom_wrap.add_child(_pc_hint)


func set_map_name(map_id: String) -> void:
	_current_map_id = map_id
	_refresh_clock_label()
	if is_instance_valid(_btn_bomb_or_world):
		var is_mobile: bool = OS.has_feature("mobile") or OS.get_name() == "Android"
		if map_id == "pixel_town":
			_btn_bomb_or_world.text = "选图" if is_mobile else "选图(M)"
			PixelTheme.style_button(_btn_bomb_or_world, PixelTheme.COL_CYAN, 15, Color("#204961"))
		else:
			_btn_bomb_or_world.text = "回城" if is_mobile else "回城(H)"
			PixelTheme.style_button(_btn_bomb_or_world, Color("#ff7b3b"), 15, Color("#5e2720"))


func set_touch_indicator(active: bool) -> void:
	if is_instance_valid(_pc_hint):
		_pc_hint.visible = not active
	if is_instance_valid(_touch_toggle_btn):
		PixelTheme.style_button(
			_touch_toggle_btn,
			PixelTheme.COL_GOLD if active else PixelTheme.COL_BORDER_LIGHT,
			15,
			Color("#3a3552") if active else PixelTheme.COL_BTN_NORMAL
		)


func hide_boss_bar() -> void:
	if is_instance_valid(_boss_panel):
		_boss_panel.visible = false


func hide_mode_banners() -> void:
	_active_mode_kind = ""
	if is_instance_valid(_mode_panel):
		_mode_panel.visible = false
	clear_toasts()


func clear_toasts() -> void:
	for t in _toasts:
		if is_instance_valid(t.get("node", null)):
			(t["node"] as Node).queue_free()
	_toasts.clear()


func push_toast(message: String, border_col: Color = PixelTheme.COL_GOLD) -> void:
	if message.is_empty() or not is_instance_valid(_toast_box):
		return
	while _toasts.size() >= MAX_TOASTS:
		var oldest: Dictionary = _toasts.pop_front()
		if is_instance_valid(oldest["node"]):
			oldest["node"].queue_free()

	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", PixelTheme.make_panel_style(Color(0.08, 0.07, 0.15, 0.92), border_col, 2, 14, 6))

	var lbl := Label.new()
	lbl.text = message
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	PixelTheme.style_label(lbl, 17, Color.WHITE, 3)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(lbl)

	_toast_box.add_child(p)
	_toasts.append({"node": p, "time_left": TOAST_DURATION})


func _refresh_all() -> void:
	_refresh_hero_hud()
	_update_hp_bar(_current_hp, _max_hp)
	_update_mp_bar(_current_mp, _max_mp)
	_update_stamina_bar(_current_sta, _max_sta)
	_refresh_inventory_hud()
	_refresh_pet_hud()
	_on_auto_attack_changed(EventBus.auto_attack_enabled)
	set_map_name(SaveManager.current_map)


func _refresh_hero_hud() -> void:
	var hdef: Dictionary = HeroManager.get_active_hero_def()
	if is_instance_valid(_hero_name_label):
		var hname: String = String(hdef.get("name", "西装男"))
		var tag: String = " · 毒免" if bool(hdef.get("poison_immune", false)) else ""
		_hero_name_label.text = "%s%s (%d/%d)" % [hname, tag, HeroManager.get_unlocked_count(), HeroManager.get_total_hero_count()]
	if is_instance_valid(_hero_portrait):
		var sheet: Texture2D = DataRegistry.load_texture(String(hdef.get("sprite_sheet", "")))
		if sheet != null:
			var atlas := AtlasTexture.new()
			atlas.atlas = sheet
			atlas.region = Rect2(0.0, 0.0, 32.0, 32.0)
			_hero_portrait.texture = atlas


func _on_hero_changed(_hero_id: String = "") -> void:
	_refresh_hero_hud()
	_refresh_inventory_hud()


func _refresh_clock_label() -> void:
	if not is_instance_valid(_clock_label):
		return
	var map_nm: String = PixelTheme.get_map_display_name(_current_map_id)
	var icon_str: String = "☀" if _clock_phase == "白天" else ("◐" if _clock_phase == "黄昏" else "☾")
	var col: Color = PixelTheme.COL_GOLD if _clock_phase == "白天" else (Color("#ff9f43") if _clock_phase == "黄昏" else Color("#9ecbff"))
	if _current_map_id == "darklands":
		icon_str = "☠"
		col = Color("#e099ff")
	elif _current_map_id == "arena":
		icon_str = "◆"
		col = Color("#ff7070")
	_clock_label.text = "%s %02d:00 %s · %s" % [icon_str, _clock_hour, _clock_phase, map_nm]
	PixelTheme.style_label(_clock_label, 18, col, 3)


func _refresh_pet_hud() -> void:
	if not is_instance_valid(_pet_label):
		return
	var pdef: Dictionary = PetManager.get_active_pet_def()
	if pdef.is_empty():
		_pet_label.visible = false
		_pet_label.text = ""
	else:
		_pet_label.visible = true
		_pet_label.text = "♥ 跟宠：%s" % String(pdef.get("name", ""))


func _update_hp_bar(cur: int, mx: int) -> void:
	_current_hp = clampi(cur, 0, maxi(1, mx))
	_max_hp = maxi(1, mx)
	var ratio: float = float(_current_hp) / float(_max_hp)
	if is_instance_valid(_hp_fill):
		_hp_fill.size.x = roundf(STATUS_BAR_W * ratio)
	if is_instance_valid(_hp_label):
		_hp_label.text = "%d / %d" % [_current_hp, _max_hp]


func _update_mp_bar(cur: int, mx: int) -> void:
	_current_mp = clampi(cur, 0, maxi(1, mx))
	_max_mp = maxi(1, mx)
	var ratio: float = float(_current_mp) / float(_max_mp)
	if is_instance_valid(_mp_fill):
		_mp_fill.size.x = roundf(STATUS_BAR_W * ratio)
	if is_instance_valid(_mp_label):
		_mp_label.text = "%d / %d" % [_current_mp, _max_mp]


func _update_stamina_bar(cur: float, mx: int) -> void:
	var prev_mx: int = _max_sta
	_max_sta = maxi(1, mx)
	_current_sta = clampf(cur, 0.0, float(_max_sta))
	var ratio: float = _current_sta / float(_max_sta)
	if is_instance_valid(_sta_fill):
		_sta_fill.size.x = roundf(STATUS_BAR_W * ratio)
		_sta_fill.color = PixelTheme.COL_STAMINA_GREEN if _current_sta >= 1.0 else Color("#b8d94b")
	if is_instance_valid(_sta_label):
		_sta_label.text = "连跳 %d / %d" % [int(floorf(_current_sta)), _max_sta]
	if is_instance_valid(_sta_pip_layer) and (_sta_pip_layer.get_child_count() == 0 or prev_mx != _max_sta):
		for c in _sta_pip_layer.get_children():
			c.queue_free()
		for p in range(1, _max_sta):
			var div := ColorRect.new()
			div.position = Vector2(2.0 + STATUS_BAR_W * (float(p) / float(_max_sta)), 2.0)
			div.size = Vector2(2.0, 16.0)
			div.color = Color(0.06, 0.14, 0.10, 0.65)
			div.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_sta_pip_layer.add_child(div)


func _refresh_inventory_hud() -> void:
	var active_def: Dictionary = InventoryManager.get_active_item_def()
	var weapon_atk: int = int(active_def.get("attack", 2))
	var total_atk: int = weapon_atk + InventoryManager.get_total_attack_bonus() + HeroManager.get_active_attack_bonus()
	var total_def: int = InventoryManager.get_total_defense() + HeroManager.get_active_defense_bonus()
	var crit_pct: int = int(roundf(clampf(HeroManager.get_crit_chance() + InventoryManager.get_total_crit_bonus() + float(active_def.get("crit_bonus", 0.0)), 0.05, 0.90) * 100.0))
	var tokens: int = InventoryManager.count_item("survival_token")

	if is_instance_valid(_stats_label):
		_stats_label.text = "ATK:%d DEF:%d 暴:%d%%" % [total_atk, total_def, crit_pct]
	if is_instance_valid(_coins_label):
		if tokens > 0:
			_coins_label.text = "币:%d 生存:%d" % [InventoryManager.coins, tokens]
		else:
			_coins_label.text = "币:%d" % InventoryManager.coins

	var active_idx: int = InventoryManager.active_hotbar_index
	for i in range(_hotbar_buttons.size()):
		var slot: Dictionary = InventoryManager.get_slot(i)
		var item_id: String = String(slot.get("item_id", ""))
		var count: int = int(slot.get("count", 0))
		PixelTheme.populate_item_icon(_hotbar_icon_hosts[i], item_id, 44)
		_hotbar_count_labels[i].text = str(count) if count > 1 else ""

		var is_selected: bool = (i == active_idx)
		var rarity: String = String(DataRegistry.get_item(item_id).get("rarity", "common")) if not item_id.is_empty() else "common"
		var rar_col: Color = PixelTheme.get_rarity_color(rarity) if rarity in ["rare", "epic", "legendary"] else PixelTheme.COL_BORDER
		var border_col: Color = PixelTheme.COL_GOLD if is_selected else rar_col
		var bg_col: Color = Color("#3a3556") if is_selected else PixelTheme.COL_BG_DARK
		var bw: int = 3 if is_selected else 2
		var sb := PixelTheme.make_panel_style(bg_col, border_col, bw, 0, 0)
		_hotbar_buttons[i].add_theme_stylebox_override("normal", sb)
		_hotbar_buttons[i].add_theme_stylebox_override("hover", PixelTheme.make_panel_style(bg_col.lightened(0.15), PixelTheme.COL_GOLD, bw, 0, 0))
		_hotbar_buttons[i].add_theme_stylebox_override("pressed", sb)

	var active_id: String = InventoryManager.get_active_item_id()
	if is_instance_valid(_active_item_label):
		if active_id.is_empty():
			_active_item_label.text = "[%d] 空手" % (active_idx + 1)
			PixelTheme.style_label(_active_item_label, 16, PixelTheme.COL_GOLD, 3)
		else:
			var nm: String = PixelTheme.get_item_display_name(active_id)
			var cat: String = String(active_def.get("category", ""))
			var rar: String = String(active_def.get("rarity", "common"))
			var lbl_col: Color = PixelTheme.get_rarity_color(rar) if rar in ["rare", "epic", "legendary"] else PixelTheme.COL_GOLD
			PixelTheme.style_label(_active_item_label, 16, lbl_col, 3)
			if cat == "weapon":
				var tags: Array[String] = ["ATK %d" % total_atk]
				if float(active_def.get("lifesteal_chance", 0.0)) > 0.0:
					tags.append("吸血")
				if int(active_def.get("poison_dps", 0)) > 0:
					tags.append("毒火")
				if float(active_def.get("reach_bonus", 0.0)) >= 8.0:
					tags.append("长距")
				elif float(active_def.get("knockback", 0.0)) >= 200.0:
					tags.append("强击退")
				_active_item_label.text = "[%d] %s (%s)" % [active_idx + 1, nm, " · ".join(tags)]
			elif cat == "tool":
				_active_item_label.text = "[%d] %s (采集力 %d)" % [active_idx + 1, nm, int(active_def.get("power", 6))]
			else:
				_active_item_label.text = "[%d] %s" % [active_idx + 1, nm]


func _on_hotbar_slot_clicked(idx: int) -> void:
	AudioManager.play_sfx("sfx_ui_click")
	InventoryManager.set_active_hotbar(idx)


func _on_hotbar_selection_changed(_slot_index: int) -> void:
	_refresh_inventory_hud()


func _on_player_hp_changed(cur: int, mx: int) -> void:
	_update_hp_bar(cur, mx)


func _on_player_mp_changed(cur: int, mx: int) -> void:
	_update_mp_bar(cur, mx)


func _on_player_stamina_changed(cur: float, mx: int) -> void:
	_update_stamina_bar(cur, mx)


func _on_player_damaged(_amount: int, cur: int, mx: int) -> void:
	_update_hp_bar(cur, mx)
	_damage_flash_alpha = 0.28


func _on_player_poison_changed(is_poisoned: bool) -> void:
	if is_instance_valid(_poison_badge):
		_poison_badge.visible = is_poisoned


func _on_pet_changed(_pet_id: String = "") -> void:
	_refresh_pet_hud()


func _on_time_of_day_changed(hour: int, phase_label: String) -> void:
	_clock_hour = hour
	_clock_phase = phase_label
	_refresh_clock_label()


func _on_auto_attack_changed(enabled: bool) -> void:
	if is_instance_valid(_btn_auto):
		var is_mobile: bool = OS.has_feature("mobile") or OS.get_name() == "Android"
		_btn_auto.text = "自动开" if enabled else ("自动" if is_mobile else "自动(F)")
		PixelTheme.style_button(
			_btn_auto,
			PixelTheme.COL_GOLD if enabled else PixelTheme.COL_BORDER_LIGHT,
			15,
			Color("#6e4c1a") if enabled else PixelTheme.COL_BTN_NORMAL
		)


func _on_arena_status_changed(wave: int, timer_sec: float, boss_spawned: bool, active: bool) -> void:
	if not is_instance_valid(_mode_panel):
		return
	if not active:
		if _active_mode_kind == "arena":
			hide_mode_banners()
		return
	_active_mode_kind = "arena"
	_mode_panel.visible = true
	var border_col: Color = PixelTheme.COL_DANGER if boss_spawned else PixelTheme.COL_GOLD
	_mode_panel.add_theme_stylebox_override("panel", PixelTheme.make_panel_style(Color(0.16, 0.06, 0.10, 0.92), border_col, 2, 14, 5))
	if boss_spawned:
		_mode_label.text = "◆ 烈焰魔王降临竞技场！"
		PixelTheme.style_label(_mode_label, 18, PixelTheme.COL_DANGER, 3)
	else:
		_mode_label.text = "★ 竞技场第 %d 波  |  魔王降临倒计时 %ds" % [wave, int(ceilf(timer_sec))]
		PixelTheme.style_label(_mode_label, 18, PixelTheme.COL_GOLD, 3)


func _on_survival_status_changed(is_night: bool, phase_timer_sec: float, nights_survived: int, active: bool) -> void:
	if not is_instance_valid(_mode_panel):
		return
	if not active:
		if _active_mode_kind == "survival":
			hide_mode_banners()
		return
	_active_mode_kind = "survival"
	_mode_panel.visible = true
	var secs: int = int(ceilf(phase_timer_sec))
	if is_night:
		_mode_panel.add_theme_stylebox_override("panel", PixelTheme.make_panel_style(Color(0.08, 0.09, 0.22, 0.92), Color("#7aa2f7"), 2, 14, 5))
		_mode_label.text = "☾ 夜晚怪潮 %ds  |  已度过 %d 夜" % [secs, nights_survived]
		PixelTheme.style_label(_mode_label, 18, Color("#a9c6ff"), 3)
	else:
		_mode_panel.add_theme_stylebox_override("panel", PixelTheme.make_panel_style(Color(0.10, 0.16, 0.10, 0.92), PixelTheme.COL_SUCCESS, 2, 14, 5))
		_mode_label.text = "☀ 白天筹备 %ds  |  已度过 %d 夜" % [secs, nights_survived]
		PixelTheme.style_label(_mode_label, 18, PixelTheme.COL_SUCCESS, 3)


func _on_boss_hp_changed(boss_name: String, cur: int, mx: int, visible_bar: bool) -> void:
	if not is_instance_valid(_boss_panel):
		return
	_boss_panel.visible = visible_bar and cur > 0
	if _boss_panel.visible:
		_boss_name_label.text = "▲ %s ▲" % boss_name
		var safe_mx: int = maxi(1, mx)
		var ratio: float = clampf(float(cur) / float(safe_mx), 0.0, 1.0)
		_boss_hp_fill.size.x = roundf(BOSS_BAR_W * ratio)
		_boss_hp_label.text = "%d / %d" % [maxi(0, cur), safe_mx]


func _on_toast_requested(message: String) -> void:
	push_toast(message, PixelTheme.COL_GOLD)


func _on_craft_attempted(success: bool, result_item_id: String, final_rate: float) -> void:
	var pct: int = int(roundf(final_rate * 100.0))
	var item_name: String = PixelTheme.get_item_display_name(result_item_id)
	if success:
		push_toast("★ 混合成功！获得【%s】(%d%%)" % [item_name, pct], PixelTheme.COL_SUCCESS)
	else:
		push_toast("× 混合失败！【%s】化作灰尘 (%d%%)" % [item_name, pct], PixelTheme.COL_DANGER)


func _on_quest_updated(quest_id: String, new_state: String) -> void:
	var q: Dictionary = DataRegistry.get_quest(quest_id)
	var title: String = String(q.get("title", quest_id))
	if new_state == "active":
		push_toast("已接取任务：%s" % title, PixelTheme.COL_GOLD)
	elif new_state == "completed":
		push_toast("★ 任务完成：%s！" % title, PixelTheme.COL_SUCCESS)


func _on_item_picked_up(item_id: String, amount: int) -> void:
	var nm: String = PixelTheme.get_item_display_name(item_id)
	push_toast("+%d %s" % [amount, nm], PixelTheme.COL_CYAN)
