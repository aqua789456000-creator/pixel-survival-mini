extends Control
## Main HUD for 480x270 pixel-art display: HP/DEF/Poison/Coins/Map/Pet, Boss Bar, Arena/Survival Status, Hotbar (1-5), Quick Buttons, Touch Toggle, Toast Queue.

const PixelTheme = preload("res://scripts/ui/PixelTheme.gd")

signal inventory_button_pressed()
signal smelt_pet_button_pressed()
signal pause_button_pressed()
signal touch_toggle_pressed()

const MAX_TOASTS: int = 2
const TOAST_DURATION: float = 2.0

var _hp_fill: ColorRect = null
var _hp_label: Label = null
var _def_label: Label = null
var _coins_label: Label = null
var _map_label: Label = null
var _pet_label: Label = null
var _poison_badge: PanelContainer = null

var _boss_panel: PanelContainer = null
var _boss_name_label: Label = null
var _boss_hp_fill: ColorRect = null
var _boss_hp_label: Label = null

var _mode_panel: PanelContainer = null
var _mode_label: Label = null
var _active_mode_kind: String = ""

var _hotbar_buttons: Array[Button] = []
var _hotbar_icon_hosts: Array[Control] = []
var _hotbar_count_labels: Array[Label] = []
var _active_item_label: Label = null
var _touch_toggle_btn: Button = null

var _toast_box: VBoxContainer = null
var _toasts: Array[Dictionary] = []

var _current_hp: int = 100
var _max_hp: int = 100


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_top_left_status()
	_build_boss_bar()
	_build_mode_banner()
	_build_touch_toggle()
	_build_toast_container()
	_build_bottom_hotbar()

	EventBus.player_hp_changed.connect(_on_player_hp_changed)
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
	EventBus.arena_status_changed.connect(_on_arena_status_changed)
	EventBus.survival_status_changed.connect(_on_survival_status_changed)

	_current_hp = SaveManager.player_hp if SaveManager.player_hp > 0 else 100
	_refresh_all()


func _exit_tree() -> void:
	if EventBus.player_hp_changed.is_connected(_on_player_hp_changed):
		EventBus.player_hp_changed.disconnect(_on_player_hp_changed)
	if EventBus.player_damaged.is_connected(_on_player_damaged):
		EventBus.player_damaged.disconnect(_on_player_damaged)
	if EventBus.player_poison_changed.is_connected(_on_player_poison_changed):
		EventBus.player_poison_changed.disconnect(_on_player_poison_changed)
	if EventBus.boss_hp_changed.is_connected(_on_boss_hp_changed):
		EventBus.boss_hp_changed.disconnect(_on_boss_hp_changed)
	if EventBus.inventory_changed.is_connected(_refresh_inventory_hud):
		EventBus.inventory_changed.disconnect(_refresh_inventory_hud)
	if EventBus.hotbar_selection_changed.is_connected(_on_hotbar_selection_changed):
		EventBus.hotbar_selection_changed.disconnect(_on_hotbar_selection_changed)
	if EventBus.game_loaded.is_connected(_refresh_all):
		EventBus.game_loaded.disconnect(_refresh_all)
	if EventBus.toast_requested.is_connected(_on_toast_requested):
		EventBus.toast_requested.disconnect(_on_toast_requested)
	if EventBus.craft_attempted.is_connected(_on_craft_attempted):
		EventBus.craft_attempted.disconnect(_on_craft_attempted)
	if EventBus.quest_updated.is_connected(_on_quest_updated):
		EventBus.quest_updated.disconnect(_on_quest_updated)
	if EventBus.item_picked_up.is_connected(_on_item_picked_up):
		EventBus.item_picked_up.disconnect(_on_item_picked_up)
	if EventBus.pet_changed.is_connected(_on_pet_changed):
		EventBus.pet_changed.disconnect(_on_pet_changed)
	if EventBus.egg_hatched.is_connected(_on_pet_changed):
		EventBus.egg_hatched.disconnect(_on_pet_changed)
	if EventBus.arena_status_changed.is_connected(_on_arena_status_changed):
		EventBus.arena_status_changed.disconnect(_on_arena_status_changed)
	if EventBus.survival_status_changed.is_connected(_on_survival_status_changed):
		EventBus.survival_status_changed.disconnect(_on_survival_status_changed)


func _process(delta: float) -> void:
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


