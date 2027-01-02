extends Control
## Dual-tab Smelting Furnace (3 slots: Copper Bar / Iron Bar / Dark Bar) & Pet Incubator / Companion Roster Modal for 1280x720+ HD.

const PixelTheme = preload("res://scripts/ui/PixelTheme.gd")

signal modal_opened()
signal modal_closed()

const PROGRESS_BAR_W: float = 920.0

var _active_tab: String = "smelt"
var _tab_smelt_btn: Button = null
var _tab_pet_btn: Button = null
var _smelt_view: VBoxContainer = null
var _pet_view: VBoxContainer = null

var _smelt_header_lbl: Label = null
var _furnace_slots_box: VBoxContainer = null

var _incubator_box: VBoxContainer = null
var _pet_list_box: VBoxContainer = null

var _furnace_progress_bars: Dictionary = {}
var _furnace_timer_labels: Dictionary = {}
var _inc_progress_bar: ColorRect = null
var _inc_timer_lbl: Label = null
var _tick_acc: float = 0.0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	visible = false
	_build_ui()

	EventBus.smelting_changed.connect(_on_state_changed)
	EventBus.pet_changed.connect(_on_pet_signal)
	EventBus.egg_hatched.connect(_on_pet_signal)
	EventBus.inventory_changed.connect(_on_state_changed)
	EventBus.quest_updated.connect(_on_quest_updated)
	EventBus.game_loaded.connect(_on_state_changed)


func _exit_tree() -> void:
	if EventBus.smelting_changed.is_connected(_on_state_changed):
		EventBus.smelting_changed.disconnect(_on_state_changed)
	if EventBus.pet_changed.is_connected(_on_pet_signal):
		EventBus.pet_changed.disconnect(_on_pet_signal)
	if EventBus.egg_hatched.is_connected(_on_pet_signal):
		EventBus.egg_hatched.disconnect(_on_pet_signal)
	if EventBus.inventory_changed.is_connected(_on_state_changed):
		EventBus.inventory_changed.disconnect(_on_state_changed)
	if EventBus.quest_updated.is_connected(_on_quest_updated):
		EventBus.quest_updated.disconnect(_on_quest_updated)
	if EventBus.game_loaded.is_connected(_on_state_changed):
		EventBus.game_loaded.disconnect(_on_state_changed)


func _process(delta: float) -> void:
	if not visible:
		return
	_tick_acc += delta
	if _tick_acc < 0.1:
		return
	_tick_acc = 0.0
	_update_live_timers()


func open_modal(default_tab: String = "smelt") -> void:
	visible = true
	get_tree().set_meta("modal_open", true)
	_set_tab("pet" if default_tab == "pet" else "smelt")
	_refresh_all()
	modal_opened.emit()


func close_modal() -> void:
	if not visible:
		return
	visible = false
	get_tree().set_meta("modal_open", false)
	modal_closed.emit()


func is_open() -> bool:
	return visible


func get_active_tab() -> String:
	return _active_tab


