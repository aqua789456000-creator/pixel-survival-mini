extends Control
## NPC Quest Dialog (Brutus, Miffie, Furnace Gatekeeper) & Two-Column Buy/Sell Shop Modal (Merchant) for 1280x720+ HD.

const PixelTheme = preload("res://scripts/ui/PixelTheme.gd")

signal modal_opened()
signal modal_closed()

const NPC_PORTRAITS: Dictionary = {
	"npc_guide": "res://assets/sprites/npc_guide.png",
	"npc_miffie": "res://assets/sprites/npc_miffie.png",
	"npc_gatekeeper": "res://assets/sprites/npc_gatekeeper.png",
	"npc_merchant": "res://assets/sprites/npc_merchant.png"
}

var _current_npc_id: String = ""
var _portrait_host: Control = null
var _npc_name_lbl: Label = null
var _coins_lbl: Label = null

var _quest_view: VBoxContainer = null
var _quest_title_lbl: Label = null
var _quest_body_lbl: Label = null
var _quest_progress_lbl: Label = null
var _quest_reward_lbl: Label = null
var _quest_action_btn: Button = null

var _shop_view: VBoxContainer = null
var _shop_greeting_lbl: Label = null
var _buy_list: VBoxContainer = null
var _sell_list: VBoxContainer = null


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	visible = false
	_build_ui()
	EventBus.npc_interacted.connect(_on_npc_interacted)
	EventBus.inventory_changed.connect(_on_state_changed)
	EventBus.quest_updated.connect(_on_quest_updated)


func _exit_tree() -> void:
	if EventBus.npc_interacted.is_connected(_on_npc_interacted):
		EventBus.npc_interacted.disconnect(_on_npc_interacted)
	if EventBus.inventory_changed.is_connected(_on_state_changed):
		EventBus.inventory_changed.disconnect(_on_state_changed)
	if EventBus.quest_updated.is_connected(_on_quest_updated):
		EventBus.quest_updated.disconnect(_on_quest_updated)


func open_for_npc(npc_id: String) -> void:
	_current_npc_id = npc_id
	visible = true
	get_tree().set_meta("modal_open", true)
	_refresh_dialog()
	modal_opened.emit()


func close_modal() -> void:
	if not visible:
		return
	visible = false
	_current_npc_id = ""
	get_tree().set_meta("modal_open", false)
	modal_closed.emit()


func is_open() -> bool:
	return visible


func _on_npc_interacted(npc_id: String) -> void:
	open_for_npc(npc_id)


func _on_state_changed() -> void:
	if visible:
		_refresh_dialog()


func _on_quest_updated(_qid: String, _st: String) -> void:
	if visible:
		_refresh_dialog()


