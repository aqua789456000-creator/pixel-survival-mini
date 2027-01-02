extends Control
## Authentic Pixel Survival Game 2 Inventory (5 Hotbar + 24 Bag + 4 Visible Gear Slots: Helmet/Armor/Shield/Ring)
## + Probabilistic 2-Slot Combination Bench & Combo Book I — redesigned for crystal-clear 1280x720+ HD!

const PixelTheme = preload("res://scripts/ui/PixelTheme.gd")

signal modal_opened()
signal modal_closed()

const EQUIP_SLOTS: Array = [
	{"key": "helmet", "tag": "头盔"},
	{"key": "body", "tag": "护甲"},
	{"key": "shield", "tag": "盾牌"},
	{"key": "ring", "tag": "戒指"}
]

var _coins_label: Label = null
var _equip_summary_label: Label = null
var _slot_buttons: Array[Button] = []
var _slot_icon_hosts: Array[Control] = []
var _slot_count_labels: Array[Label] = []

var _equip_buttons: Dictionary = {}
var _equip_icon_hosts: Dictionary = {}

var _detail_name_lbl: Label = null
var _detail_desc_lbl: Label = null
var _btn_put_a: Button = null
var _btn_put_b: Button = null
var _btn_swap: Button = null
var _btn_equip: Button = null
var _btn_use: Button = null

var _tab_bench_btn: Button = null
var _tab_book_btn: Button = null
var _bench_view: VBoxContainer = null
var _book_view: VBoxContainer = null

var _craft_slot_a_btn: Button = null
var _craft_slot_a_icon: Control = null
var _craft_slot_a_lbl: Label = null
var _craft_slot_b_btn: Button = null
var _craft_slot_b_icon: Control = null
var _craft_slot_b_lbl: Label = null
var _preview_icon_host: Control = null
var _preview_qmark: Label = null
var _preview_title: Label = null
var _preview_rate: Label = null
var _preview_req: Label = null

var _chk_scroll: CheckBox = null
var _chk_book: CheckBox = null
var _btn_craft: Button = null
var _result_banner: Label = null

var _book_locked_lbl: Label = null
var _book_scroll: ScrollContainer = null
var _book_list: VBoxContainer = null

var _selected_slot: int = -1
var _swap_mode: bool = false
var _slot_a_id: String = ""
var _slot_b_id: String = ""
var _use_scroll: bool = false
var _use_book: bool = false
var _book_tab_active: bool = false


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	visible = false
	_build_ui()
	EventBus.inventory_changed.connect(_on_inventory_changed)
	EventBus.game_loaded.connect(_on_inventory_changed)


func _exit_tree() -> void:
	if EventBus.inventory_changed.is_connected(_on_inventory_changed):
		EventBus.inventory_changed.disconnect(_on_inventory_changed)
	if EventBus.game_loaded.is_connected(_on_inventory_changed):
		EventBus.game_loaded.disconnect(_on_inventory_changed)


func open_modal(open_book_tab: bool = false) -> void:
	visible = true
	get_tree().set_meta("modal_open", true)
	_swap_mode = false
	_result_banner.text = ""
	_set_right_tab(open_book_tab)
	_refresh_all()
	modal_opened.emit()


func close_modal() -> void:
	if not visible:
		return
	visible = false
	_swap_mode = false
	get_tree().set_meta("modal_open", false)
	modal_closed.emit()


func is_open() -> bool:
	return visible


func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.0, 0.0, 0.0, 0.65)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var frame := PanelContainer.new()
	frame.custom_minimum_size = Vector2(1160.0, 650.0)
	frame.add_theme_stylebox_override("panel", PixelTheme.make_panel_style(PixelTheme.COL_BG_DARK, PixelTheme.COL_BORDER_LIGHT, 3, 16, 12))
	center.add_child(frame)

	var root_vbox := VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 10)
	frame.add_child(root_vbox)

	# Header
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 14)
	root_vbox.add_child(header)

	var title := Label.new()
	title.text = "★ 背包 · 四格装备 & 双格概率混合台 ★"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	PixelTheme.style_label(title, 22, PixelTheme.COL_GOLD, 3)
	header.add_child(title)

	_coins_label = Label.new()
	_coins_label.text = "像素币: 20"
	PixelTheme.style_label(_coins_label, 19, PixelTheme.COL_GOLD, 3)
	header.add_child(_coins_label)

	var close_btn := Button.new()
	close_btn.text = "  X  "
	close_btn.custom_minimum_size = Vector2(52.0, 38.0)
	PixelTheme.style_button(close_btn, PixelTheme.COL_DANGER, 18, Color("#5a2433"))
	close_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("sfx_ui_click")
		close_modal()
	)
	header.add_child(close_btn)

	# Main 2-column body
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 14)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_vbox.add_child(body)

	_build_left_inventory(body)
	_build_right_crafting(body)


