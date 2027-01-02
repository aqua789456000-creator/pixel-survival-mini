extends Control
## Pause, Save, Load, Return to Town, and Reset New Game menu for 1280x720+ HD viewport.

const PixelTheme = preload("res://scripts/ui/PixelTheme.gd")

signal modal_opened()
signal modal_closed()

var _btn_load: Button = null
var _status_label: Label = null


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	visible = false
	_build_ui()


func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.0, 0.0, 0.0, 0.64)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var frame := PanelContainer.new()
	frame.custom_minimum_size = Vector2(460.0, 456.0)
	frame.add_theme_stylebox_override("panel", PixelTheme.make_panel_style(PixelTheme.COL_BG_DARK, PixelTheme.COL_GOLD, 3, 24, 20))
	center.add_child(frame)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	frame.add_child(vbox)

	var title := Label.new()
	title.text = "★ 暂停与存档菜单 ★"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	PixelTheme.style_label(title, 24, PixelTheme.COL_GOLD, 3)
	vbox.add_child(title)

	_status_label = Label.new()
	_status_label.text = ""
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	PixelTheme.style_label(_status_label, 17, PixelTheme.COL_TEXT_MUTED, 2)
	vbox.add_child(_status_label)

	var btn_resume := Button.new()
	btn_resume.text = "继续游戏"
	btn_resume.custom_minimum_size = Vector2(390.0, 52.0)
	PixelTheme.style_button(btn_resume, PixelTheme.COL_SUCCESS, 20, Color("#245939"))
	btn_resume.pressed.connect(_on_resume_pressed)
	vbox.add_child(btn_resume)

	var btn_save := Button.new()
	btn_save.text = "保存进度"
	btn_save.custom_minimum_size = Vector2(390.0, 52.0)
	PixelTheme.style_button(btn_save, PixelTheme.COL_GOLD, 20)
	btn_save.pressed.connect(_on_save_pressed)
	vbox.add_child(btn_save)

	_btn_load = Button.new()
	_btn_load.text = "读取存档"
	_btn_load.custom_minimum_size = Vector2(390.0, 52.0)
	PixelTheme.style_button(_btn_load, PixelTheme.COL_BORDER_LIGHT, 20)
	_btn_load.pressed.connect(_on_load_pressed)
	vbox.add_child(_btn_load)

	var btn_town := Button.new()
	btn_town.text = "立即回像素镇"
	btn_town.custom_minimum_size = Vector2(390.0, 52.0)
	PixelTheme.style_button(btn_town, PixelTheme.COL_CYAN, 20, Color("#224963"))
	btn_town.pressed.connect(_on_return_town_pressed)
	vbox.add_child(btn_town)

	var btn_reset := Button.new()
	btn_reset.text = "重置新档"
	btn_reset.custom_minimum_size = Vector2(390.0, 52.0)
	PixelTheme.style_button(btn_reset, PixelTheme.COL_DANGER, 20, Color("#572432"))
	btn_reset.pressed.connect(_on_reset_pressed)
	vbox.add_child(btn_reset)


func open_modal() -> void:
	visible = true
	get_tree().set_meta("modal_open", true)
	_refresh_state()
	modal_opened.emit()


func close_modal() -> void:
	if not visible:
		return
	visible = false
	get_tree().set_meta("modal_open", false)
	modal_closed.emit()


func is_open() -> bool:
	return visible


func _refresh_state() -> void:
	var has_file: bool = SaveManager.has_save()
	if is_instance_valid(_btn_load):
		_btn_load.disabled = not has_file
	if is_instance_valid(_status_label):
		var map_nm: String = PixelTheme.get_map_display_name(SaveManager.current_map)
		_status_label.text = "当前：%s  |  %s" % [map_nm, "已有存档" if has_file else "暂无存档"]


func _sync_player_hp_before_save() -> void:
	var players: Array = get_tree().get_nodes_in_group("player")
	if not players.is_empty():
		var p: Node = players[0]
		if "current_hp" in p:
			SaveManager.player_hp = int(p.current_hp)


func _on_resume_pressed() -> void:
	AudioManager.play_sfx("sfx_ui_click")
	close_modal()


func _on_save_pressed() -> void:
	AudioManager.play_sfx("sfx_ui_click")
	_sync_player_hp_before_save()
	var ok: bool = SaveManager.save_game()
	if ok:
		EventBus.toast_requested.emit("★ 游戏进度已保存！")
	else:
		EventBus.toast_requested.emit("保存失败，请稍后重试")
	_refresh_state()


func _on_load_pressed() -> void:
	AudioManager.play_sfx("sfx_ui_click")
	if not SaveManager.has_save():
		EventBus.toast_requested.emit("没有可读取的存档")
		return
	var ok: bool = SaveManager.load_game()
	close_modal()
	if ok:
		EventBus.toast_requested.emit("已读取存档进度！")
		EventBus.scene_change_requested.emit(SaveManager.current_map)
	else:
		EventBus.toast_requested.emit("存档读取失败")


func _on_return_town_pressed() -> void:
	AudioManager.play_sfx("sfx_ui_click")
	close_modal()
	EventBus.scene_change_requested.emit("pixel_town")


func _on_reset_pressed() -> void:
	AudioManager.play_sfx("sfx_ui_click")
	SaveManager.delete_save()
	InventoryManager.reset_to_starter()
	QuestManager.reset_quests()
	SmeltingManager.reset_smelting()
	PetManager.reset_pets()
	HeroManager.reset_heroes()
	SaveManager.player_hp = 5
	SaveManager.current_map = "pixel_town"
	close_modal()
	EventBus.toast_requested.emit("已重置为全新存档！")
	EventBus.scene_change_requested.emit("pixel_town")
