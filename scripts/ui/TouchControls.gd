extends Control
## Multi-touch On-Screen Virtual Gamepad for 480x270 viewport (Android APK & Touchscreens).
## Supports simultaneous two-thumb multi-touch (e.g. left thumb sliding ◀/▶ while right thumb jumps ▲ and holds ★ 攻/用),
## one-tap ▼ platform drop, context-lit [E]交互 prompt, and automatic suppression when UI modals open.

const PixelTheme = preload("res://scripts/ui/PixelTheme.gd")

const RECT_LEFT := Rect2(6.0, 224.0, 34.0, 38.0)
const RECT_DOWN := Rect2(43.0, 230.0, 25.0, 32.0)
const RECT_RIGHT := Rect2(71.0, 224.0, 34.0, 38.0)

const RECT_INTERACT := Rect2(374.0, 188.0, 46.0, 28.0)
const RECT_JUMP := Rect2(424.0, 186.0, 50.0, 32.0)
const RECT_ATTACK := Rect2(382.0, 224.0, 92.0, 38.0)

var user_enabled: bool = false
var _interact_available: bool = false
var _interact_label_text: String = "[E]交互"

# Active touch points: finger_index (int, -99 for mouse) -> Vector2 in 480x270 viewport coordinates
var _pointers: Dictionary = {}

# Current virtual pressed state so we ONLY emit action_press/release on transitions (never clobbering keyboard)
var _v_pressed: Dictionary = {
	"move_left": false,
	"move_down": false,
	"move_right": false,
	"jump": false,
	"attack": false,
	"interact": false
}


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	user_enabled = (
		OS.has_feature("mobile")
		or OS.get_name() == "Android"
		or DisplayServer.is_touchscreen_available()
	)
	queue_redraw()


func _exit_tree() -> void:
	_release_all_virtual_actions()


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

	_update_interact_context()


func _update_interact_context() -> void:
	var avail: bool = false
	var prompt_txt: String = "[E]交互"
	var parent_main: Node = get_tree().current_scene if get_tree() != null else null
	if parent_main == null and get_parent() != null:
		parent_main = get_parent().get_parent()
	if parent_main != null and "current_world" in parent_main:
		var w: Node = parent_main.current_world
		if is_instance_valid(w) and "_overlapping_interactables" in w:
			var arr: Array = w._overlapping_interactables
			if not arr.is_empty():
				avail = true
				var kind: String = String(arr[0].get("kind", ""))
				if kind == "portal":
					prompt_txt = "进传送门"
				elif kind == "npc":
					prompt_txt = "对话NPC"
				else:
					prompt_txt = "使用设施"
	if avail != _interact_available or prompt_txt != _interact_label_text:
		_interact_available = avail
		_interact_label_text = prompt_txt
		queue_redraw()


func _input(event: InputEvent) -> void:
	# Auto-enable virtual pad if a real hardware touchscreen touch arrives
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
	return (
		RECT_LEFT.grow(3.0).has_point(pt)
		or RECT_DOWN.grow(2.0).has_point(pt)
		or RECT_RIGHT.grow(3.0).has_point(pt)
		or RECT_INTERACT.grow(3.0).has_point(pt)
		or RECT_JUMP.grow(3.0).has_point(pt)
		or RECT_ATTACK.grow(3.0).has_point(pt)
	)


func _recompute_virtual_actions() -> void:
	var next_state: Dictionary = {
		"move_left": false,
		"move_down": false,
		"move_right": false,
		"jump": false,
		"attack": false,
		"interact": false
	}

	for pt_var in _pointers.values():
		var pt: Vector2 = pt_var
		if RECT_LEFT.grow(3.0).has_point(pt):
			next_state["move_left"] = true
		elif RECT_RIGHT.grow(3.0).has_point(pt):
			next_state["move_right"] = true
		elif RECT_DOWN.grow(2.0).has_point(pt):
			next_state["move_down"] = true

		if RECT_JUMP.grow(3.0).has_point(pt):
			next_state["jump"] = true
		if RECT_ATTACK.grow(3.0).has_point(pt):
			next_state["attack"] = true
		if RECT_INTERACT.grow(3.0).has_point(pt):
			next_state["interact"] = true

	var newly_down: bool = bool(next_state["move_down"]) and not bool(_v_pressed["move_down"])
	var newly_interact: bool = bool(next_state["interact"]) and not bool(_v_pressed["interact"])

	for act in ["move_left", "move_down", "move_right", "jump", "attack"]:
		var was_on: bool = bool(_v_pressed[act])
		var now_on: bool = bool(next_state[act])
		if now_on and not was_on:
			Input.action_press(act)
		elif was_on and not now_on:
			Input.action_release(act)
		_v_pressed[act] = now_on

	_v_pressed["interact"] = bool(next_state["interact"])

	# Convenience: tapping ▼ on mobile directly drops through one-way wooden platforms!
	if newly_down:
		_try_one_tap_platform_drop()

	if newly_interact:
		_emit_interact_action()

	queue_redraw()