func _build_left_inventory(parent: HBoxContainer) -> void:
	var left_panel := PanelContainer.new()
	left_panel.custom_minimum_size = Vector2(552.0, 566.0)
	left_panel.add_theme_stylebox_override("panel", PixelTheme.make_panel_style(PixelTheme.COL_BG_PANEL, PixelTheme.COL_BORDER, 2, 12, 10))
	parent.add_child(left_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	left_panel.add_child(vbox)

	# Row 1: 4 Authentic Equipment Slots (Helmet, Armor, Shield, Ring) + Live Stats
	var eq_hdr := HBoxContainer.new()
	eq_hdr.add_theme_constant_override("separation", 10)
	vbox.add_child(eq_hdr)

	var eq_lbl := Label.new()
	eq_lbl.text = "穿戴装备 (点槽卸下)"
	PixelTheme.style_label(eq_lbl, 16, PixelTheme.COL_CYAN, 2)
	eq_hdr.add_child(eq_lbl)

	_equip_summary_label = Label.new()
	_equip_summary_label.text = "DEF:0  +ATK:0  +HP:0"
	_equip_summary_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_equip_summary_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	PixelTheme.style_label(_equip_summary_label, 15, PixelTheme.COL_SUCCESS, 2)
	eq_hdr.add_child(_equip_summary_label)

	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 10)
	vbox.add_child(top_row)

	# 5 Hotbar slots on left, 4 Gear slots on right
	var hb_col := VBoxContainer.new()
	hb_col.add_theme_constant_override("separation", 4)
	top_row.add_child(hb_col)

	var hb_lbl := Label.new()
	hb_lbl.text = "快捷栏 (1-5)"
	PixelTheme.style_label(hb_lbl, 14, PixelTheme.COL_TEXT_MUTED, 2)
	hb_col.add_child(hb_lbl)

	var hb_slots := HBoxContainer.new()
	hb_slots.add_theme_constant_override("separation", 5)
	hb_col.add_child(hb_slots)
	for i in range(InventoryManager.HOTBAR_SIZE):
		hb_slots.add_child(_create_inv_slot_button(i, str(i + 1)))

	var eq_col := VBoxContainer.new()
	eq_col.add_theme_constant_override("separation", 4)
	eq_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.add_child(eq_col)

	var eq_sub := Label.new()
	eq_sub.text = "头盔 / 护甲 / 盾牌 / 戒指"
	PixelTheme.style_label(eq_sub, 14, PixelTheme.COL_CYAN, 2)
	eq_col.add_child(eq_sub)

	var eq_slots_row := HBoxContainer.new()
	eq_slots_row.add_theme_constant_override("separation", 5)
	eq_col.add_child(eq_slots_row)

	for eq in EQUIP_SLOTS:
		var slot_key: String = String(eq["key"])
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(54.0, 54.0)
		btn.focus_mode = Control.FOCUS_NONE
		btn.pressed.connect(_on_equip_slot_clicked.bind(slot_key))
		eq_slots_row.add_child(btn)
		_equip_buttons[slot_key] = btn

		var host := Control.new()
		host.position = Vector2(10.0, 14.0)
		host.size = Vector2(34.0, 34.0)
		host.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(host)
		_equip_icon_hosts[slot_key] = host

		var tag_lbl := Label.new()
		tag_lbl.text = String(eq["tag"])
		tag_lbl.position = Vector2(4.0, 0.0)
		PixelTheme.style_label(tag_lbl, 11, PixelTheme.COL_CYAN, 2)
		tag_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(tag_lbl)

	# Backpack 24 slots (8 x 3 for roomy 1280x720 fit!)
	var bag_lbl := Label.new()
	bag_lbl.text = "背包 (24格) — 点击任意物品选中，再点下方按钮操作"
	PixelTheme.style_label(bag_lbl, 15, PixelTheme.COL_TEXT_MUTED, 2)
	vbox.add_child(bag_lbl)

	var grid := GridContainer.new()
	grid.columns = 8
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	vbox.add_child(grid)

	for idx in range(InventoryManager.HOTBAR_SIZE, InventoryManager.TOTAL_SLOTS):
		grid.add_child(_create_inv_slot_button(idx, ""))

	# Selected Item Details & Quick Actions
	var detail_box := PanelContainer.new()
	detail_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail_box.add_theme_stylebox_override("panel", PixelTheme.make_panel_style(PixelTheme.COL_BG_DARK, PixelTheme.COL_BORDER, 2, 10, 8))
	vbox.add_child(detail_box)

	var dvbox := VBoxContainer.new()
	dvbox.add_theme_constant_override("separation", 6)
	detail_box.add_child(dvbox)

	_detail_name_lbl = Label.new()
	_detail_name_lbl.text = "未选中物品"
	PixelTheme.style_label(_detail_name_lbl, 18, PixelTheme.COL_GOLD, 2)
	dvbox.add_child(_detail_name_lbl)

	_detail_desc_lbl = Label.new()
	_detail_desc_lbl.text = "点击任意格子查看详细属性，可填入右侧混合槽、穿戴装备或换位。"
	_detail_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_desc_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	PixelTheme.style_label(_detail_desc_lbl, 15, PixelTheme.COL_TEXT_MUTED, 0)
	dvbox.add_child(_detail_desc_lbl)

	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 8)
	dvbox.add_child(actions)

	_btn_put_a = Button.new()
	_btn_put_a.text = "入槽 I"
	_btn_put_a.custom_minimum_size = Vector2(82.0, 38.0)
	PixelTheme.style_button(_btn_put_a, PixelTheme.COL_GOLD, 16)
	_btn_put_a.pressed.connect(_on_put_slot_a)
	actions.add_child(_btn_put_a)

	_btn_put_b = Button.new()
	_btn_put_b.text = "入槽 II"
	_btn_put_b.custom_minimum_size = Vector2(86.0, 38.0)
	PixelTheme.style_button(_btn_put_b, PixelTheme.COL_GOLD, 16)
	_btn_put_b.pressed.connect(_on_put_slot_b)
	actions.add_child(_btn_put_b)

	_btn_swap = Button.new()
	_btn_swap.text = "换位"
	_btn_swap.custom_minimum_size = Vector2(74.0, 38.0)
	PixelTheme.style_button(_btn_swap, PixelTheme.COL_BORDER_LIGHT, 16)
	_btn_swap.pressed.connect(_on_toggle_swap_mode)
	actions.add_child(_btn_swap)

	_btn_equip = Button.new()
	_btn_equip.text = "穿戴装备"
	_btn_equip.custom_minimum_size = Vector2(102.0, 38.0)
	PixelTheme.style_button(_btn_equip, PixelTheme.COL_CYAN, 16, Color("#244b66"))
	_btn_equip.pressed.connect(_on_equip_selected)
	actions.add_child(_btn_equip)

	_btn_use = Button.new()
	_btn_use.text = "使用"
	_btn_use.custom_minimum_size = Vector2(80.0, 38.0)
	PixelTheme.style_button(_btn_use, PixelTheme.COL_SUCCESS, 16, Color("#275e3d"))
	_btn_use.pressed.connect(_on_use_selected)
	actions.add_child(_btn_use)


