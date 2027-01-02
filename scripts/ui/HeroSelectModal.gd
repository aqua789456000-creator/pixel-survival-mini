extends Control
## 8-Hero Character Roster & Diverse Unlock Modal for 1280x720+ PC HD Viewport.
## Displays all 8 heroes in a crisp 2x4 grid with Nearest pixel portraits, base stats,
## unique passive perks, live unlock progress, and instant switch / coin buy / token exchange.

const PixelTheme = preload("res://scripts/ui/PixelTheme.gd")

signal modal_opened()
signal modal_closed()

var _title_label: Label = null
var _currency_label: Label = null
var _grid: GridContainer = null


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	visible = false
	_build_ui()
	EventBus.hero_changed.connect(_on_state_changed)
	EventBus.hero_unlocked.connect(_on_state_changed)
	EventBus.inventory_changed.connect(_on_inv_changed)


func _exit_tree() -> void:
	if EventBus.hero_changed.is_connected(_on_state_changed):
		EventBus.hero_changed.disconnect(_on_state_changed)
	if EventBus.hero_unlocked.is_connected(_on_state_changed):
		EventBus.hero_unlocked.disconnect(_on_state_changed)
	if EventBus.inventory_changed.is_connected(_on_inv_changed):
		EventBus.inventory_changed.disconnect(_on_inv_changed)


func open_modal() -> void:
	visible = true
	get_tree().set_meta("modal_open", true)
	_refresh_roster()
	modal_opened.emit()


func close_modal() -> void:
	if not visible:
		return
	visible = false
	get_tree().set_meta("modal_open", false)
	modal_closed.emit()


func is_open() -> bool:
	return visible


func _on_state_changed(_hero_id: String = "") -> void:
	if visible:
		_refresh_roster()


func _on_inv_changed() -> void:
	if visible:
		_refresh_roster()


func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.0, 0.0, 0.0, 0.70)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var frame := PanelContainer.new()
	frame.custom_minimum_size = Vector2(1204.0, 678.0)
	frame.add_theme_stylebox_override("panel", PixelTheme.make_panel_style(PixelTheme.COL_BG_DARK, PixelTheme.COL_GOLD, 3, 14, 10))
	center.add_child(frame)

	var root_vbox := VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 6)
	frame.add_child(root_vbox)

	# Header Row
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	root_vbox.add_child(header)

	_title_label = Label.new()
	_title_label.text = "★ 像素英雄殿堂 · 已解锁 2 / 8 ★"
	_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	PixelTheme.style_label(_title_label, 22, PixelTheme.COL_GOLD, 3)
	header.add_child(_title_label)

	_currency_label = Label.new()
	_currency_label.text = "像素币：20  |  生存币：0"
	PixelTheme.style_label(_currency_label, 17, PixelTheme.COL_CYAN, 2)
	header.add_child(_currency_label)

	var is_mobile: bool = OS.has_feature("mobile") or OS.get_name() == "Android"
	var btn_close := Button.new()
	btn_close.text = "  关闭  " if is_mobile else "关闭 [C/ESC]"
	btn_close.custom_minimum_size = Vector2(96.0 if is_mobile else 132.0, 38.0)
	PixelTheme.style_button(btn_close, PixelTheme.COL_DANGER, 16, Color("#542333"))
	btn_close.pressed.connect(func() -> void:
		AudioManager.play_sfx("sfx_ui_click")
		close_modal()
	)
	header.add_child(btn_close)

	var subtitle := Label.new()
	subtitle.text = "8位独立外观与被动英雄 · 解锁方式：初始免费 / 金币招募 / 击败草原与暗界Boss / 米菲任务 / 开宝箱 / 像素镇地下密室祭坛或生存币"
	PixelTheme.style_label(subtitle, 14, PixelTheme.COL_TEXT_MUTED, 2)
	root_vbox.add_child(subtitle)

	# 2-Column x 4-Row Crisp Hero Grid (fits all 8 cards cleanly on 1280x720!)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root_vbox.add_child(scroll)

	_grid = GridContainer.new()
	_grid.columns = 2
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("h_separation", 10)
	_grid.add_theme_constant_override("v_separation", 7)
	scroll.add_child(_grid)


