extends Control
## Authentic Pixel Survival Game 2 Portal Gatekeeper World Selector Modal (1280x720 HD).
## Lets players switch Pixel Town's active Portal destination (or teleport immediately) across
## Exploration Zones, Combat Arena, and Day/Night Survival Mode.

const PixelTheme = preload("res://scripts/ui/PixelTheme.gd")

signal modal_opened()
signal modal_closed()

const WORLD_CATALOG: Array = [
	{
		"id": "grasslands",
		"tag": "探索地图 · 新手推荐",
		"name": "翠绿草原 · Grasslands",
		"desc": "粉红/绿史莱姆、草原甲虫、飞火球、木乃伊与铜矿脉。东端驻守【草原霸王龙 Rexy】与免费秘境宝箱！",
		"tex": "res://assets/sprites/portal_grass.png",
		"accent": Color("#63c74d")
	},
	{
		"id": "darklands",
		"tag": "高危探索 · 进阶讨伐",
		"name": "剧毒暗界 · Darklands",
		"desc": "遍布毒液史莱姆、枯毒木与铁矿。右侧擂台迎战【剧毒史莱姆王】，收集毒牙打造剧毒刃与暗影锭！",
		"tex": "res://assets/sprites/portal_dark.png",
		"accent": Color("#c2599a")
	},
	{
		"id": "arena",
		"tag": "竞技战斗 · 60秒怪潮",
		"name": "烈焰竞技场 · Flame Arena",
		"desc": "迎战 3 波递进怪物潮，60 秒后【烈焰魔王】降临！击败必掉火焰宝石与毒液蛋，锻造烈焰大剑！",
		"tex": "res://assets/sprites/portal_arena.png",
		"accent": Color("#e43b44")
	},
	{
		"id": "survival",
		"tag": "昼夜生存 · 塔防保卫",
		"name": "昼夜生存战 · Survival Mode",
		"desc": "白天 35s 采集并搭建木墙、地刺与自动弩塔；夜晚 35s 坚守双侧怪潮，撑过黎明赢取像素币与生存币！",
		"tex": "res://assets/sprites/portal_survival.png",
		"accent": Color("#4fd1ff")
	}
]

var _cards_box: VBoxContainer = null
var _active_dest_lbl: Label = null


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	visible = false
	_build_ui()


func open_modal() -> void:
	visible = true
	get_tree().set_meta("modal_open", true)
	_refresh_cards()
	modal_opened.emit()


func close_modal() -> void:
	if not visible:
		return
	visible = false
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
	frame.custom_minimum_size = Vector2(920.0, 580.0)
	frame.add_theme_stylebox_override("panel", PixelTheme.make_panel_style(PixelTheme.COL_BG_DARK, PixelTheme.COL_CYAN, 3, 18, 14))
	center.add_child(frame)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	frame.add_child(vbox)

	# Header
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	vbox.add_child(header)

	var title := Label.new()
	title.text = "★ 传送门守卫 · 世界目的地选择 ★"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	PixelTheme.style_label(title, 24, PixelTheme.COL_GOLD, 3)
	header.add_child(title)

	_active_dest_lbl = Label.new()
	_active_dest_lbl.text = "当前传送门：翠绿草原"
	PixelTheme.style_label(_active_dest_lbl, 18, PixelTheme.COL_CYAN, 2)
	header.add_child(_active_dest_lbl)

	var close_btn := Button.new()
	close_btn.text = "  X  "
	close_btn.custom_minimum_size = Vector2(52.0, 40.0)
	PixelTheme.style_button(close_btn, PixelTheme.COL_DANGER, 18, Color("#5a2433"))
	close_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("sfx_ui_click")
		close_modal()
	)
	header.add_child(close_btn)

	var hint := Label.new()
	hint.text = "提示：点击【激活传送门】将切换像素镇右侧传送门的目的地；也可点击【立即传送】直接出发！"
	PixelTheme.style_label(hint, 16, PixelTheme.COL_TEXT_MUTED, 2)
	vbox.add_child(hint)

	_cards_box = VBoxContainer.new()
	_cards_box.add_theme_constant_override("separation", 10)
	_cards_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(_cards_box)