func _create_inv_slot_button(slot_idx: int, corner_tag: String) -> Button:
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(54.0, 54.0)
	btn.focus_mode = Control.FOCUS_NONE
	btn.pressed.connect(_on_inv_slot_clicked.bind(slot_idx))
	_slot_buttons.append(btn)

	var host := Control.new()
	host.position = Vector2(8.0, 8.0)
	host.size = Vector2(38.0, 38.0)
	host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(host)
	_slot_icon_hosts.append(host)

	if not corner_tag.is_empty():
		var t_lbl := Label.new()
		t_lbl.text = corner_tag
		t_lbl.position = Vector2(4.0, 1.0)
		PixelTheme.style_label(t_lbl, 13, PixelTheme.COL_TEXT_MUTED, 2)
		t_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(t_lbl)

	var c_lbl := Label.new()
	c_lbl.position = Vector2(2.0, 33.0)
	c_lbl.size = Vector2(48.0, 20.0)
	c_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	PixelTheme.style_label(c_lbl, 15, Color.WHITE, 3)
	c_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(c_lbl)
	_slot_count_labels.append(c_lbl)

	return btn


func _build_right_crafting(parent: HBoxContainer) -> void:
	var right_panel := PanelContainer.new()
	right_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_panel.custom_minimum_size = Vector2(548.0, 566.0)
	right_panel.add_theme_stylebox_override("panel", PixelTheme.make_panel_style(PixelTheme.COL_BG_PANEL, PixelTheme.COL_BORDER, 2, 14, 10))
	parent.add_child(right_panel)

	var rvbox := VBoxContainer.new()
	rvbox.add_theme_constant_override("separation", 10)
	right_panel.add_child(rvbox)

	# Tabs
	var tab_row := HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 8)
	rvbox.add_child(tab_row)

	_tab_bench_btn = Button.new()
	_tab_bench_btn.text = "◆ 双格概率混合台"
	_tab_bench_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tab_bench_btn.custom_minimum_size = Vector2(0.0, 42.0)
	PixelTheme.style_button(_tab_bench_btn, PixelTheme.COL_GOLD, 18)
	_tab_bench_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("sfx_ui_click")
		_set_right_tab(false)
	)
	tab_row.add_child(_tab_bench_btn)

	_tab_book_btn = Button.new()
	_tab_book_btn.text = "◆ 合成秘籍 I (+50%)"
	_tab_book_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tab_book_btn.custom_minimum_size = Vector2(0.0, 42.0)
	PixelTheme.style_button(_tab_book_btn, PixelTheme.COL_POISON, 18)
	_tab_book_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("sfx_ui_click")
		_set_right_tab(true)
	)
	tab_row.add_child(_tab_book_btn)

	# Bench View
	_bench_view = VBoxContainer.new()
	_bench_view.add_theme_constant_override("separation", 10)
	_bench_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rvbox.add_child(_bench_view)

	var slots_row := HBoxContainer.new()
	slots_row.alignment = BoxContainer.ALIGNMENT_CENTER
	slots_row.add_theme_constant_override("separation", 16)
	_bench_view.add_child(slots_row)

	# Craft Slot I
	var col_a := VBoxContainer.new()
	col_a.alignment = BoxContainer.ALIGNMENT_CENTER
	col_a.add_theme_constant_override("separation", 4)
	slots_row.add_child(col_a)

	_craft_slot_a_btn = Button.new()
	_craft_slot_a_btn.custom_minimum_size = Vector2(78.0, 78.0)
	PixelTheme.style_button(_craft_slot_a_btn, PixelTheme.COL_GOLD, 16, PixelTheme.COL_BG_DARK)
	_craft_slot_a_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("sfx_ui_click")
		_slot_a_id = ""
		_refresh_crafting_preview()
	)
	col_a.add_child(_craft_slot_a_btn)

	_craft_slot_a_icon = Control.new()
	_craft_slot_a_icon.position = Vector2(13.0, 13.0)
	_craft_slot_a_icon.size = Vector2(52.0, 52.0)
	_craft_slot_a_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_craft_slot_a_btn.add_child(_craft_slot_a_icon)

	_craft_slot_a_lbl = Label.new()
	_craft_slot_a_lbl.text = "槽 I (点清空)"
	_craft_slot_a_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	PixelTheme.style_label(_craft_slot_a_lbl, 15, PixelTheme.COL_TEXT_MUTED, 2)
	col_a.add_child(_craft_slot_a_lbl)

	var plus_lbl := Label.new()
	plus_lbl.text = "+"
	PixelTheme.style_label(plus_lbl, 28, PixelTheme.COL_GOLD, 3)
	slots_row.add_child(plus_lbl)

	# Craft Slot II
	var col_b := VBoxContainer.new()
	col_b.alignment = BoxContainer.ALIGNMENT_CENTER
	col_b.add_theme_constant_override("separation", 4)
	slots_row.add_child(col_b)

	_craft_slot_b_btn = Button.new()
	_craft_slot_b_btn.custom_minimum_size = Vector2(78.0, 78.0)
	PixelTheme.style_button(_craft_slot_b_btn, PixelTheme.COL_GOLD, 16, PixelTheme.COL_BG_DARK)
	_craft_slot_b_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("sfx_ui_click")
		_slot_b_id = ""
		_refresh_crafting_preview()
	)
	col_b.add_child(_craft_slot_b_btn)

	_craft_slot_b_icon = Control.new()
	_craft_slot_b_icon.position = Vector2(13.0, 13.0)
	_craft_slot_b_icon.size = Vector2(52.0, 52.0)
	_craft_slot_b_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_craft_slot_b_btn.add_child(_craft_slot_b_icon)

	_craft_slot_b_lbl = Label.new()
	_craft_slot_b_lbl.text = "槽 II (点清空)"
	_craft_slot_b_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	PixelTheme.style_label(_craft_slot_b_lbl, 15, PixelTheme.COL_TEXT_MUTED, 2)
	col_b.add_child(_craft_slot_b_lbl)

	var eq_lbl := Label.new()
	eq_lbl.text = "=>"
	PixelTheme.style_label(eq_lbl, 24, PixelTheme.COL_TEXT_MUTED, 3)
	slots_row.add_child(eq_lbl)

	# Result Preview Box
	var col_p := VBoxContainer.new()
	col_p.alignment = BoxContainer.ALIGNMENT_CENTER
	col_p.add_theme_constant_override("separation", 4)
	slots_row.add_child(col_p)

	var prev_frame := Panel.new()
	prev_frame.custom_minimum_size = Vector2(78.0, 78.0)
	prev_frame.add_theme_stylebox_override("panel", PixelTheme.make_panel_style(PixelTheme.COL_BG_DARK, PixelTheme.COL_BORDER_LIGHT, 3, 0, 0))
	col_p.add_child(prev_frame)

	_preview_icon_host = Control.new()
	_preview_icon_host.position = Vector2(13.0, 13.0)
	_preview_icon_host.size = Vector2(52.0, 52.0)
	_preview_icon_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prev_frame.add_child(_preview_icon_host)

	_preview_qmark = Label.new()
	_preview_qmark.text = "?"
	_preview_qmark.set_anchors_preset(Control.PRESET_FULL_RECT)
	_preview_qmark.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_preview_qmark.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	PixelTheme.style_label(_preview_qmark, 32, PixelTheme.COL_TEXT_MUTED, 3)
	prev_frame.add_child(_preview_qmark)

	var out_lbl := Label.new()
	out_lbl.text = "混合产物"
	out_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	PixelTheme.style_label(out_lbl, 15, PixelTheme.COL_TEXT_MUTED, 2)
	col_p.add_child(out_lbl)

	# Preview details card
	var prev_card := PanelContainer.new()
	prev_card.add_theme_stylebox_override("panel", PixelTheme.make_panel_style(PixelTheme.COL_BG_DARK, PixelTheme.COL_BORDER, 2, 12, 10))
	_bench_view.add_child(prev_card)

	var pvbox := VBoxContainer.new()
	pvbox.add_theme_constant_override("separation", 5)
	prev_card.add_child(pvbox)

	_preview_title = Label.new()
	_preview_title.text = "? Unknown"
	_preview_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	PixelTheme.style_label(_preview_title, 22, PixelTheme.COL_TEXT, 3)
	pvbox.add_child(_preview_title)

	_preview_rate = Label.new()
	_preview_rate.text = "请选择两个材料填入槽 I 与槽 II"
	_preview_rate.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	PixelTheme.style_label(_preview_rate, 19, PixelTheme.COL_GOLD, 2)
	pvbox.add_child(_preview_rate)

	_preview_req = Label.new()
	_preview_req.text = "提示：混合失败会化作【灰尘】；可用混合卷轴或合成秘籍大幅提升成功率！"
	_preview_req.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_preview_req.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	PixelTheme.style_label(_preview_req, 15, PixelTheme.COL_TEXT_MUTED, 0)
	pvbox.add_child(_preview_req)

	# Bonus checkboxes
	_chk_scroll = CheckBox.new()
	_chk_scroll.text = "使用【混合卷轴】 +35% 成功率 (消耗, 持有: 0)"
	_chk_scroll.focus_mode = Control.FOCUS_NONE
	_chk_scroll.add_theme_font_size_override("font_size", 17)
	_chk_scroll.add_theme_color_override("font_color", PixelTheme.COL_GOLD)
	_chk_scroll.toggled.connect(func(pressed: bool) -> void:
		AudioManager.play_sfx("sfx_ui_click")
		_use_scroll = pressed
		_refresh_crafting_preview()
	)
	_bench_view.add_child(_chk_scroll)

	_chk_book = CheckBox.new()
	_chk_book.text = "启用【合成秘籍 I】 +50% 成功率 (永久不消耗)"
	_chk_book.focus_mode = Control.FOCUS_NONE
	_chk_book.add_theme_font_size_override("font_size", 17)
	_chk_book.add_theme_color_override("font_color", Color("#f2a6ff"))
	_chk_book.toggled.connect(func(pressed: bool) -> void:
		AudioManager.play_sfx("sfx_ui_click")
		_use_book = pressed
		_refresh_crafting_preview()
	)
	_bench_view.add_child(_chk_book)

	# Craft action button
	_btn_craft = Button.new()
	_btn_craft.text = "★ 开始概率混合！"
	_btn_craft.custom_minimum_size = Vector2(0.0, 52.0)
	PixelTheme.style_button(_btn_craft, PixelTheme.COL_GOLD, 21, Color("#2b6944"))
	_btn_craft.pressed.connect(_on_attempt_craft_pressed)
	_bench_view.add_child(_btn_craft)

	_result_banner = Label.new()
	_result_banner.text = ""
	_result_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	PixelTheme.style_label(_result_banner, 18, PixelTheme.COL_SUCCESS, 2)
	_bench_view.add_child(_result_banner)

	# Combo Book I View
	_book_view = VBoxContainer.new()
	_book_view.visible = false
	_book_view.add_theme_constant_override("separation", 8)
	_book_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rvbox.add_child(_book_view)

	_book_locked_lbl = Label.new()
	_book_locked_lbl.text = "尚未拥有【合成秘籍 I】！\n\n在像素镇找【米菲 Miffie】完成 10 个史莱姆果冻收集任务，即可永久获得合成秘籍，解锁全部 22 条配方一键填入与 +50% 成功率加成！"
	_book_locked_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	PixelTheme.style_label(_book_locked_lbl, 18, PixelTheme.COL_TEXT_MUTED, 2)
	_book_view.add_child(_book_locked_lbl)

	_book_scroll = ScrollContainer.new()
	_book_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_book_view.add_child(_book_scroll)

	_book_list = VBoxContainer.new()
	_book_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_book_list.add_theme_constant_override("separation", 6)
	_book_scroll.add_child(_book_list)


