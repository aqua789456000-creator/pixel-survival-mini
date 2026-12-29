extends RefCounted
## Lightweight programmatic VFX & fallback texture helpers for combat entities.
## All spawned FX nodes attach via call_deferred and self-clean without Tweens
## so they remain 100% safe during physics callbacks and headless verification.


static func make_fallback_texture(
	width: int,
	height: int,
	fill_color: Color,
	border_color: Color = Color(0.08, 0.08, 0.12, 1.0)
) -> ImageTexture:
	var w: int = maxi(1, width)
	var h: int = maxi(1, height)
	var img := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	img.fill(fill_color)
	for x in range(w):
		img.set_pixel(x, 0, border_color)
		img.set_pixel(x, h - 1, border_color)
	for y in range(h):
		img.set_pixel(0, y, border_color)
		img.set_pixel(w - 1, y, border_color)
	return ImageTexture.create_from_image(img)


static func make_fallback_sheet(
	frame_w: int,
	frame_h: int,
	frames: int,
	fill_color: Color,
	border_color: Color = Color(0.08, 0.08, 0.12, 1.0)
) -> ImageTexture:
	var fw: int = maxi(2, frame_w)
	var fh: int = maxi(2, frame_h)
	var count: int = maxi(1, frames)
	var img := Image.create_empty(fw * count, fh, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	for f in range(count):
		var ox: int = f * fw
		var pad_x: int = maxi(1, fw / 6)
		var pad_top: int = maxi(1, fh / 6) + (f % 2)
		for y in range(pad_top, fh - 1):
			for x in range(ox + pad_x, ox + fw - pad_x):
				var is_edge: bool = (
					y == pad_top
					or y == fh - 2
					or x == ox + pad_x
					or x == ox + fw - pad_x - 1
				)
				img.set_pixel(x, y, border_color if is_edge else fill_color)
	return ImageTexture.create_from_image(img)


static func spawn_floating_text(
	parent: Node,
	world_pos: Vector2,
	text: String,
	color: Color = Color.WHITE
) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	var node := FloatingTextNode.new()
	node.position = (parent as Node2D).to_local(world_pos) if parent is Node2D else world_pos
	node.text_content = text
	node.text_color = color
	parent.call_deferred("add_child", node)


static func spawn_slash_arc(
	parent: Node,
	world_pos: Vector2,
	facing_dir: float,
	color: Color = Color(1.0, 0.96, 0.78, 0.92),
	radius: float = 18.0
) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	var node := SlashArcNode.new()
	node.position = (parent as Node2D).to_local(world_pos) if parent is Node2D else world_pos
	node.facing_dir = 1.0 if facing_dir >= 0.0 else -1.0
	node.arc_color = color
	node.radius = radius
	parent.call_deferred("add_child", node)


static func spawn_shockwave(
	parent: Node,
	world_pos: Vector2,
	color: Color = Color(0.55, 0.95, 0.35, 0.92),
	max_radius: float = 64.0
) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	var node := ShockwaveNode.new()
	node.position = (parent as Node2D).to_local(world_pos) if parent is Node2D else world_pos
	node.ring_color = color
	node.max_radius = max_radius
	parent.call_deferred("add_child", node)


class FloatingTextNode extends Node2D:
	var text_content: String = ""
	var text_color: Color = Color.WHITE
	var lifetime: float = 0.65
	var rise_speed: float = 28.0
	var _elapsed: float = 0.0

	func _ready() -> void:
		z_index = 60
		var label := Label.new()
		label.text = text_content
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.position = Vector2(-40.0, -8.0)
		label.custom_minimum_size = Vector2(80.0, 14.0)
		label.add_theme_font_size_override("font_size", 9)
		label.add_theme_color_override("font_color", text_color)
		label.add_theme_color_override("font_outline_color", Color(0.05, 0.05, 0.08, 1.0))
		label.add_theme_constant_override("outline_size", 2)
		add_child(label)

	func _process(delta: float) -> void:
		_elapsed += delta
		position.y -= rise_speed * delta
		var ratio: float = clampf(_elapsed / lifetime, 0.0, 1.0)
		modulate.a = 1.0 - ratio * ratio
		if _elapsed >= lifetime:
			queue_free()


class SlashArcNode extends Node2D:
	var facing_dir: float = 1.0
	var arc_color: Color = Color(1.0, 0.96, 0.78, 0.92)
	var radius: float = 18.0
	var duration: float = 0.16
	var _elapsed: float = 0.0

	func _ready() -> void:
		z_index = 25
		queue_redraw()

	func _process(delta: float) -> void:
		_elapsed += delta
		if _elapsed >= duration:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var t: float = clampf(_elapsed / duration, 0.0, 1.0)
		var alpha: float = (1.0 - t) * arc_color.a
		var outer_col := Color(arc_color.r, arc_color.g, arc_color.b, alpha)
		var inner_col := Color(1.0, 1.0, 1.0, alpha * 0.9)
		var start_a: float
		var end_a: float
		if facing_dir >= 0.0:
			start_a = -PI * 0.45 + t * 0.35
			end_a = PI * 0.38 + t * 0.15
		else:
			start_a = PI * 0.62 - t * 0.15
			end_a = PI * 1.45 - t * 0.35
		draw_arc(Vector2.ZERO, radius, start_a, end_a, 10, outer_col, maxf(1.5, 4.0 * (1.0 - t)))
		draw_arc(Vector2.ZERO, radius - 3.0, start_a, end_a, 8, inner_col, maxf(1.0, 2.0 * (1.0 - t)))


class ShockwaveNode extends Node2D:
	var ring_color: Color = Color(0.55, 0.95, 0.35, 0.92)
	var max_radius: float = 64.0
	var duration: float = 0.35
	var _elapsed: float = 0.0

	func _ready() -> void:
		z_index = 22
		queue_redraw()

	func _process(delta: float) -> void:
		_elapsed += delta
		if _elapsed >= duration:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var t: float = clampf(_elapsed / duration, 0.0, 1.0)
		var cur_r: float = lerpf(8.0, max_radius, sqrt(t))
		var alpha: float = (1.0 - t) * ring_color.a
		var col := Color(ring_color.r, ring_color.g, ring_color.b, alpha)
		var core_col := Color(0.92, 1.0, 0.72, alpha * 0.85)
		# Ground shockwave horizontal wave lines + burst arcs
		draw_line(Vector2(-cur_r, -2.0), Vector2(cur_r, -2.0), col, maxf(1.5, 4.0 * (1.0 - t)))
		draw_arc(Vector2(0.0, -4.0), cur_r * 0.85, PI, TAU, 14, col, maxf(1.0, 3.0 * (1.0 - t)))
		draw_arc(Vector2(0.0, -2.0), cur_r * 0.55, PI, TAU, 10, core_col, maxf(1.0, 2.0 * (1.0 - t)))