func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.0, 0.0, 0.0, 0.65)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var frame := PanelContainer.new()
	frame.custom_minimum_size = Vector2(1040.0, 610.0)
	frame.add_theme_stylebox_override("panel", PixelTheme.make_panel_style(PixelTheme.COL_BG_DARK, PixelTheme.COL_GOLD, 3, 18, 14))
	center.add_child(frame)

	var root_vbox := VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 12)
	frame.add_child(root_vbox)

	# Header Tabs + Close
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	root_vbox.add_child(header)

	_tab_smelt_btn = Button.new()
	_tab_smelt_btn.text = "◆ 冶炼熔炉 (3槽 · 铜锭/铁锭/暗影锭)"
	_tab_smelt_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tab_smelt_btn.custom_minimum_size = Vector2(0.0, 46.0)
	PixelTheme.style_button(_tab_smelt_btn, PixelTheme.COL_GOLD, 19)
	_tab_smelt_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("sfx_ui_click")
		_set_tab("smelt")
		_refresh_all()
	)
	header.add_child(_tab_smelt_btn)

	_tab_pet_btn = Button.new()
	_tab_pet_btn.text = "◆ 宠物孵化巢 & 战斗跟宠"
	_tab_pet_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tab_pet_btn.custom_minimum_size = Vector2(0.0, 46.0)
	PixelTheme.style_button(_tab_pet_btn, PixelTheme.COL_POISON, 19)
	_tab_pet_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("sfx_ui_click")
		_set_tab("pet")
		_refresh_all()
	)
	header.add_child(_tab_pet_btn)

	var close_btn := Button.new()
	close_btn.text = "  X  "
	close_btn.custom_minimum_size = Vector2(54.0, 46.0)
	PixelTheme.style_button(close_btn, PixelTheme.COL_DANGER, 18, Color("#5a2433"))
	close_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("sfx_ui_click")
		close_modal()
	)
	header.add_child(close_btn)

	# Tab 1: Smelting View
	_smelt_view = VBoxContainer.new()
	_smelt_view.add_theme_constant_override("separation", 10)
	_smelt_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_vbox.add_child(_smelt_view)

	_smelt_header_lbl = Label.new()
	_smelt_header_lbl.text = ""
	PixelTheme.style_label(_smelt_header_lbl, 17, PixelTheme.COL_TEXT_MUTED, 2)
	_smelt_view.add_child(_smelt_header_lbl)

	_furnace_slots_box = VBoxContainer.new()
	_furnace_slots_box.add_theme_constant_override("separation", 12)
	_furnace_slots_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_smelt_view.add_child(_furnace_slots_box)

	# Tab 2: Pet Incubator & Roster View
	_pet_view = VBoxContainer.new()
	_pet_view.visible = false
	_pet_view.add_theme_constant_override("separation", 12)
	_pet_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_vbox.add_child(_pet_view)

	var inc_panel := PanelContainer.new()
	inc_panel.add_theme_stylebox_override("panel", PixelTheme.make_panel_style(PixelTheme.COL_BG_PANEL, PixelTheme.COL_GOLD, 2, 14, 10))
	_pet_view.add_child(inc_panel)

	_incubator_box = VBoxContainer.new()
	_incubator_box.add_theme_constant_override("separation", 10)
	inc_panel.add_child(_incubator_box)

	var roster_panel := PanelContainer.new()
	roster_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	roster_panel.add_theme_stylebox_override("panel", PixelTheme.make_panel_style(PixelTheme.COL_BG_PANEL, PixelTheme.COL_BORDER, 2, 14, 10))
	_pet_view.add_child(roster_panel)

	var roster_vbox := VBoxContainer.new()
	roster_vbox.add_theme_constant_override("separation", 10)
	roster_panel.add_child(roster_vbox)

	var roster_title := Label.new()
	roster_title.text = "★ 战斗跟宠一览（自动追击附近怪物，史莱姆还会定时为你回血！）"
	PixelTheme.style_label(roster_title, 18, PixelTheme.COL_CYAN, 2)
	roster_vbox.add_child(roster_title)

	_pet_list_box = VBoxContainer.new()
	_pet_list_box.add_theme_constant_override("separation", 10)
	_pet_list_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	roster_vbox.add_child(_pet_list_box)


func _set_tab(tab_name: String) -> void:
	_active_tab = tab_name
	var is_smelt: bool = (tab_name == "smelt")
	if is_instance_valid(_smelt_view):
		_smelt_view.visible = is_smelt
	if is_instance_valid(_pet_view):
		_pet_view.visible = not is_smelt
	if is_instance_valid(_tab_smelt_btn):
		PixelTheme.style_button(_tab_smelt_btn, PixelTheme.COL_GOLD if is_smelt else PixelTheme.COL_BORDER, 19, Color("#4a3326") if is_smelt else PixelTheme.COL_BTN_NORMAL)
	if is_instance_valid(_tab_pet_btn):
		PixelTheme.style_button(_tab_pet_btn, PixelTheme.COL_GOLD if not is_smelt else PixelTheme.COL_POISON, 19, Color("#3a294d") if not is_smelt else PixelTheme.COL_BTN_NORMAL)