func _set_right_tab(show_book: bool) -> void:
	_book_tab_active = show_book
	if is_instance_valid(_bench_view):
		_bench_view.visible = not show_book
	if is_instance_valid(_book_view):
		_book_view.visible = show_book
	if is_instance_valid(_tab_bench_btn):
		PixelTheme.style_button(_tab_bench_btn, PixelTheme.COL_GOLD if not show_book else PixelTheme.COL_BORDER, 18, Color("#4a3a26") if not show_book else PixelTheme.COL_BTN_NORMAL)
	if is_instance_valid(_tab_book_btn):
		PixelTheme.style_button(_tab_book_btn, PixelTheme.COL_GOLD if show_book else PixelTheme.COL_POISON, 18, Color("#3f264f") if show_book else PixelTheme.COL_BTN_NORMAL)
	if show_book:
		_refresh_book_list()


func _on_inventory_changed() -> void:
	if visible:
		_refresh_all()


func _refresh_all() -> void:
	if is_instance_valid(_coins_label):
		_coins_label.text = "像素币: %d" % InventoryManager.coins
	if is_instance_valid(_equip_summary_label):
		_equip_summary_label.text = "DEF:%d  +ATK:%d  +HP:%d  +体:%d" % [
			InventoryManager.get_total_defense(),
			InventoryManager.get_total_attack_bonus(),
			InventoryManager.get_max_hp_bonus(),
			InventoryManager.get_max_stamina_bonus()
		]
	_refresh_slots()
	_refresh_selected_detail()
	_refresh_crafting_preview()
	if _book_tab_active:
		_refresh_book_list()