func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.0, 0.0, 0.0, 0.64)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var frame := PanelContainer.new()
	frame.custom_minimum_size = Vector2(960.0, 580.0)
	frame.add_theme_stylebox_override("panel", PixelTheme.make_panel_style(PixelTheme.COL_BG_DARK, PixelTheme.COL_GOLD, 3, 18, 14))
	center.add_child(frame)

	var root_vbox := VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 12)
	frame.add_child(root_vbox)

	# Header
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 14)
	header.alignment = BoxContainer.ALIGNMENT_CENTER
	root_vbox.add_child(header)

	var p_frame := Panel.new()
	p_frame.custom_minimum_size = Vector2(64.0, 64.0)
	p_frame.add_theme_stylebox_override("panel", PixelTheme.make_panel_style(PixelTheme.COL_BG_MID, PixelTheme.COL_BORDER_LIGHT, 2, 0, 0))
	header.add_child(p_frame)

	_portrait_host = Control.new()
	_portrait_host.position = Vector2(4.0, 4.0)
	_portrait_host.size = Vector2(56.0, 56.0)
	p_frame.add_child(_portrait_host)

	_npc_name_lbl = Label.new()
	_npc_name_lbl.text = "NPC"
	_npc_name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	PixelTheme.style_label(_npc_name_lbl, 24, PixelTheme.COL_GOLD, 3)
	header.add_child(_npc_name_lbl)

	_coins_lbl = Label.new()
	_coins_lbl.text = "像素币: 20"
	PixelTheme.style_label(_coins_lbl, 19, PixelTheme.COL_GOLD, 3)
	header.add_child(_coins_lbl)

	var close_btn := Button.new()
	close_btn.text = "  X  "
	close_btn.custom_minimum_size = Vector2(52.0, 42.0)
	PixelTheme.style_button(close_btn, PixelTheme.COL_DANGER, 18, Color("#5a2433"))
	close_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("sfx_ui_click")
		close_modal()
	)
	header.add_child(close_btn)

	# Quest View
	_quest_view = VBoxContainer.new()
	_quest_view.add_theme_constant_override("separation", 12)
	_quest_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_vbox.add_child(_quest_view)

	_quest_title_lbl = Label.new()
	_quest_title_lbl.text = "任务标题"
	PixelTheme.style_label(_quest_title_lbl, 22, PixelTheme.COL_CYAN, 3)
	_quest_view.add_child(_quest_title_lbl)

	var dialog_panel := PanelContainer.new()
	dialog_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	dialog_panel.add_theme_stylebox_override("panel", PixelTheme.make_panel_style(PixelTheme.COL_BG_PANEL, PixelTheme.COL_BORDER, 2, 16, 14))
	_quest_view.add_child(dialog_panel)

	var dialog_vbox := VBoxContainer.new()
	dialog_vbox.add_theme_constant_override("separation", 14)
	dialog_panel.add_child(dialog_vbox)

	_quest_body_lbl = Label.new()
	_quest_body_lbl.text = ""
	_quest_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_quest_body_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	PixelTheme.style_label(_quest_body_lbl, 20, PixelTheme.COL_TEXT, 2)
	dialog_vbox.add_child(_quest_body_lbl)

	_quest_progress_lbl = Label.new()
	_quest_progress_lbl.text = ""
	PixelTheme.style_label(_quest_progress_lbl, 19, PixelTheme.COL_GOLD, 2)
	dialog_vbox.add_child(_quest_progress_lbl)

	_quest_reward_lbl = Label.new()
	_quest_reward_lbl.text = ""
	PixelTheme.style_label(_quest_reward_lbl, 19, PixelTheme.COL_SUCCESS, 2)
	dialog_vbox.add_child(_quest_reward_lbl)

	var q_btn_row := HBoxContainer.new()
	q_btn_row.alignment = BoxContainer.ALIGNMENT_END
	q_btn_row.add_theme_constant_override("separation", 12)
	_quest_view.add_child(q_btn_row)

	_quest_action_btn = Button.new()
	_quest_action_btn.text = "接受任务"
	_quest_action_btn.custom_minimum_size = Vector2(240.0, 50.0)
	PixelTheme.style_button(_quest_action_btn, PixelTheme.COL_GOLD, 20, Color("#2f6e49"))
	_quest_action_btn.pressed.connect(_on_quest_action_pressed)
	q_btn_row.add_child(_quest_action_btn)

	var q_close := Button.new()
	q_close.text = "暂不对话"
	q_close.custom_minimum_size = Vector2(140.0, 50.0)
	PixelTheme.style_button(q_close, PixelTheme.COL_BORDER_LIGHT, 19)
	q_close.pressed.connect(func() -> void:
		AudioManager.play_sfx("sfx_ui_click")
		close_modal()
	)
	q_btn_row.add_child(q_close)

	# Shop View
	_shop_view = VBoxContainer.new()
	_shop_view.visible = false
	_shop_view.add_theme_constant_override("separation", 10)
	_shop_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_vbox.add_child(_shop_view)

	_shop_greeting_lbl = Label.new()
	_shop_greeting_lbl.text = ""
	_shop_greeting_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	PixelTheme.style_label(_shop_greeting_lbl, 17, PixelTheme.COL_TEXT_MUTED, 2)
	_shop_view.add_child(_shop_greeting_lbl)

	var shop_cols := HBoxContainer.new()
	shop_cols.add_theme_constant_override("separation", 12)
	shop_cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_shop_view.add_child(shop_cols)

	# Buy Column
	var buy_panel := PanelContainer.new()
	buy_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	buy_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	buy_panel.add_theme_stylebox_override("panel", PixelTheme.make_panel_style(PixelTheme.COL_BG_PANEL, PixelTheme.COL_BORDER, 2, 10, 8))
	shop_cols.add_child(buy_panel)

	var buy_vbox := VBoxContainer.new()
	buy_vbox.add_theme_constant_override("separation", 8)
	buy_panel.add_child(buy_vbox)

	var buy_hdr := Label.new()
	buy_hdr.text = "【购买商品 · 钥匙/卷轴/蛋/装备】"
	buy_hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	PixelTheme.style_label(buy_hdr, 18, PixelTheme.COL_SUCCESS, 2)
	buy_vbox.add_child(buy_hdr)

	var buy_scroll := ScrollContainer.new()
	buy_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	buy_vbox.add_child(buy_scroll)

	_buy_list = VBoxContainer.new()
	_buy_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_buy_list.add_theme_constant_override("separation", 6)
	buy_scroll.add_child(_buy_list)

	# Sell Column
	var sell_panel := PanelContainer.new()
	sell_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sell_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sell_panel.add_theme_stylebox_override("panel", PixelTheme.make_panel_style(PixelTheme.COL_BG_PANEL, PixelTheme.COL_BORDER, 2, 10, 8))
	shop_cols.add_child(sell_panel)

	var sell_vbox := VBoxContainer.new()
	sell_vbox.add_theme_constant_override("separation", 8)
	sell_panel.add_child(sell_vbox)

	var sell_hdr := Label.new()
	sell_hdr.text = "【出售背包物品】"
	sell_hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	PixelTheme.style_label(sell_hdr, 18, PixelTheme.COL_GOLD, 2)
	sell_vbox.add_child(sell_hdr)

	var sell_scroll := ScrollContainer.new()
	sell_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sell_vbox.add_child(sell_scroll)

	_sell_list = VBoxContainer.new()
	_sell_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sell_list.add_theme_constant_override("separation", 6)
	sell_scroll.add_child(_sell_list)