func _on_state_changed() -> void:
	if visible:
		_refresh_all()


func _on_pet_signal(_pet_id: String = "") -> void:
	if visible:
		_refresh_all()


func _on_quest_updated(_qid: String, _st: String) -> void:
	if visible:
		_refresh_all()


func _refresh_all() -> void:
	_refresh_smelting_tab()
	_refresh_pet_tab()


func _refresh_smelting_tab() -> void:
	var unlocked: int = SmeltingManager.get_unlocked_furnace_count()
	_smelt_header_lbl.text = "已解锁熔炉: %d/%d  |  持有：铜矿x%d  铁矿x%d  煤炭x%d  铁锭x%d  毒牙x%d" % [
		unlocked,
		SmeltingManager.MAX_FURNACES,
		InventoryManager.count_item("copper_ore"),
		InventoryManager.count_item("iron_ore"),
		InventoryManager.count_item("coal"),
		InventoryManager.count_item("iron_bar"),
		InventoryManager.count_item("venom_fang")
	]

	for c in _furnace_slots_box.get_children():
		c.queue_free()
	_furnace_progress_bars.clear()
	_furnace_timer_labels.clear()

	var recipes: Array = DataRegistry.get_smelting_recipes()
	for i in range(SmeltingManager.MAX_FURNACES):
		var card := PanelContainer.new()
		card.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_furnace_slots_box.add_child(card)

		if not SmeltingManager.is_furnace_unlocked(i):
			card.add_theme_stylebox_override("panel", PixelTheme.make_panel_style(Color("#151420"), PixelTheme.COL_BG_MID, 2, 14, 10))
			var lock_vbox := VBoxContainer.new()
			lock_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
			lock_vbox.add_theme_constant_override("separation", 6)
			card.add_child(lock_vbox)

			var l1 := Label.new()
			l1.text = "[锁] 熔炉 #%d（未解锁）" % (i + 1)
			PixelTheme.style_label(l1, 20, PixelTheme.COL_TEXT_MUTED, 2)
			lock_vbox.add_child(l1)

			var l2 := Label.new()
			l2.text = "跳上像素镇东侧高台找【熔炉守门人】交付蝴蝶脆饼任务即可解锁全部 3 座熔炉！"
			PixelTheme.style_label(l2, 16, Color("#8b9bb4"), 0)
			lock_vbox.add_child(l2)
			continue

		var f_state: Dictionary = SmeltingManager.get_furnace_state(i)
		var st: String = String(f_state.get("state", "idle"))
		var border_col: Color = PixelTheme.COL_SUCCESS if st == "ready" else (PixelTheme.COL_GOLD if st == "smelting" else PixelTheme.COL_BORDER)
		card.add_theme_stylebox_override("panel", PixelTheme.make_panel_style(PixelTheme.COL_BG_PANEL, border_col, 2, 14, 10))

		var vbox := VBoxContainer.new()
		vbox.add_theme_constant_override("separation", 10)
		vbox.alignment = BoxContainer.ALIGNMENT_CENTER
		card.add_child(vbox)

		if st == "idle":
			var hdr := Label.new()
			hdr.text = "熔炉 #%d [空闲] — 选择要投入的冶炼配方：" % (i + 1)
			PixelTheme.style_label(hdr, 18, PixelTheme.COL_TEXT, 2)
			vbox.add_child(hdr)

			var btn_row := HBoxContainer.new()
			btn_row.add_theme_constant_override("separation", 10)
			vbox.add_child(btn_row)

			for rec in recipes:
				var sid: String = String(rec.get("id", ""))
				var res_id: String = String(rec.get("result_id", ""))
				var can_go: bool = SmeltingManager.can_start_smelt(sid)
				var cost_parts: Array[String] = [
					"%sx%d" % [PixelTheme.get_item_display_name(String(rec.get("main_item", ""))), int(rec.get("main_count", 1))],
					"%sx%d" % [PixelTheme.get_item_display_name(String(rec.get("fuel_item", ""))), int(rec.get("fuel_count", 1))]
				]
				var ex_item: String = String(rec.get("extra_item", ""))
				var ex_cnt: int = int(rec.get("extra_count", 0))
				if not ex_item.is_empty() and ex_cnt > 0:
					cost_parts.append("%sx%d" % [PixelTheme.get_item_display_name(ex_item), ex_cnt])

				var btn := Button.new()
				btn.text = "%s\n(%s · %ds)" % [PixelTheme.get_item_display_name(res_id), "+".join(cost_parts), int(rec.get("duration_sec", 6))]
				btn.disabled = not can_go
				btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				btn.custom_minimum_size = Vector2(0.0, 56.0)
				PixelTheme.style_button(btn, PixelTheme.COL_GOLD if can_go else PixelTheme.COL_BORDER, 15, Color("#4a3326") if can_go else PixelTheme.COL_BTN_DISABLED)
				btn.pressed.connect(_on_start_smelt_pressed.bind(i, sid))
				btn_row.add_child(btn)

		elif st == "smelting":
			var res_id: String = String(f_state.get("result_id", ""))
			var rem: float = maxf(0.0, float(f_state.get("remaining_sec", 0.0)))
			var tot: float = maxf(0.1, float(f_state.get("total_sec", 1.0)))
			var ratio: float = clampf(1.0 - rem / tot, 0.0, 1.0)

			var top_row := HBoxContainer.new()
			top_row.add_theme_constant_override("separation", 10)
			top_row.alignment = BoxContainer.ALIGNMENT_CENTER
			vbox.add_child(top_row)

			var icon_box := Control.new()
			icon_box.custom_minimum_size = Vector2(36.0, 36.0)
			PixelTheme.populate_item_icon(icon_box, res_id, 36)
			top_row.add_child(icon_box)

			var lbl := Label.new()
			lbl.text = "◆ 熔炉 #%d 正在高温冶炼【%s】..." % [i + 1, PixelTheme.get_item_display_name(res_id)]
			lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			PixelTheme.style_label(lbl, 19, PixelTheme.COL_GOLD, 2)
			top_row.add_child(lbl)

			var t_lbl := Label.new()
			t_lbl.text = "剩余 %.1fs" % rem
			PixelTheme.style_label(t_lbl, 18, PixelTheme.COL_TEXT, 2)
			top_row.add_child(t_lbl)
			_furnace_timer_labels[i] = t_lbl

			var bar_bg := Panel.new()
			bar_bg.custom_minimum_size = Vector2(PROGRESS_BAR_W + 4.0, 22.0)
			bar_bg.add_theme_stylebox_override("panel", PixelTheme.make_panel_style(Color("#18121f"), PixelTheme.COL_BORDER, 2, 0, 0))
			vbox.add_child(bar_bg)

			var fill := ColorRect.new()
			fill.position = Vector2(2.0, 2.0)
			fill.size = Vector2(roundf(PROGRESS_BAR_W * ratio), 18.0)
			fill.color = Color("#ff8833")
			bar_bg.add_child(fill)
			_furnace_progress_bars[i] = fill

		elif st == "ready":
			var res_id: String = String(f_state.get("result_id", ""))
			var res_cnt: int = int(f_state.get("result_count", 1))
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 12)
			row.alignment = BoxContainer.ALIGNMENT_CENTER
			vbox.add_child(row)

			var icon_box := Control.new()
			icon_box.custom_minimum_size = Vector2(44.0, 44.0)
			PixelTheme.populate_item_icon(icon_box, res_id, 44)
			row.add_child(icon_box)

			var lbl := Label.new()
			lbl.text = "★ 熔炉 #%d 冶炼完成：【%s】 x%d" % [i + 1, PixelTheme.get_item_display_name(res_id), res_cnt]
			lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			PixelTheme.style_label(lbl, 21, PixelTheme.COL_SUCCESS, 2)
			row.add_child(lbl)

			var collect_btn := Button.new()
			collect_btn.text = "领取产物"
			collect_btn.custom_minimum_size = Vector2(150.0, 48.0)
			PixelTheme.style_button(collect_btn, PixelTheme.COL_SUCCESS, 19, Color("#2b6642"))
			collect_btn.pressed.connect(_on_collect_smelt_pressed.bind(i))
			row.add_child(collect_btn)