func _refresh_slots() -> void:
	for i in range(_slot_buttons.size()):
		var slot: Dictionary = InventoryManager.get_slot(i)
		var item_id: String = String(slot.get("item_id", ""))
		var count: int = int(slot.get("count", 0))
		PixelTheme.populate_item_icon(_slot_icon_hosts[i], item_id, 38)
		_slot_count_labels[i].text = str(count) if count > 1 else ""

		var is_sel: bool = (i == _selected_slot)
		var border_col: Color = PixelTheme.COL_GOLD if is_sel else (Color("#687ba3") if i < InventoryManager.HOTBAR_SIZE else PixelTheme.COL_BORDER)
		var bg_col: Color = Color("#3d355c") if is_sel else PixelTheme.COL_BG_DARK
		if _swap_mode and is_sel:
			border_col = PixelTheme.COL_SUCCESS
		var sb := PixelTheme.make_panel_style(bg_col, border_col, 3 if is_sel else 2, 0, 0)
		_slot_buttons[i].add_theme_stylebox_override("normal", sb)
		_slot_buttons[i].add_theme_stylebox_override("hover", PixelTheme.make_panel_style(bg_col.lightened(0.15), PixelTheme.COL_GOLD, 2, 0, 0))
		_slot_buttons[i].add_theme_stylebox_override("pressed", sb)

	# 4 Equipment slots (Helmet, Armor, Shield, Ring)
	for eq in EQUIP_SLOTS:
		var slot_key: String = String(eq["key"])
		var eq_id: String = InventoryManager.get_equip_slot_item_id(slot_key)
		PixelTheme.populate_item_icon(_equip_icon_hosts[slot_key], eq_id, 34)
		var a_border: Color = PixelTheme.COL_CYAN if not eq_id.is_empty() else PixelTheme.COL_BORDER
		var a_sb := PixelTheme.make_panel_style(Color("#1d2740") if not eq_id.is_empty() else PixelTheme.COL_BG_DARK, a_border, 3 if not eq_id.is_empty() else 2, 0, 0)
		var ebtn: Button = _equip_buttons[slot_key]
		ebtn.add_theme_stylebox_override("normal", a_sb)
		ebtn.add_theme_stylebox_override("hover", PixelTheme.make_panel_style(Color("#2d3958"), PixelTheme.COL_GOLD, 2, 0, 0))
		ebtn.add_theme_stylebox_override("pressed", a_sb)