func _refresh_dialog() -> void:
	_coins_lbl.text = "像素币: %d" % InventoryManager.coins
	_populate_npc_portrait(_current_npc_id)

	if _current_npc_id == "npc_merchant":
		_quest_view.visible = false
		_shop_view.visible = true
		_refresh_shop()
	else:
		_quest_view.visible = true
		_shop_view.visible = false
		_refresh_quest()


func _populate_npc_portrait(npc_id: String) -> void:
	for c in _portrait_host.get_children():
		c.queue_free()
	var tex_path: String = String(NPC_PORTRAITS.get(npc_id, ""))
	var tex: Texture2D = DataRegistry.load_texture(tex_path)
	if tex != null:
		var tr := TextureRect.new()
		tr.texture = tex
		tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.size = Vector2(56.0, 56.0)
		_portrait_host.add_child(tr)
	else:
		var cr := ColorRect.new()
		cr.size = Vector2(56.0, 56.0)
		cr.color = PixelTheme.COL_GOLD
		_portrait_host.add_child(cr)


func _refresh_quest() -> void:
	var q: Dictionary = QuestManager.get_quest_for_npc(_current_npc_id)
	if q.is_empty():
		_npc_name_lbl.text = _current_npc_id
		_quest_title_lbl.text = "暂无任务"
		_quest_body_lbl.text = "祝你在像素世界旅途顺利！"
		_quest_progress_lbl.text = ""
		_quest_reward_lbl.text = ""
		_quest_action_btn.visible = false
		return

	var qid: String = String(q.get("id", ""))
	var st: String = QuestManager.get_quest_state(qid)
	var req_id: String = String(q.get("require_item", ""))
	var req_cnt: int = int(q.get("require_count", 1))
	var have_cnt: int = InventoryManager.count_item(req_id)

	_npc_name_lbl.text = String(q.get("npc_name", _current_npc_id))
	_quest_title_lbl.text = "任务：%s" % String(q.get("title", qid))

	if st == "not_started":
		_quest_body_lbl.text = String(q.get("intro_text", ""))
	elif st == "active":
		_quest_body_lbl.text = String(q.get("active_text", ""))
	else:
		_quest_body_lbl.text = String(q.get("completed_text", ""))

	var req_name: String = PixelTheme.get_item_display_name(req_id)
	_quest_progress_lbl.text = "目标：【%s】  %d / %d" % [req_name, mini(have_cnt, req_cnt), req_cnt]

	var reward_parts: Array[String] = []
	var reward_coins: int = int(q.get("reward_coins", 0))
	if reward_coins > 0:
		reward_parts.append("%d 像素币" % reward_coins)
	for ri in q.get("reward_items", []):
		reward_parts.append("%s x%d" % [PixelTheme.get_item_display_name(String(ri.get("item_id", ""))), int(ri.get("count", 1))])
	_quest_reward_lbl.text = "奖励：%s" % " + ".join(reward_parts)

	if st == "not_started":
		_quest_action_btn.visible = true
		_quest_action_btn.disabled = false
		_quest_action_btn.text = "接受任务"
		PixelTheme.style_button(_quest_action_btn, PixelTheme.COL_GOLD, 20, Color("#2f6e49"))
	elif st == "active":
		_quest_action_btn.visible = true
		var can_done: bool = QuestManager.can_complete_quest(qid)
		_quest_action_btn.disabled = not can_done
		_quest_action_btn.text = "交付任务（领取奖励）" if can_done else "材料尚未凑齐"
		PixelTheme.style_button(_quest_action_btn, PixelTheme.COL_SUCCESS if can_done else PixelTheme.COL_BORDER, 20, Color("#2f6e49") if can_done else PixelTheme.COL_BTN_DISABLED)
	else:
		_quest_action_btn.visible = false
		_quest_progress_lbl.text = "✓ 任务已完成！"