func _build_top_left_status() -> void:
	var panel := PanelContainer.new()
	panel.position = Vector2(5.0, 4.0)
	panel.custom_minimum_size = Vector2(154.0, 40.0)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", PixelTheme.make_panel_style(Color(0.09, 0.08, 0.15, 0.88), PixelTheme.COL_BORDER, 1, 5, 3))
	add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 2)
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(vbox)

	# Row 1: HP bar + Poison badge (13px tall bar so font_size 8 sits centered cleanly)
	var hp_row := HBoxContainer.new()
	hp_row.add_theme_constant_override("separation", 4)
	hp_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(hp_row)

	var hp_tag := Label.new()
	hp_tag.text = "HP"
	PixelTheme.style_label(hp_tag, 8, PixelTheme.COL_HP_RED)
	hp_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hp_row.add_child(hp_tag)

	var bar_bg := Panel.new()
	bar_bg.custom_minimum_size = Vector2(92.0, 13.0)
	bar_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar_bg.add_theme_stylebox_override("panel", PixelTheme.make_panel_style(PixelTheme.COL_HP_BG, Color("#732638"), 1, 0, 0))
	hp_row.add_child(bar_bg)

	_hp_fill = ColorRect.new()
	_hp_fill.position = Vector2(1.0, 1.0)
	_hp_fill.size = Vector2(90.0, 11.0)
	_hp_fill.color = PixelTheme.COL_HP_RED
	_hp_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar_bg.add_child(_hp_fill)

	_hp_label = Label.new()
	_hp_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hp_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	PixelTheme.style_label(_hp_label, 8, PixelTheme.COL_TEXT)
	_hp_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar_bg.add_child(_hp_label)

	_poison_badge = PanelContainer.new()
	_poison_badge.visible = false
	_poison_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_poison_badge.add_theme_stylebox_override("panel", PixelTheme.make_panel_style(PixelTheme.COL_POISON, Color("#f2a6ff"), 1, 3, 0))
	var p_lbl := Label.new()
	p_lbl.text = "中毒"
	PixelTheme.style_label(p_lbl, 8, Color.WHITE)
	p_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_poison_badge.add_child(p_lbl)
	hp_row.add_child(_poison_badge)

	# Row 2: DEF, Coins, Map Name
	var info_row := HBoxContainer.new()
	info_row.add_theme_constant_override("separation", 6)
	info_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(info_row)

	_def_label = Label.new()
	_def_label.text = "DEF:0"
	PixelTheme.style_label(_def_label, 8, Color("#8ce0ff"))
	_def_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info_row.add_child(_def_label)

	_coins_label = Label.new()
	_coins_label.text = "币:20"
	PixelTheme.style_label(_coins_label, 8, PixelTheme.COL_GOLD)
	_coins_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info_row.add_child(_coins_label)

	_map_label = Label.new()
	_map_label.text = "像素镇"
	PixelTheme.style_label(_map_label, 8, PixelTheme.COL_SUCCESS)
	_map_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info_row.add_child(_map_label)

	# Row 3: Active Pet Companion badge
	_pet_label = Label.new()
	_pet_label.text = ""
	_pet_label.visible = false
	PixelTheme.style_label(_pet_label, 7, Color("#ff99cc"))
	_pet_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(_pet_label)


func _build_boss_bar() -> void:
	_boss_panel = PanelContainer.new()
	_boss_panel.visible = false
	_boss_panel.position = Vector2(166.0, 4.0)
	_boss_panel.custom_minimum_size = Vector2(158.0, 30.0)
	_boss_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_panel.add_theme_stylebox_override("panel", PixelTheme.make_panel_style(Color(0.14, 0.06, 0.16, 0.92), PixelTheme.COL_POISON, 2, 5, 2))
	add_child(_boss_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 2)
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_panel.add_child(vbox)

	_boss_name_label = Label.new()
	_boss_name_label.text = "剧毒史莱姆王"
	_boss_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	PixelTheme.style_label(_boss_name_label, 8, Color("#f2a6ff"))
	_boss_name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(_boss_name_label)

	var bar_bg := Panel.new()
	bar_bg.custom_minimum_size = Vector2(146.0, 13.0)
	bar_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar_bg.add_theme_stylebox_override("panel", PixelTheme.make_panel_style(Color("#2a1026"), Color("#803070"), 1, 0, 0))
	vbox.add_child(bar_bg)

	_boss_hp_fill = ColorRect.new()
	_boss_hp_fill.position = Vector2(1.0, 1.0)
	_boss_hp_fill.size = Vector2(144.0, 11.0)
	_boss_hp_fill.color = Color("#c83771")
	_boss_hp_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar_bg.add_child(_boss_hp_fill)

	_boss_hp_label = Label.new()
	_boss_hp_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_boss_hp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boss_hp_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	PixelTheme.style_label(_boss_hp_label, 8, Color.WHITE)
	_boss_hp_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar_bg.add_child(_boss_hp_label)