func _refresh_pet_tab() -> void:
	for c in _incubator_box.get_children():
		c.queue_free()
	_inc_progress_bar = null
	_inc_timer_lbl = null

	var inc: Dictionary = PetManager.get_incubator_state()
	var st: String = String(inc.get("state", "idle"))

	if st == "idle":
		var hdr := Label.new()
		hdr.text = "◆ 宠物孵化巢 [空闲] — 放入背包中的怪物蛋即可孵化强力战斗伙伴："
		PixelTheme.style_label(hdr, 18, PixelTheme.COL_GOLD, 2)
		_incubator_box.add_child(hdr)

		var egg_row := HBoxContainer.new()
		egg_row.add_theme_constant_override("separation", 12)
		_incubator_box.add_child(egg_row)

		var all_pets: Dictionary = DataRegistry.get_all_pets()
		for pet_id in all_pets.keys():
			var pdef: Dictionary = all_pets[pet_id]
			var egg_id: String = String(pdef.get("egg_item_id", ""))
			var cnt: int = InventoryManager.count_item(egg_id)
			var dur: int = int(pdef.get("hatch_duration_sec", 8))

			var btn := Button.new()
			btn.text = "孵化 %s  (持有:%d · %ds)" % [PixelTheme.get_item_display_name(egg_id), cnt, dur]
			btn.disabled = (cnt <= 0)
			btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			btn.custom_minimum_size = Vector2(0.0, 48.0)
			PixelTheme.style_button(btn, PixelTheme.COL_GOLD if cnt > 0 else PixelTheme.COL_BORDER, 18, Color("#3e2b52") if cnt > 0 else PixelTheme.COL_BTN_DISABLED)
			btn.pressed.connect(_on_start_incubation_pressed.bind(egg_id))
			egg_row.add_child(btn)

	elif st == "incubating":
		var pet_id: String = String(inc.get("pet_id", ""))
		var pdef: Dictionary = DataRegistry.get_pet(pet_id)
		var rem: float = maxf(0.0, float(inc.get("remaining_sec", 0.0)))
		var tot: float = maxf(0.1, float(inc.get("total_sec", 1.0)))
		var ratio: float = clampf(1.0 - rem / tot, 0.0, 1.0)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		_incubator_box.add_child(row)

		var icon_box := Control.new()
		icon_box.custom_minimum_size = Vector2(36.0, 36.0)
		PixelTheme.populate_item_icon(icon_box, String(inc.get("egg_item_id", "")), 36)
		row.add_child(icon_box)

		var lbl := Label.new()
		lbl.text = "◆ 正在孵化【%s】..." % String(pdef.get("name", pet_id))
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		PixelTheme.style_label(lbl, 19, Color("#ff99cc"), 2)
		row.add_child(lbl)

		_inc_timer_lbl = Label.new()
		_inc_timer_lbl.text = "剩余 %.1fs" % rem
		PixelTheme.style_label(_inc_timer_lbl, 18, PixelTheme.COL_TEXT, 2)
		row.add_child(_inc_timer_lbl)

		var bar_bg := Panel.new()
		bar_bg.custom_minimum_size = Vector2(PROGRESS_BAR_W + 4.0, 22.0)
		bar_bg.add_theme_stylebox_override("panel", PixelTheme.make_panel_style(Color("#18121f"), PixelTheme.COL_BORDER, 2, 0, 0))
		_incubator_box.add_child(bar_bg)

		_inc_progress_bar = ColorRect.new()
		_inc_progress_bar.position = Vector2(2.0, 2.0)
		_inc_progress_bar.size = Vector2(roundf(PROGRESS_BAR_W * ratio), 18.0)
		_inc_progress_bar.color = Color("#ff77a8")
		bar_bg.add_child(_inc_progress_bar)

	elif st == "ready":
		var pet_id: String = String(inc.get("pet_id", ""))
		var pdef: Dictionary = DataRegistry.get_pet(pet_id)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		_incubator_box.add_child(row)

		var lbl := Label.new()
		lbl.text = "★ 蛋壳裂开了！【%s】准备破壳而出！" % String(pdef.get("name", pet_id))
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		PixelTheme.style_label(lbl, 20, PixelTheme.COL_SUCCESS, 2)
		row.add_child(lbl)

		var hatch_btn := Button.new()
		hatch_btn.text = "完成孵化！"
		hatch_btn.custom_minimum_size = Vector2(160.0, 48.0)
		PixelTheme.style_button(hatch_btn, PixelTheme.COL_GOLD, 19, Color("#2b6642"))
		hatch_btn.pressed.connect(_on_collect_hatch_pressed)
		row.add_child(hatch_btn)

	for c in _pet_list_box.get_children():
		c.queue_free()

	var active_id: String = PetManager.get_active_pet_id()
	var pets_dict: Dictionary = DataRegistry.get_all_pets()
	for pet_id in pets_dict.keys():
		var pid: String = String(pet_id)
		var pdef: Dictionary = pets_dict[pid]
		var owned: bool = PetManager.has_pet(pid)
		var is_active: bool = (pid == active_id)

		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", PixelTheme.make_panel_style(
			PixelTheme.COL_BG_DARK,
			PixelTheme.COL_SUCCESS if is_active else (PixelTheme.COL_GOLD if owned else PixelTheme.COL_BORDER),
			2, 14, 10
		))
		_pet_list_box.add_child(card)

		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 14)
		hbox.alignment = BoxContainer.ALIGNMENT_CENTER
		card.add_child(hbox)

		var p_icon := Control.new()
		p_icon.custom_minimum_size = Vector2(48.0, 48.0)
		_populate_pet_preview_icon(p_icon, pdef)
		hbox.add_child(p_icon)

		var info_v := VBoxContainer.new()
		info_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_v.add_theme_constant_override("separation", 4)
		hbox.add_child(info_v)

		var status_tag: String = "★ 出战中" if is_active else ("已拥有" if owned else "未解锁")
		var name_lbl := Label.new()
		name_lbl.text = "%s   [%s]" % [String(pdef.get("name", pid)), status_tag]
		PixelTheme.style_label(name_lbl, 20, PixelTheme.COL_SUCCESS if is_active else (PixelTheme.COL_GOLD if owned else PixelTheme.COL_TEXT_MUTED), 2)
		info_v.add_child(name_lbl)

		var desc_lbl := Label.new()
		desc_lbl.text = String(pdef.get("description", ""))
		desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		PixelTheme.style_label(desc_lbl, 16, PixelTheme.COL_TEXT_MUTED, 0)
		info_v.add_child(desc_lbl)

		var act_btn := Button.new()
		act_btn.custom_minimum_size = Vector2(124.0, 46.0)
		if not owned:
			act_btn.text = "未获得"
			act_btn.disabled = true
			PixelTheme.style_button(act_btn, PixelTheme.COL_BORDER, 17)
		elif is_active:
			act_btn.text = "休息"
			PixelTheme.style_button(act_btn, PixelTheme.COL_DANGER, 18, Color("#5a2433"))
			act_btn.pressed.connect(func() -> void:
				AudioManager.play_sfx("sfx_ui_click")
				PetManager.unequip_pet()
				_refresh_pet_tab()
			)
		else:
			act_btn.text = "出战"
			PixelTheme.style_button(act_btn, PixelTheme.COL_SUCCESS, 18, Color("#2b6642"))
			act_btn.pressed.connect(func() -> void:
				AudioManager.play_sfx("sfx_ui_click")
				PetManager.equip_pet(pid)
				_refresh_pet_tab()
			)
		hbox.add_child(act_btn)