func _refresh_selected_detail() -> void:
	if _selected_slot < 0 or _selected_slot >= InventoryManager.TOTAL_SLOTS:
		_detail_name_lbl.text = "未选中物品"
		_detail_desc_lbl.text = "点击任意格子选中物品，可填入右侧混合槽、换位整理，或穿戴头盔/护甲/盾牌/戒指。"
		_btn_put_a.disabled = true
		_btn_put_b.disabled = true
		_btn_swap.disabled = true
		_btn_equip.visible = false
		_btn_use.visible = false
		return

	var slot: Dictionary = InventoryManager.get_slot(_selected_slot)
	var item_id: String = String(slot.get("item_id", ""))
	if item_id.is_empty():
		_detail_name_lbl.text = "空格子 (#%d)" % (_selected_slot + 1)
		_detail_desc_lbl.text = "可与其它格子换位整理快捷栏与背包。"
		_btn_put_a.disabled = true
		_btn_put_b.disabled = true
		_btn_swap.disabled = false
		_btn_equip.visible = false
		_btn_use.visible = false
		return

	var item_def: Dictionary = DataRegistry.get_item(item_id)
	var cnt: int = int(slot.get("count", 1))
	var cat: String = String(item_def.get("category", ""))
	_detail_name_lbl.text = "%s x%d" % [String(item_def.get("name", item_id)), cnt]
	if _swap_mode:
		_detail_desc_lbl.text = "【换位模式已开启】请点击另一个格子与当前格交换位置！"
	else:
		_detail_desc_lbl.text = String(item_def.get("description", ""))

	_btn_put_a.disabled = false
	_btn_put_b.disabled = false
	_btn_swap.disabled = false
	_btn_equip.visible = (cat == "armor")
	_btn_use.visible = (cat == "consumable" or cat == "book" or cat == "egg")


func _refresh_crafting_preview() -> void:
	var scroll_cnt: int = InventoryManager.count_item("combo_scroll")
	var has_book: bool = InventoryManager.has_item("combo_book_1", 1)

	if scroll_cnt <= 0:
		_use_scroll = false
	if not has_book:
		_use_book = false

	_chk_scroll.set_pressed_no_signal(_use_scroll)
	_chk_scroll.disabled = (scroll_cnt <= 0)
	_chk_scroll.text = "使用【混合卷轴】 +35%% (消耗, 持有: %d)" % scroll_cnt

	_chk_book.set_pressed_no_signal(_use_book)
	_chk_book.disabled = (not has_book)
	_chk_book.text = "启用【合成秘籍 I】 +50%% (%s)" % ("已解锁·永久不消耗" if has_book else "未获得")

	_tab_book_btn.text = "◆ 合成秘籍 I (+50%)" if has_book else "[锁] 合成秘籍 I"

	PixelTheme.populate_item_icon(_craft_slot_a_icon, _slot_a_id, 52)
	_craft_slot_a_lbl.text = PixelTheme.get_item_display_name(_slot_a_id) if not _slot_a_id.is_empty() else "槽 I (点清空)"
	PixelTheme.populate_item_icon(_craft_slot_b_icon, _slot_b_id, 52)
	_craft_slot_b_lbl.text = PixelTheme.get_item_display_name(_slot_b_id) if not _slot_b_id.is_empty() else "槽 II (点清空)"

	if _slot_a_id.is_empty() or _slot_b_id.is_empty():
		PixelTheme.populate_item_icon(_preview_icon_host, "", 52)
		_preview_qmark.visible = true
		_preview_title.text = "? Unknown"
		_preview_rate.text = "请填入两个材料"
		PixelTheme.style_label(_preview_rate, 18, PixelTheme.COL_TEXT_MUTED, 2)
		_preview_req.text = "支持顺序无关双格混合；试试 木头+石头 / 铜矿+木头 / 铜锭+骨头！"
		_btn_craft.disabled = true
		return

	var prev: Dictionary = CraftingEngine.preview_combination(_slot_a_id, _slot_b_id, _use_scroll, _use_book)
	var is_known: bool = bool(prev.get("known", false))
	if not is_known:
		PixelTheme.populate_item_icon(_preview_icon_host, "", 52)
		_preview_qmark.visible = true
		_preview_title.text = "? Unknown"
		_preview_rate.text = "未知组合（不会消耗材料）"
		PixelTheme.style_label(_preview_rate, 18, PixelTheme.COL_TEXT_MUTED, 2)
		_preview_req.text = "试试 木头+石头 / 木头+木头 / 铜锭+骨头 / 草药+果冻"
		_btn_craft.disabled = false
		return

	var res_id: String = String(prev.get("result_id", ""))
	var res_cnt: int = int(prev.get("result_count", 1))
	var base_pct: int = int(roundf(float(prev.get("base_rate", 0.0)) * 100.0))
	var final_pct: int = int(roundf(float(prev.get("final_rate", 0.0)) * 100.0))

	PixelTheme.populate_item_icon(_preview_icon_host, res_id, 52)
	_preview_qmark.visible = false
	_preview_title.text = "%s x%d" % [String(prev.get("label", PixelTheme.get_item_display_name(res_id))), res_cnt]
	_preview_rate.text = "成功率: %d%%  (基础 %d%%)" % [final_pct, base_pct]

	var rate_col: Color = PixelTheme.COL_SUCCESS if final_pct >= 80 else (PixelTheme.COL_GOLD if final_pct >= 50 else PixelTheme.COL_DANGER)
	PixelTheme.style_label(_preview_rate, 19, rate_col, 2)

	var enough: bool = _has_craft_ingredients()
	if enough:
		_preview_req.text = "✓ 材料齐全，点击下方按钮立即概率混合！"
		PixelTheme.style_label(_preview_req, 15, PixelTheme.COL_SUCCESS, 2)
	else:
		_preview_req.text = "× 背包材料不足（同种材料需 >= 2）"
		PixelTheme.style_label(_preview_req, 15, PixelTheme.COL_DANGER, 2)
	_btn_craft.disabled = false