func _build_mode_banner() -> void:
	_mode_panel = PanelContainer.new()
	_mode_panel.visible = false
	_mode_panel.position = Vector2(330.0, 4.0)
	_mode_panel.custom_minimum_size = Vector2(110.0, 22.0)
	_mode_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mode_panel.add_theme_stylebox_override("panel", PixelTheme.make_panel_style(Color(0.10, 0.08, 0.16, 0.90), PixelTheme.COL_GOLD, 1, 4, 2))
	add_child(_mode_panel)

	_mode_label = Label.new()
	_mode_label.text = ""
	_mode_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_mode_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	PixelTheme.style_label(_mode_label, 7, PixelTheme.COL_GOLD)
	_mode_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mode_panel.add_child(_mode_label)


func _build_touch_toggle() -> void:
	_touch_toggle_btn = Button.new()
	_touch_toggle_btn.text = "触控"
	_touch_toggle_btn.position = Vector2(444.0, 4.0)
	_touch_toggle_btn.custom_minimum_size = Vector2(31.0, 20.0)
	PixelTheme.style_button(_touch_toggle_btn, PixelTheme.COL_BORDER_LIGHT, 7)
	_touch_toggle_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("sfx_ui_click")
		touch_toggle_pressed.emit()
	)
	add_child(_touch_toggle_btn)


func _build_toast_container() -> void:
	# Positioned cleanly to the right of top-left status box (x=166..376) so it never overlaps HP/Pet rows
	_toast_box = VBoxContainer.new()
	_toast_box.position = Vector2(166.0, 36.0)
	_toast_box.custom_minimum_size = Vector2(204.0, 10.0)
	_toast_box.add_theme_constant_override("separation", 2)
	_toast_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_toast_box)


func _build_bottom_hotbar() -> void:
	# Active item name strip just above the hotbar
	_active_item_label = Label.new()
	_active_item_label.position = Vector2(140.0, 226.0)
	_active_item_label.size = Vector2(200.0, 12.0)
	_active_item_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	PixelTheme.style_label(_active_item_label, 8, PixelTheme.COL_GOLD)
	_active_item_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_active_item_label)

	# Compact bottom bar centered at x=109..371 (262px wide) so Left/Right touch thumb pads never overlap!
	var bottom_panel := PanelContainer.new()
	bottom_panel.position = Vector2(109.0, 239.0)
	bottom_panel.custom_minimum_size = Vector2(262.0, 27.0)
	bottom_panel.add_theme_stylebox_override("panel", PixelTheme.make_panel_style(Color(0.09, 0.08, 0.15, 0.90), PixelTheme.COL_BORDER, 1, 3, 2))
	add_child(bottom_panel)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 2)
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	bottom_panel.add_child(hbox)

	# 5 Hotbar slots (0..4)
	for i in range(InventoryManager.HOTBAR_SIZE):
		var slot_btn := Button.new()
		slot_btn.custom_minimum_size = Vector2(22.0, 22.0)
		slot_btn.focus_mode = Control.FOCUS_NONE
		slot_btn.pressed.connect(_on_hotbar_slot_clicked.bind(i))
		hbox.add_child(slot_btn)
		_hotbar_buttons.append(slot_btn)

		var icon_host := Control.new()
		icon_host.position = Vector2(3.0, 3.0)
		icon_host.size = Vector2(16.0, 16.0)
		icon_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot_btn.add_child(icon_host)
		_hotbar_icon_hosts.append(icon_host)

		var key_lbl := Label.new()
		key_lbl.text = str(i + 1)
		key_lbl.position = Vector2(1.0, -1.0)
		PixelTheme.style_label(key_lbl, 6, PixelTheme.COL_TEXT_MUTED)
		key_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot_btn.add_child(key_lbl)

		var cnt_lbl := Label.new()
		cnt_lbl.position = Vector2(0.0, 11.0)
		cnt_lbl.size = Vector2(20.0, 10.0)
		cnt_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		PixelTheme.style_label(cnt_lbl, 6, PixelTheme.COL_TEXT)
		cnt_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot_btn.add_child(cnt_lbl)
		_hotbar_count_labels.append(cnt_lbl)

	var sep := Control.new()
	sep.custom_minimum_size = Vector2(2.0, 1.0)
	hbox.add_child(sep)

	# Compact quick buttons fitting cleanly between left/right mobile thumb pads
	var btn_inv := Button.new()
	btn_inv.text = "背包"
	btn_inv.custom_minimum_size = Vector2(32.0, 21.0)
	PixelTheme.style_button(btn_inv, PixelTheme.COL_GOLD, 7)
	btn_inv.pressed.connect(func() -> void:
		AudioManager.play_sfx("sfx_ui_click")
		inventory_button_pressed.emit()
	)
	hbox.add_child(btn_inv)

	var btn_smelt := Button.new()
	btn_smelt.text = "炉/宠"
	btn_smelt.custom_minimum_size = Vector2(36.0, 21.0)
	PixelTheme.style_button(btn_smelt, PixelTheme.COL_POISON, 7)
	btn_smelt.pressed.connect(func() -> void:
		AudioManager.play_sfx("sfx_ui_click")
		smelt_pet_button_pressed.emit()
	)
	hbox.add_child(btn_smelt)

	var btn_town := Button.new()
	btn_town.text = "回城"
	btn_town.custom_minimum_size = Vector2(32.0, 21.0)
	PixelTheme.style_button(btn_town, PixelTheme.COL_SUCCESS, 7)
	btn_town.pressed.connect(func() -> void:
		AudioManager.play_sfx("sfx_ui_click")
		EventBus.scene_change_requested.emit("pixel_town")
	)
	hbox.add_child(btn_town)

	var btn_menu := Button.new()
	btn_menu.text = "菜单"
	btn_menu.custom_minimum_size = Vector2(32.0, 21.0)
	PixelTheme.style_button(btn_menu, PixelTheme.COL_BORDER_LIGHT, 7)
	btn_menu.pressed.connect(func() -> void:
		AudioManager.play_sfx("sfx_ui_click")
		pause_button_pressed.emit()
	)
	hbox.add_child(btn_menu)


