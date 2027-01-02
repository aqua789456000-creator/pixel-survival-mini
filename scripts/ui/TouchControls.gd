extends Control
## Authentic Pixel Survival Game 2 Multi-Touch Virtual Gamepad for 1280x720+ HD & Wide Phones:
## - Bottom-Left: Ergonomic ◀ / ▼ (one-tap platform drop) / ▶ with smooth thumb sliding
## - Bottom-Right: Iconic large green B (Stamina Multi-Jump with live stamina pips) + huge A (Attack / Tool / Auto-Context Interact)
## - Automatically anchors to bottom-left / bottom-right on any screen aspect ratio (16:9, 19.5:9, 20:9)

const PixelTheme = preload("res://scripts/ui/PixelTheme.gd")

var user_enabled: bool = false
var _interact_available: bool = false
var _interact_short_text: String = ""
var _stamina_cur: float = 5.0
var _stamina_max: int = 5

# Active pointers: finger_index (-99 for mouse) -> local Vector2
var _pointers: Dictionary = {}

var _v_pressed: Dictionary = {
	"move_left": false,
	"move_down": false,
	"move_right": false,
	"jump": false,
	"attack": false
}


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	user_enabled = (
		OS.has_feature("mobile")
		or OS.get_name() == "Android"
	)
	EventBus.active_interact_prompt_changed.connect(_on_interact_prompt_changed)
	EventBus.player_stamina_changed.connect(_on_stamina_changed)
	resized.connect(queue_redraw)
	queue_redraw()


func _exit_tree() -> void:
	_release_all_virtual_actions()
	if EventBus.active_interact_prompt_changed.is_connected(_on_interact_prompt_changed):
		EventBus.active_interact_prompt_changed.disconnect(_on_interact_prompt_changed)
	if EventBus.player_stamina_changed.is_connected(_on_stamina_changed):
		EventBus.player_stamina_changed.disconnect(_on_stamina_changed)


func set_touch_enabled(enabled: bool) -> void:
	user_enabled = enabled
	if not user_enabled:
		_pointers.clear()
		_release_all_virtual_actions()
	queue_redraw()


func toggle_touch_enabled() -> bool:
	set_touch_enabled(not user_enabled)
	return user_enabled


func is_touch_enabled() -> bool:
	return user_enabled


func _on_interact_prompt_changed(is_avail: bool, short_label: String) -> void:
	if is_avail != _interact_available or short_label != _interact_short_text:
		_interact_available = is_avail
		_interact_short_text = short_label
		queue_redraw()


func _on_stamina_changed(cur: float, mx: int) -> void:
	_stamina_cur = cur
	_stamina_max = maxi(1, mx)
	if user_enabled:
		queue_redraw()


func _get_button_rects() -> Dictionary:
	var sz: Vector2 = size
	if sz.x < 100.0 or sz.y < 100.0:
		sz = Vector2(1280.0, 720.0)
	var bottom_y: float = sz.y - 22.0

	var rect_left := Rect2(20.0, bottom_y - 96.0, 96.0, 96.0)
	var rect_down := Rect2(124.0, bottom_y - 80.0, 72.0, 80.0)
	var rect_right := Rect2(204.0, bottom_y - 96.0, 96.0, 96.0)

	var rect_a := Rect2(sz.x - 144.0, bottom_y - 122.0, 124.0, 122.0)
	var rect_b := Rect2(sz.x - 260.0, bottom_y - 102.0, 102.0, 102.0)

	return {
		"left": rect_left,
		"down": rect_down,
		"right": rect_right,
		"b": rect_b,
		"a": rect_a
	}


func _is_gameplay_active() -> bool:
	if not user_enabled or not visible:
		return false
	if get_tree() == null or get_tree().paused:
		return false
	if bool(get_tree().get_meta("modal_open", false)):
		return false
	return true