func _has_craft_ingredients() -> bool:
	if _slot_a_id.is_empty() or _slot_b_id.is_empty():
		return false
	if _slot_a_id == _slot_b_id:
		return InventoryManager.has_item(_slot_a_id, 2)
	return InventoryManager.has_item(_slot_a_id, 1) and InventoryManager.has_item(_slot_b_id, 1)


func _refresh_book_list() -> void:
	var has_book: bool = InventoryManager.has_item("combo_book_1", 1)
	_book_locked_lbl.visible = not has_book
	_book_scroll.visible = has_book
	if not has_book:
		return

	for child in _book_list.get_children():
		child.queue_free()

	var recipes: Array = CraftingEngine.get_book_recipes("combo_book_1")
	for rec in recipes:
		var a_id: String = String(rec.get("item_a", ""))
		var b_id: String = String(rec.get("item_b", ""))
		var r_id: String = String(rec.get("result_id", ""))
		var base_pct: int = int(roundf(float(rec.get("base_rate", 0.0)) * 100.0))
		var boost_pct: int = mini(100, base_pct + 50)

		var row_panel := PanelContainer.new()
		row_panel.add_theme_stylebox_override("panel", PixelTheme.make_panel_style(PixelTheme.COL_BG_DARK, PixelTheme.COL_BORDER, 2, 8, 6))
		_book_list.add_child(row_panel)

		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 10)
		hbox.alignment = BoxContainer.ALIGNMENT_CENTER
		row_panel.add_child(hbox)

		var icon_box := Control.new()
		icon_box.custom_minimum_size = Vector2(36.0, 36.0)
		PixelTheme.populate_item_icon(icon_box, r_id, 36)
		hbox.add_child(icon_box)

		var txt_box := VBoxContainer.new()
		txt_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		txt_box.add_theme_constant_override("separation", 2)
		hbox.add_child(txt_box)

		var r_name := Label.new()
		r_name.text = "%s  (%d%% → %d%%)" % [PixelTheme.get_item_display_name(r_id), base_pct, boost_pct]
		PixelTheme.style_label(r_name, 17, PixelTheme.COL_GOLD, 2)
		txt_box.add_child(r_name)

		var r_ing := Label.new()
		r_ing.text = "%s + %s" % [PixelTheme.get_item_display_name(a_id), PixelTheme.get_item_display_name(b_id)]
		PixelTheme.style_label(r_ing, 14, PixelTheme.COL_TEXT_MUTED, 0)
		txt_box.add_child(r_ing)

		var fill_btn := Button.new()
		fill_btn.text = "填入"
		fill_btn.custom_minimum_size = Vector2(74.0, 36.0)
		PixelTheme.style_button(fill_btn, PixelTheme.COL_SUCCESS, 15, Color("#245939"))
		fill_btn.pressed.connect(_on_book_recipe_selected.bind(a_id, b_id))
		hbox.add_child(fill_btn)


func _on_book_recipe_selected(item_a: String, item_b: String) -> void:
	AudioManager.play_sfx("sfx_ui_click")
	_slot_a_id = item_a
	_slot_b_id = item_b
	_use_book = InventoryManager.has_item("combo_book_1", 1)
	_set_right_tab(false)
	_refresh_crafting_preview()


func _on_inv_slot_clicked(idx: int) -> void:
	AudioManager.play_sfx("sfx_ui_click")
	if _swap_mode and _selected_slot >= 0 and _selected_slot != idx:
		InventoryManager.swap_slots(_selected_slot, idx)
		_swap_mode = false
		_selected_slot = idx
		_refresh_all()
		return
	_selected_slot = idx
	_swap_mode = false
	_refresh_slots()
	_refresh_selected_detail()