func set_map_name(map_id: String) -> void:
	if is_instance_valid(_map_label):
		_map_label.text = PixelTheme.get_map_display_name(map_id)


func set_touch_indicator(active: bool) -> void:
	if is_instance_valid(_touch_toggle_btn):
		PixelTheme.style_button(
			_touch_toggle_btn,
			PixelTheme.COL_GOLD if active else PixelTheme.COL_BORDER_LIGHT,
			7,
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
	p.add_theme_stylebox_override("panel", PixelTheme.make_panel_style(Color(0.08, 0.07, 0.14, 0.90), border_col, 1, 5, 2))

	var lbl := Label.new()
	lbl.text = message
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	PixelTheme.style_label(lbl, 7, Color.WHITE)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(lbl)

	_toast_box.add_child(p)
	_toasts.append({"node": p, "time_left": TOAST_DURATION})


func _refresh_all() -> void:
	_update_hp_bar(_current_hp, _max_hp)
	_refresh_inventory_hud()
	_refresh_pet_hud()
	set_map_name(SaveManager.current_map)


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
		_hp_fill.size.x = roundf(90.0 * ratio)
	if is_instance_valid(_hp_label):
		_hp_label.text = "%d/%d" % [_current_hp, _max_hp]


func _refresh_inventory_hud() -> void:
	if is_instance_valid(_def_label):
		_def_label.text = "DEF:%d" % InventoryManager.get_total_defense()
	if is_instance_valid(_coins_label):
		_coins_label.text = "币:%d" % InventoryManager.coins

	var active_idx: int = InventoryManager.active_hotbar_index
	for i in range(_hotbar_buttons.size()):
		var slot: Dictionary = InventoryManager.get_slot(i)
		var item_id: String = String(slot.get("item_id", ""))
		var count: int = int(slot.get("count", 0))
		PixelTheme.populate_item_icon(_hotbar_icon_hosts[i], item_id, 16)
		_hotbar_count_labels[i].text = str(count) if count > 1 else ""

		var is_selected: bool = (i == active_idx)
		var border_col: Color = PixelTheme.COL_GOLD if is_selected else PixelTheme.COL_BORDER
		var bg_col: Color = Color("#3a3552") if is_selected else PixelTheme.COL_BG_DARK
		var bw: int = 2 if is_selected else 1
		var sb := PixelTheme.make_panel_style(bg_col, border_col, bw, 0, 0)
		_hotbar_buttons[i].add_theme_stylebox_override("normal", sb)
		_hotbar_buttons[i].add_theme_stylebox_override("hover", PixelTheme.make_panel_style(bg_col.lightened(0.15), PixelTheme.COL_GOLD, bw, 0, 0))
		_hotbar_buttons[i].add_theme_stylebox_override("pressed", sb)

	var active_id: String = InventoryManager.get_active_item_id()
	if is_instance_valid(_active_item_label):
		if active_id.is_empty():
			_active_item_label.text = ""
		else:
			_active_item_label.text = "[%d] %s" % [active_idx + 1, PixelTheme.get_item_display_name(active_id)]


func _on_hotbar_slot_clicked(idx: int) -> void:
	AudioManager.play_sfx("sfx_ui_click")
	InventoryManager.set_active_hotbar(idx)


func _on_hotbar_selection_changed(_slot_index: int) -> void:
	_refresh_inventory_hud()


func _on_player_hp_changed(cur: int, mx: int) -> void:
	_update_hp_bar(cur, mx)


func _on_player_damaged(_amount: int, cur: int, mx: int) -> void:
	_update_hp_bar(cur, mx)


func _on_player_poison_changed(is_poisoned: bool) -> void:
	if is_instance_valid(_poison_badge):
		_poison_badge.visible = is_poisoned


func _on_pet_changed(_pet_id: String = "") -> void:
	_refresh_pet_hud()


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
	_mode_panel.add_theme_stylebox_override("panel", PixelTheme.make_panel_style(Color(0.16, 0.06, 0.10, 0.92), border_col, 1, 4, 2))
	if boss_spawned:
		_mode_label.text = "◆ 烈焰魔王降临"
		PixelTheme.style_label(_mode_label, 7, PixelTheme.COL_DANGER)
	else:
		_mode_label.text = "★ 第%d波 | %ds" % [wave, int(ceilf(timer_sec))]
		PixelTheme.style_label(_mode_label, 7, PixelTheme.COL_GOLD)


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
		_mode_panel.add_theme_stylebox_override("panel", PixelTheme.make_panel_style(Color(0.08, 0.09, 0.22, 0.92), Color("#7aa2f7"), 1, 4, 2))
		_mode_label.text = "● 怪潮%ds | %d夜" % [secs, nights_survived]
		PixelTheme.style_label(_mode_label, 7, Color("#a9c6ff"))
	else:
		_mode_panel.add_theme_stylebox_override("panel", PixelTheme.make_panel_style(Color(0.12, 0.14, 0.10, 0.90), PixelTheme.COL_SUCCESS, 1, 4, 2))
		_mode_label.text = "★ 白天%ds | %d夜" % [secs, nights_survived]
		PixelTheme.style_label(_mode_label, 7, PixelTheme.COL_SUCCESS)


func _on_boss_hp_changed(boss_name: String, cur: int, mx: int, visible_bar: bool) -> void:
	if not is_instance_valid(_boss_panel):
		return
	_boss_panel.visible = visible_bar and cur > 0
	if _boss_panel.visible:
		_boss_name_label.text = boss_name
		var safe_mx: int = maxi(1, mx)
		var ratio: float = clampf(float(cur) / float(safe_mx), 0.0, 1.0)
		_boss_hp_fill.size.x = roundf(144.0 * ratio)
		_boss_hp_label.text = "%d / %d" % [maxi(0, cur), safe_mx]


func _on_toast_requested(message: String) -> void:
	push_toast(message, PixelTheme.COL_GOLD)


func _on_craft_attempted(success: bool, result_item_id: String, final_rate: float) -> void:
	var pct: int = int(roundf(final_rate * 100.0))
	var item_name: String = PixelTheme.get_item_display_name(result_item_id)
	if success:
		push_toast("★ 混合成功！获得【%s】(%d%%)" % [item_name, pct], PixelTheme.COL_SUCCESS)
	else:
		push_toast("× 混合失败！【%s】爆掉了 (%d%%)" % [item_name, pct], PixelTheme.COL_DANGER)


func _on_quest_updated(quest_id: String, new_state: String) -> void:
	var q: Dictionary = DataRegistry.get_quest(quest_id)
	var title: String = String(q.get("title", quest_id))
	if new_state == "active":
		push_toast("已接取任务：%s" % title, PixelTheme.COL_GOLD)
	elif new_state == "completed":
		push_toast("★ 任务完成：%s！" % title, PixelTheme.COL_SUCCESS)


func _on_item_picked_up(item_id: String, amount: int) -> void:
	var nm: String = PixelTheme.get_item_display_name(item_id)
	push_toast("+%d %s" % [amount, nm], Color("#8ce0ff"))