func _refresh_roster() -> void:
	if not is_instance_valid(_grid):
		return
	for child in _grid.get_children():
		child.queue_free()

	var heroes: Array[Dictionary] = DataRegistry.get_hero_list_ordered()
	var unlocked_cnt: int = HeroManager.get_unlocked_count()
	var total_cnt: int = maxi(heroes.size(), 1)
	if is_instance_valid(_title_label):
		_title_label.text = "★ 像素英雄殿堂 · 已解锁 %d / %d ★" % [unlocked_cnt, total_cnt]
	if is_instance_valid(_currency_label):
		var tokens: int = InventoryManager.count_item("survival_token")
		_currency_label.text = "像素币：%d  |  生存币：%d  |  已开宝箱：%d" % [InventoryManager.coins, tokens, HeroManager.chests_opened_count]

	for def in heroes:
		_grid.add_child(_build_hero_card(def))


func _build_hero_card(def: Dictionary) -> Control:
	var hid: String = String(def.get("id", ""))
	var unlocked: bool = HeroManager.is_unlocked(hid)
	var is_active: bool = (HeroManager.get_active_hero_id() == hid)
	var accent_col := Color(String(def.get("accent_color", "#41a6f6")))

	var border_col: Color = PixelTheme.COL_SUCCESS if is_active else (accent_col if unlocked else Color("#4a4a68"))
	var bg_col: Color = Color("#1e3130") if is_active else (Color("#1d1a2e") if unlocked else Color("#151322"))

	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.custom_minimum_size = Vector2(572.0, 126.0)
	card.add_theme_stylebox_override("panel", PixelTheme.make_panel_style(bg_col, border_col, 3 if is_active else 2, 10, 6))

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 10)
	card.add_child(hbox)

	# Left: Crisp 56x56 Nearest Pixel Portrait Frame
	var portrait_box := Panel.new()
	portrait_box.custom_minimum_size = Vector2(68.0, 74.0)
	portrait_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	portrait_box.add_theme_stylebox_override("panel", PixelTheme.make_panel_style(Color("#12101e"), accent_col if unlocked else Color("#3a3a54"), 2, 0, 0))
	hbox.add_child(portrait_box)

	var tr := TextureRect.new()
	tr.position = Vector2(6.0, 9.0)
	tr.size = Vector2(56.0, 56.0)
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var sheet_tex: Texture2D = DataRegistry.load_texture(String(def.get("sprite_sheet", "")))
	if sheet_tex != null:
		var atlas := AtlasTexture.new()
		atlas.atlas = sheet_tex
		atlas.region = Rect2(0.0, 0.0, 32.0, 32.0)
		tr.texture = atlas
	if not unlocked:
		tr.modulate = Color(0.55, 0.58, 0.68, 0.94)
	portrait_box.add_child(tr)

	# Middle: Name, Base Stats, Perk & Unlock Info
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.alignment = BoxContainer.ALIGNMENT_CENTER
	info.add_theme_constant_override("separation", 2)
	hbox.add_child(info)

	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 8)
	info.add_child(name_row)

	var name_lbl := Label.new()
	name_lbl.text = "%s · %s" % [String(def.get("name", hid)), String(def.get("title", ""))]
	PixelTheme.style_label(name_lbl, 17, Color.WHITE if unlocked else Color("#b6bcd4"), 2)
	name_row.add_child(name_lbl)

	if is_active:
		var active_tag := Label.new()
		active_tag.text = "[当前出战]"
		PixelTheme.style_label(active_tag, 14, PixelTheme.COL_SUCCESS, 2)
		name_row.add_child(active_tag)

	var stats_lbl := Label.new()
	stats_lbl.text = "HP:%d  MP:%d  耐力:%d  攻:+%d  防:+%d" % [
		int(def.get("base_hp", 5)),
		int(def.get("base_mp", 5)),
		int(def.get("base_stamina", 5)),
		int(def.get("atk_bonus", 0)),
		int(def.get("def_bonus", 0))
	]
	PixelTheme.style_label(stats_lbl, 15, PixelTheme.COL_CYAN, 2)
	info.add_child(stats_lbl)

	var perk_lbl := Label.new()
	perk_lbl.text = "天赋：%s" % String(def.get("perk_desc", ""))
	perk_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	PixelTheme.style_label(perk_lbl, 13, Color("#ffe39e"), 2)
	info.add_child(perk_lbl)

	var unlock_lbl := Label.new()
	if unlocked:
		unlock_lbl.text = "已解锁 · %s" % String(def.get("unlock_desc", ""))
		PixelTheme.style_label(unlock_lbl, 12, Color("#8ce8a4"), 2)
	else:
		unlock_lbl.text = "条件：%s" % HeroManager.get_unlock_progress_text(hid)
		PixelTheme.style_label(unlock_lbl, 12, Color("#ff9f7f"), 2)
	unlock_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	info.add_child(unlock_lbl)

	# Right: Action Button
	var act_col := VBoxContainer.new()
	act_col.alignment = BoxContainer.ALIGNMENT_CENTER
	act_col.custom_minimum_size = Vector2(108.0, 0.0)
	hbox.add_child(act_col)

	var utype: String = String(def.get("unlock_type", ""))
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(106.0, 40.0)
	if is_active:
		btn.text = "出战中"
		btn.disabled = true
		PixelTheme.style_button(btn, PixelTheme.COL_SUCCESS, 16, Color("#245939"))
	elif unlocked:
		btn.text = "切换出战"
		PixelTheme.style_button(btn, PixelTheme.COL_CYAN, 16, Color("#224963"))
		btn.pressed.connect(func() -> void:
			AudioManager.play_sfx("sfx_pickup")
			HeroManager.select_hero(hid)
			EventBus.toast_requested.emit("★ 已切换出战人物：【%s】！" % String(def.get("name", hid)))
			_refresh_roster()
		)
	elif utype == "coins":
		var cost: int = int(def.get("unlock_cost", 180))
		btn.text = "%d币招募" % cost
		var can_buy: bool = InventoryManager.coins >= cost
		PixelTheme.style_button(btn, PixelTheme.COL_GOLD if can_buy else Color("#666882"), 15, Color("#57431e") if can_buy else Color("#28263a"))
		btn.pressed.connect(func() -> void:
			var res: Dictionary = HeroManager.buy_hero_with_coins(hid)
			if bool(res.get("ok", false)):
				EventBus.toast_requested.emit("★ %s" % String(res.get("message", "")))
			else:
				AudioManager.play_sfx("sfx_craft_fail")
				EventBus.toast_requested.emit(String(res.get("message", "")))
			_refresh_roster()
		)
	elif utype == "secret_or_token":
		var tok_cost: int = int(def.get("unlock_token_cost", 2))
		var have_tok: int = InventoryManager.count_item("survival_token")
		btn.text = "%d生存币换" % tok_cost
		var can_ex: bool = have_tok >= tok_cost
		PixelTheme.style_button(btn, PixelTheme.COL_CYAN if can_ex else Color("#666882"), 14, Color("#1f4e5c") if can_ex else Color("#28263a"))
		btn.pressed.connect(func() -> void:
			var res: Dictionary = HeroManager.unlock_hero_with_tokens(hid)
			if bool(res.get("ok", false)):
				EventBus.toast_requested.emit("★ %s" % String(res.get("message", "")))
			else:
				AudioManager.play_sfx("sfx_craft_fail")
				EventBus.toast_requested.emit("可去像素镇地下密室找影忍秘坛，或攒 2 枚生存币兑换！")
			_refresh_roster()
		)
	else:
		btn.text = "未解锁"
		btn.disabled = true
		PixelTheme.style_button(btn, Color("#5a5d75"), 15, Color("#242236"))
	act_col.add_child(btn)

	return card