func _process(_delta: float) -> void:
	var modal_blocked: bool = (get_tree() != null and (get_tree().paused or bool(get_tree().get_meta("modal_open", false))))
	if modal_blocked and not _pointers.is_empty():
		_pointers.clear()
		_release_all_virtual_actions()
		queue_redraw()


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and not user_enabled:
		user_enabled = true
		queue_redraw()

	if not _is_gameplay_active():
		return

	if event is InputEventScreenTouch:
		var st := make_input_local(event) as InputEventScreenTouch
		var pt: Vector2 = st.position
		if st.pressed:
			if _hits_any_pad(pt):
				_pointers[st.index] = pt
				_recompute_virtual_actions()
				get_viewport().set_input_as_handled()
		else:
			if _pointers.has(st.index):
				_pointers.erase(st.index)
				_recompute_virtual_actions()
				get_viewport().set_input_as_handled()

	elif event is InputEventScreenDrag:
		var sd := make_input_local(event) as InputEventScreenDrag
		if _pointers.has(sd.index):
			_pointers[sd.index] = sd.position
			_recompute_virtual_actions()
			get_viewport().set_input_as_handled()

	elif event is InputEventMouseButton and not DisplayServer.is_touchscreen_available():
		var mb := make_input_local(event) as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			var pt: Vector2 = mb.position
			if mb.pressed:
				if _hits_any_pad(pt):
					_pointers[-99] = pt
					_recompute_virtual_actions()
					get_viewport().set_input_as_handled()
			else:
				if _pointers.has(-99):
					_pointers.erase(-99)
					_recompute_virtual_actions()
					get_viewport().set_input_as_handled()

	elif event is InputEventMouseMotion and _pointers.has(-99):
		var mm := make_input_local(event) as InputEventMouseMotion
		_pointers[-99] = mm.position
		_recompute_virtual_actions()
		get_viewport().set_input_as_handled()


func _hits_any_pad(pt: Vector2) -> bool:
	var rects: Dictionary = _get_button_rects()
	for r in rects.values():
		if (r as Rect2).grow(8.0).has_point(pt):
			return true
	return false


func _recompute_virtual_actions() -> void:
	var rects: Dictionary = _get_button_rects()
	var next_state: Dictionary = {
		"move_left": false,
		"move_down": false,
		"move_right": false,
		"jump": false,
		"attack": false
	}

	for pt_var in _pointers.values():
		var pt: Vector2 = pt_var
		if (rects["left"] as Rect2).grow(8.0).has_point(pt):
			next_state["move_left"] = true
		elif (rects["right"] as Rect2).grow(8.0).has_point(pt):
			next_state["move_right"] = true
		elif (rects["down"] as Rect2).grow(5.0).has_point(pt):
			next_state["move_down"] = true

		if (rects["b"] as Rect2).grow(8.0).has_point(pt):
			next_state["jump"] = true
		if (rects["a"] as Rect2).grow(8.0).has_point(pt):
			next_state["attack"] = true

	var newly_down: bool = bool(next_state["move_down"]) and not bool(_v_pressed["move_down"])

	for act in ["move_left", "move_down", "move_right", "jump", "attack"]:
		var was_on: bool = bool(_v_pressed[act])
		var now_on: bool = bool(next_state[act])
		if now_on and not was_on:
			Input.action_press(act)
		elif was_on and not now_on:
			Input.action_release(act)
		_v_pressed[act] = now_on

	if newly_down:
		_try_one_tap_platform_drop()

	queue_redraw()


func _try_one_tap_platform_drop() -> void:
	if get_tree() == null:
		return
	var p := get_tree().get_first_node_in_group("player")
	if p != null and p.has_method("_is_standing_on_one_way_platform") and p.is_on_floor():
		if p._is_standing_on_one_way_platform():
			p.position.y += 5.0
			p.velocity.y = maxf(p.velocity.y, 70.0)


func _release_all_virtual_actions() -> void:
	for act in ["move_left", "move_down", "move_right", "jump", "attack"]:
		if bool(_v_pressed.get(act, false)):
			Input.action_release(act)
		_v_pressed[act] = false