func _try_one_tap_platform_drop() -> void:
	if get_tree() == null:
		return
	var p := get_tree().get_first_node_in_group("player")
	if p != null and p.has_method("_is_standing_on_one_way_platform") and p.is_on_floor():
		if p._is_standing_on_one_way_platform():
			p.position.y += 5.0
			p.velocity.y = maxf(p.velocity.y, 65.0)


func _emit_interact_action() -> void:
	var ev := InputEventAction.new()
	ev.action = "interact"
	ev.pressed = true
	Input.parse_input_event(ev)
	var ev_up := InputEventAction.new()
	ev_up.action = "interact"
	ev_up.pressed = false
	Input.parse_input_event(ev_up)


func _release_all_virtual_actions() -> void:
	for act in ["move_left", "move_down", "move_right", "jump", "attack"]:
		if bool(_v_pressed.get(act, false)):
			Input.action_release(act)
		_v_pressed[act] = false
	_v_pressed["interact"] = false


func _draw() -> void:
	if not _is_gameplay_active():
		return

	_draw_pad_btn(RECT_LEFT, "◀", bool(_v_pressed["move_left"]), Color("#8b9bb4"), 11)
	_draw_pad_btn(RECT_DOWN, "▼", bool(_v_pressed["move_down"]), Color("#8b9bb4"), 9)
	_draw_pad_btn(RECT_RIGHT, "▶", bool(_v_pressed["move_right"]), Color("#8b9bb4"), 11)

	var int_border: Color = PixelTheme.COL_GOLD if _interact_available else Color(0.45, 0.50, 0.62, 0.45)
	var int_alpha: float = 0.88 if _interact_available else 0.35
	_draw_pad_btn(RECT_INTERACT, _interact_label_text, bool(_v_pressed["interact"]), int_border, 8, int_alpha)

	_draw_pad_btn(RECT_JUMP, "▲ 跳", bool(_v_pressed["jump"]), Color("#63c74d"), 9, 0.78)
	_draw_pad_btn(RECT_ATTACK, "★ 攻 / 用", bool(_v_pressed["attack"]), PixelTheme.COL_GOLD, 10, 0.84)


func _draw_pad_btn(
	rect: Rect2,
	label: String,
	pressed: bool,
	border_col: Color,
	font_sz: int,
	alpha_mult: float = 0.74
) -> void:
	var bg_col: Color = Color(0.26, 0.24, 0.42, 0.90) if pressed else Color(0.09, 0.08, 0.16, 0.68 * alpha_mult)
	var b_col: Color = PixelTheme.COL_GOLD if pressed else Color(border_col.r, border_col.g, border_col.b, clampf(border_col.a * alpha_mult + 0.22, 0.3, 1.0))
	draw_rect(rect, bg_col, true)
	draw_rect(rect, b_col, false, 1.5 if pressed else 1.0)

	var font: Font = get_theme_default_font()
	if font != null:
		var text_col: Color = PixelTheme.COL_GOLD if pressed else Color(1.0, 1.0, 1.0, clampf(alpha_mult + 0.2, 0.45, 1.0))
		var baseline_y: float = rect.position.y + rect.size.y * 0.5 + float(font_sz) * 0.36
		draw_string(
			font,
			Vector2(rect.position.x, baseline_y),
			label,
			HORIZONTAL_ALIGNMENT_CENTER,
			rect.size.x,
			font_sz,
			text_col
		)