func _populate_pet_preview_icon(container: Control, pdef: Dictionary) -> void:
	var sheet_path: String = String(pdef.get("sprite_sheet", ""))
	var tex: Texture2D = DataRegistry.load_texture(sheet_path)
	if tex != null:
		var atlas := AtlasTexture.new()
		atlas.atlas = tex
		atlas.region = Rect2(0.0, 0.0, 16.0, 16.0)
		var tr := TextureRect.new()
		tr.texture = atlas
		tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.size = Vector2(48.0, 48.0)
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		container.add_child(tr)
	else:
		PixelTheme.populate_item_icon(container, String(pdef.get("egg_item_id", "")), 44)


func _update_live_timers() -> void:
	for idx in _furnace_progress_bars.keys():
		var bar: ColorRect = _furnace_progress_bars[idx]
		var lbl: Label = _furnace_timer_labels.get(idx, null)
		var f_state: Dictionary = SmeltingManager.get_furnace_state(int(idx))
		if String(f_state.get("state", "")) != "smelting":
			_refresh_smelting_tab()
			return
		var rem: float = maxf(0.0, float(f_state.get("remaining_sec", 0.0)))
		var tot: float = maxf(0.1, float(f_state.get("total_sec", 1.0)))
		if is_instance_valid(bar):
			bar.size.x = roundf(PROGRESS_BAR_W * clampf(1.0 - rem / tot, 0.0, 1.0))
		if is_instance_valid(lbl):
			lbl.text = "剩余 %.1fs" % rem

	if is_instance_valid(_inc_progress_bar):
		var inc: Dictionary = PetManager.get_incubator_state()
		if String(inc.get("state", "")) != "incubating":
			_refresh_pet_tab()
			return
		var rem: float = maxf(0.0, float(inc.get("remaining_sec", 0.0)))
		var tot: float = maxf(0.1, float(inc.get("total_sec", 1.0)))
		_inc_progress_bar.size.x = roundf(PROGRESS_BAR_W * clampf(1.0 - rem / tot, 0.0, 1.0))
		if is_instance_valid(_inc_timer_lbl):
			_inc_timer_lbl.text = "剩余 %.1fs" % rem