func _draw() -> void:
	if not _is_gameplay_active():
		return

	var rects: Dictionary = _get_button_rects()
	_draw_pad_btn(rects["left"], "◀", "", bool(_v_pressed["move_left"]), Color("#9eb2d4"), 34, 14)
	_draw_pad_btn(rects["down"], "▼", "下跳", bool(_v_pressed["move_down"]), Color("#9eb2d4"), 24, 13)
	_draw_pad_btn(rects["right"], "▶", "", bool(_v_pressed["move_right"]), Color("#9eb2d4"), 34, 14)

	# Iconic PS2 Green B Button (Stamina Jump) with live stamina pips along bottom edge
	var b_rect: Rect2 = rects["b"]
	_draw_pad_btn(b_rect, "B", "连跳", bool(_v_pressed["jump"]), PixelTheme.COL_STAMINA_GREEN, 34, 16)
	var pip_pad: float = 8.0
	var pip_gap: float = 1.5 if _stamina_max > 10 else (2.5 if _stamina_max > 6 else 4.0)
	var total_w: float = b_rect.size.x - pip_pad * 2.0
	var pip_w: float = maxf(2.0, (total_w - pip_gap * float(maxi(0, _stamina_max - 1))) / float(_stamina_max))
	for i in range(_stamina_max):
		var px: float = b_rect.position.x + pip_pad + float(i) * (pip_w + pip_gap)
		var py: float = b_rect.end.y - 12.0
		var filled: bool = _stamina_cur >= float(i + 1)
		draw_rect(Rect2(px, py, pip_w, 6.0), PixelTheme.COL_STAMINA_GREEN if filled else Color(0.15, 0.25, 0.20, 0.75), true)

	# Iconic PS2 Primary A Button (Attack / Tool / Context Interact!)
	var a_rect: Rect2 = rects["a"]
	var a_sub: String = _interact_short_text if (_interact_available and not _interact_short_text.is_empty()) else "攻 / 用"
	var a_col: Color = PixelTheme.COL_CYAN if _interact_available else PixelTheme.COL_GOLD
	_draw_pad_btn(a_rect, "A", a_sub, bool(_v_pressed["attack"]), a_col, 42, 18)


func _draw_pad_btn(
	rect: Rect2,
	main_label: String,
	sub_label: String,
	pressed: bool,
	accent_col: Color,
	main_sz: int,
	sub_sz: int
) -> void:
	var bg_col: Color = Color(accent_col.r * 0.45, accent_col.g * 0.45, accent_col.b * 0.45, 0.86) if pressed else Color(0.08, 0.08, 0.16, 0.68)
	var border_col: Color = Color.WHITE if pressed else Color(accent_col.r, accent_col.g, accent_col.b, 0.92)
	draw_rect(rect, bg_col, true)
	draw_rect(rect, Color(0.03, 0.03, 0.07, 0.85), false, 6.0)
	draw_rect(rect.grow(-2.0), border_col, false, 3.0)

	var font: Font = get_theme_default_font()
	if font == null:
		return
	var text_col: Color = PixelTheme.COL_GOLD if pressed else Color(1.0, 1.0, 1.0, 0.96)
	var main_y: float = rect.position.y + rect.size.y * (0.46 if not sub_label.is_empty() else 0.56) + float(main_sz) * 0.30
	draw_string(font, Vector2(rect.position.x + 2.0, main_y + 2.0), main_label, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, main_sz, Color(0.04, 0.03, 0.08, 0.9))
	draw_string(font, Vector2(rect.position.x, main_y), main_label, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, main_sz, text_col)

	if not sub_label.is_empty():
		var sub_y: float = rect.position.y + rect.size.y * 0.78 + float(sub_sz) * 0.25
		draw_string(font, Vector2(rect.position.x + 1.0, sub_y + 1.0), sub_label, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, sub_sz, Color(0.04, 0.03, 0.08, 0.9))
		draw_string(font, Vector2(rect.position.x, sub_y), sub_label, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, sub_sz, accent_col.lightened(0.28))