func _on_equip_slot_clicked(slot_type: String) -> void:
	AudioManager.play_sfx("sfx_ui_click")
	var cur_id: String = InventoryManager.get_equip_slot_item_id(slot_type)
	if not cur_id.is_empty():
		if InventoryManager.unequip_armor(slot_type):
			EventBus.toast_requested.emit("已卸下【%s】" % PixelTheme.get_item_display_name(cur_id))
		else:
			EventBus.toast_requested.emit("背包已满，无法卸下装备")
	elif _selected_slot >= 0:
		var item_id: String = _get_selected_item_id()
		if String(DataRegistry.get_item(item_id).get("category", "")) == "armor":
			if InventoryManager.equip_armor_from_slot(_selected_slot):
				EventBus.toast_requested.emit("已装备【%s】" % PixelTheme.get_item_display_name(item_id))
	_refresh_all()


func _on_put_slot_a() -> void:
	AudioManager.play_sfx("sfx_ui_click")
	var item_id: String = _get_selected_item_id()
	if not item_id.is_empty():
		_slot_a_id = item_id
		_set_right_tab(false)
		_refresh_crafting_preview()


func _on_put_slot_b() -> void:
	AudioManager.play_sfx("sfx_ui_click")
	var item_id: String = _get_selected_item_id()
	if not item_id.is_empty():
		_slot_b_id = item_id
		_set_right_tab(false)
		_refresh_crafting_preview()


func _on_toggle_swap_mode() -> void:
	AudioManager.play_sfx("sfx_ui_click")
	_swap_mode = not _swap_mode
	_refresh_slots()
	_refresh_selected_detail()


func _on_equip_selected() -> void:
	AudioManager.play_sfx("sfx_ui_click")
	if _selected_slot < 0:
		return
	var item_id: String = _get_selected_item_id()
	if InventoryManager.equip_armor_from_slot(_selected_slot):
		EventBus.toast_requested.emit("已穿戴【%s】总防 DEF:%d" % [PixelTheme.get_item_display_name(item_id), InventoryManager.get_total_defense()])
	_refresh_all()


func _on_use_selected() -> void:
	AudioManager.play_sfx("sfx_ui_click")
	var item_id: String = _get_selected_item_id()
	if item_id.is_empty():
		return
	var item_def: Dictionary = DataRegistry.get_item(item_id)
	var cat: String = String(item_def.get("category", ""))
	if cat == "book":
		_set_right_tab(true)
	elif cat == "egg":
		close_modal()
		EventBus.smelt_modal_requested.emit("pet")
	elif cat == "consumable":
		var heal_amt: int = int(item_def.get("heal_amount", 35))
		var players: Array = get_tree().get_nodes_in_group("player")
		if not players.is_empty() and players[0].has_method("heal"):
			var p: Node = players[0]
			if "current_hp" in p and "max_hp" in p and int(p.current_hp) >= int(p.max_hp):
				EventBus.toast_requested.emit("生命值已满，无需喝药！")
				return
			if InventoryManager.remove_item(item_id, 1):
				p.heal(heal_amt)
				AudioManager.play_sfx("sfx_pickup")
				EventBus.toast_requested.emit("饮用【%s】恢复 %d HP" % [PixelTheme.get_item_display_name(item_id), heal_amt])
				_refresh_all()


func _on_attempt_craft_pressed() -> void:
	AudioManager.play_sfx("sfx_ui_click")
	if _slot_a_id.is_empty() or _slot_b_id.is_empty():
		return
	var res: Dictionary = CraftingEngine.attempt_craft(_slot_a_id, _slot_b_id, _use_scroll, _use_book)
	if not bool(res.get("valid", false)):
		var reason: String = String(res.get("reason", "无法混合"))
		_result_banner.text = "无法混合：%s" % reason
		PixelTheme.style_label(_result_banner, 17, PixelTheme.COL_GOLD, 2)
		_refresh_all()
		return

	var ok: bool = bool(res.get("success", false))
	var res_id: String = String(res.get("result_id", ""))
	var res_nm: String = PixelTheme.get_item_display_name(res_id)
	if ok:
		_result_banner.text = "★ 混合成功！获得【%s】！" % res_nm
		PixelTheme.style_label(_result_banner, 18, PixelTheme.COL_SUCCESS, 2)
	else:
		_result_banner.text = "× 爆掉了！【%s】混合失败，获得 1 份灰尘..." % res_nm
		PixelTheme.style_label(_result_banner, 18, PixelTheme.COL_DANGER, 2)

	if not InventoryManager.has_item(_slot_a_id, 1):
		_slot_a_id = ""
	if not InventoryManager.has_item(_slot_b_id, 1):
		_slot_b_id = ""

	_play_result_pop()
	_refresh_all()


func _play_result_pop() -> void:
	if not is_instance_valid(_result_banner):
		return
	_result_banner.modulate = Color(1.3, 1.3, 1.3, 1.0)
	var tw := create_tween()
	tw.tween_property(_result_banner, "modulate", Color(1.0, 1.0, 1.0, 1.0), 0.35)


func _get_selected_item_id() -> String:
	if _selected_slot < 0 or _selected_slot >= InventoryManager.TOTAL_SLOTS:
		return ""
	return String(InventoryManager.get_slot(_selected_slot).get("item_id", ""))