func _on_start_smelt_pressed(slot_idx: int, smelt_id: String) -> void:
	AudioManager.play_sfx("sfx_ui_click")
	if not SmeltingManager.start_smelt(slot_idx, smelt_id):
		EventBus.toast_requested.emit("材料不足或熔炉未解锁！")
	_refresh_smelting_tab()


func _on_collect_smelt_pressed(slot_idx: int) -> void:
	AudioManager.play_sfx("sfx_ui_click")
	if not SmeltingManager.collect_smelt(slot_idx):
		EventBus.toast_requested.emit("背包已满，请先清理空位再领取！")
	_refresh_smelting_tab()


func _on_start_incubation_pressed(egg_item_id: String) -> void:
	AudioManager.play_sfx("sfx_ui_click")
	if not PetManager.start_incubation(egg_item_id):
		EventBus.toast_requested.emit("孵化失败：背包中没有对应的怪物蛋！")
	_refresh_pet_tab()


func _on_collect_hatch_pressed() -> void:
	AudioManager.play_sfx("sfx_ui_click")
	var hatched_id: String = PetManager.collect_hatched_pet()
	if not hatched_id.is_empty():
		var pname: String = String(DataRegistry.get_pet(hatched_id).get("name", hatched_id))
		EventBus.toast_requested.emit("★ 孵化成功！获得跟宠【%s】！" % pname)
	_refresh_pet_tab()