func _on_quest_action_pressed() -> void:
	AudioManager.play_sfx("sfx_ui_click")
	var q: Dictionary = QuestManager.get_quest_for_npc(_current_npc_id)
	if q.is_empty():
		return
	var qid: String = String(q.get("id", ""))
	var st: String = QuestManager.get_quest_state(qid)
	if st == "not_started":
		QuestManager.accept_quest(qid)
		_refresh_quest()
	elif st == "active":
		var res: Dictionary = QuestManager.try_complete_quest(qid)
		var msg: String = String(res.get("message", ""))
		if not msg.is_empty():
			EventBus.toast_requested.emit(msg)
		_refresh_quest()


func _refresh_shop() -> void:
	var cfg: Dictionary = DataRegistry.get_shop_config()
	_npc_name_lbl.text = String(cfg.get("npc_name", "杂货商人"))
	_shop_greeting_lbl.text = String(cfg.get("greeting", "欢迎光临！"))

	for child in _buy_list.get_children():
		child.queue_free()
	var stock: Array = cfg.get("stock", [])
	for raw_id in stock:
		var item_id: String = String(raw_id)
		var item_def: Dictionary = DataRegistry.get_item(item_id)
		if item_def.is_empty():
			continue
		var price: int = int(item_def.get("buy_price", 0))
		var row := _make_shop_row(
			item_id,
			"%s (%d币)" % [String(item_def.get("name", item_id)), price],
			"购买",
			InventoryManager.coins >= price,
			_on_buy_item_clicked.bind(item_id)
		)
		_buy_list.add_child(row)

	for child in _sell_list.get_children():
		child.queue_free()
	var counts: Dictionary = {}
	for i in range(InventoryManager.TOTAL_SLOTS):
		var slot: Dictionary = InventoryManager.get_slot(i)
		var iid: String = String(slot.get("item_id", ""))
		if iid.is_empty():
			continue
		var sell_p: int = int(DataRegistry.get_item(iid).get("sell_price", 0))
		if sell_p <= 0:
			continue
		counts[iid] = int(counts.get(iid, 0)) + int(slot.get("count", 1))

	if counts.is_empty():
		var empty_lbl := Label.new()
		empty_lbl.text = "背包暂无可售物品"
		empty_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		PixelTheme.style_label(empty_lbl, 17, PixelTheme.COL_TEXT_MUTED, 2)
		_sell_list.add_child(empty_lbl)
	else:
		for iid in counts.keys():
			var item_def: Dictionary = DataRegistry.get_item(String(iid))
			var sell_p: int = int(item_def.get("sell_price", 0))
			var cnt: int = int(counts[iid])
			var row := _make_shop_row(
				String(iid),
				"%s x%d (+%d币)" % [String(item_def.get("name", iid)), cnt, sell_p],
				"卖 1",
				true,
				_on_sell_item_clicked.bind(String(iid))
			)
			_sell_list.add_child(row)


func _make_shop_row(item_id: String, label_text: String, btn_text: String, enabled: bool, callback: Callable) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", PixelTheme.make_panel_style(PixelTheme.COL_BG_DARK, PixelTheme.COL_BORDER, 2, 8, 6))

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 10)
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	panel.add_child(hbox)

	var icon_box := Control.new()
	icon_box.custom_minimum_size = Vector2(36.0, 36.0)
	PixelTheme.populate_item_icon(icon_box, item_id, 36)
	hbox.add_child(icon_box)

	var lbl := Label.new()
	lbl.text = label_text
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.clip_text = true
	PixelTheme.style_label(lbl, 17, PixelTheme.COL_TEXT, 2)
	hbox.add_child(lbl)

	var btn := Button.new()
	btn.text = btn_text
	btn.disabled = not enabled
	btn.custom_minimum_size = Vector2(76.0, 36.0)
	PixelTheme.style_button(btn, PixelTheme.COL_GOLD if enabled else PixelTheme.COL_BORDER, 16)
	btn.pressed.connect(callback)
	hbox.add_child(btn)

	return panel


func _on_buy_item_clicked(item_id: String) -> void:
	AudioManager.play_sfx("sfx_ui_click")
	if InventoryManager.buy_item(item_id, 1):
		EventBus.toast_requested.emit("购买了【%s】" % PixelTheme.get_item_display_name(item_id))
	else:
		EventBus.toast_requested.emit("像素币不足或背包已满！")
	_refresh_shop()


func _on_sell_item_clicked(item_id: String) -> void:
	AudioManager.play_sfx("sfx_ui_click")
	var sell_p: int = int(DataRegistry.get_item(item_id).get("sell_price", 0))
	if InventoryManager.sell_item(item_id, 1):
		EventBus.toast_requested.emit("售出【%s】+%d 像素币" % [PixelTheme.get_item_display_name(item_id), sell_p])
	_refresh_shop()