func _refresh_cards() -> void:
	if not is_instance_valid(_cards_box):
		return
	var cur_dest: String = EventBus.active_portal_map
	if is_instance_valid(_active_dest_lbl):
		_active_dest_lbl.text = "当前传送门：%s" % PixelTheme.get_map_display_name(cur_dest)

	for c in _cards_box.get_children():
		c.queue_free()

	for entry in WORLD_CATALOG:
		var wid: String = String(entry["id"])
		var is_active: bool = (wid == cur_dest)
		var accent: Color = entry["accent"]

		var card := PanelContainer.new()
		card.size_flags_vertical = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", PixelTheme.make_panel_style(
			Color("#232a45") if is_active else PixelTheme.COL_BG_PANEL,
			PixelTheme.COL_GOLD if is_active else accent,
			3 if is_active else 2,
			14,
			10
		))
		_cards_box.add_child(card)

		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 14)
		hbox.alignment = BoxContainer.ALIGNMENT_CENTER
		card.add_child(hbox)

		# Portal pixel icon
		var icon_frame := Panel.new()
		icon_frame.custom_minimum_size = Vector2(64.0, 74.0)
		icon_frame.add_theme_stylebox_override("panel", PixelTheme.make_panel_style(PixelTheme.COL_BG_DARK, accent, 2, 0, 0))
		hbox.add_child(icon_frame)

		var tex: Texture2D = DataRegistry.load_texture(String(entry["tex"]))
		if tex != null:
			var tr := TextureRect.new()
			tr.texture = tex
			tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			tr.position = Vector2(6.0, 5.0)
			tr.size = Vector2(52.0, 64.0)
			icon_frame.add_child(tr)

		# World details
		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_theme_constant_override("separation", 4)
		hbox.add_child(info)

		var title_row := HBoxContainer.new()
		title_row.add_theme_constant_override("separation", 10)
		info.add_child(title_row)

		var nm := Label.new()
		nm.text = String(entry["name"])
		PixelTheme.style_label(nm, 21, PixelTheme.COL_GOLD if is_active else Color.WHITE, 3)
		title_row.add_child(nm)

		var tag := Label.new()
		tag.text = "[%s]%s" % [String(entry["tag"]), ("  ★已激活" if is_active else "")]
		PixelTheme.style_label(tag, 15, accent if not is_active else PixelTheme.COL_SUCCESS, 2)
		title_row.add_child(tag)

		var desc := Label.new()
		desc.text = String(entry["desc"])
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		PixelTheme.style_label(desc, 16, PixelTheme.COL_TEXT_MUTED, 0)
		info.add_child(desc)

		# Action buttons
		var btns := VBoxContainer.new()
		btns.add_theme_constant_override("separation", 6)
		btns.alignment = BoxContainer.ALIGNMENT_CENTER
		hbox.add_child(btns)

		var btn_set := Button.new()
		btn_set.text = "★ 当前传送门" if is_active else "激活传送门"
		btn_set.disabled = is_active
		btn_set.custom_minimum_size = Vector2(148.0, 38.0)
		PixelTheme.style_button(btn_set, PixelTheme.COL_GOLD if not is_active else PixelTheme.COL_SUCCESS, 16, Color("#3a4466") if not is_active else Color("#244735"))
		btn_set.pressed.connect(func() -> void:
			AudioManager.play_sfx("sfx_pickup")
			EventBus.set_active_portal_map(wid)
			EventBus.toast_requested.emit("★ 像素镇传送门已切换为【%s】！" % PixelTheme.get_map_display_name(wid))
			close_modal()
		)
		btns.add_child(btn_set)

		var btn_go := Button.new()
		btn_go.text = "立即传送 →"
		btn_go.custom_minimum_size = Vector2(148.0, 38.0)
		PixelTheme.style_button(btn_go, accent, 16, Color("#265c42"))
		btn_go.pressed.connect(func() -> void:
			AudioManager.play_sfx("sfx_ui_click")
			EventBus.set_active_portal_map(wid)
			close_modal()
			EventBus.scene_change_requested.emit(wid)
		)
		btns.add_child(btn_go)
