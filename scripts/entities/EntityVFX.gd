extends RefCounted
## High-impact programmatic VFX, HD floating damage numbers, pixel particle bursts,
## crescent weapon slashes, hitstop, and projectiles for Pixel Survival Mini.
## All spawned FX nodes attach via call_deferred and self-clean cleanly without leaks.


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


static func trigger_hitstop(tree: SceneTree, duration_sec: float = 0.035) -> void:
	if tree == null or DisplayServer.get_name() == "headless":
		return
	if Engine.time_scale < 0.5:
		return
	Engine.time_scale = 0.08
	var timer := tree.create_timer(clampf(duration_sec, 0.015, 0.075), true, false, true)
	timer.timeout.connect(func() -> void:
		Engine.time_scale = 1.0
	)


static func spawn_floating_text(
	parent: Node,
	world_pos: Vector2,
	text: String,
	color: Color = Color.WHITE,
	is_crit: bool = false
) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	var node := FloatingTextNode.new()
	node.position = (parent as Node2D).to_local(world_pos) if parent is Node2D else world_pos
	node.text_content = text
	node.text_color = color
	node.is_crit = is_crit
	parent.call_deferred("add_child", node)


static func spawn_hit_sparks(
	parent: Node,
	world_pos: Vector2,
	primary_color: Color = Color(1.0, 0.94, 0.58, 1.0),
	secondary_color: Color = Color.WHITE,
	particle_count: int = 8,
	dir_bias: float = 0.0,
	burst_speed: float = 95.0
) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	var node := HitSparkBurstNode.new()
	node.position = (parent as Node2D).to_local(world_pos) if parent is Node2D else world_pos
	node.primary_color = primary_color
	node.secondary_color = secondary_color
	node.particle_count = clampi(particle_count, 3, 18)
	node.dir_bias = dir_bias
	node.burst_speed = burst_speed
	parent.call_deferred("add_child", node)


static func spawn_slash_arc(
	parent: Node,
	world_pos: Vector2,
	facing_dir: float,
	color: Color = Color(1.0, 0.96, 0.78, 0.95),
	radius: float = 22.0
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


static func spawn_ally_bolt(
	parent: Node,
	world_pos: Vector2,
	direction: Vector2,
	speed: float,
	damage: int,
	poison_dps: int = 0,
	poison_duration: float = 0.0,
	bolt_color: Color = Color(1.0, 0.94, 0.55, 1.0),
	max_range: float = 220.0
) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	var node := AllyBoltNode.new()
	node.position = (parent as Node2D).to_local(world_pos) if parent is Node2D else world_pos
	node.direction = direction.normalized() if direction.length_squared() > 0.001 else Vector2.RIGHT
	node.speed = maxf(60.0, speed)
	node.damage = maxi(1, damage)
	node.poison_dps = poison_dps
	node.poison_duration = poison_duration
	node.bolt_color = bolt_color
	node.max_range = max_range
	parent.call_deferred("add_child", node)


static func spawn_enemy_fireball(
	parent: Node,
	world_pos: Vector2,
	direction: Vector2,
	speed: float,
	damage: int,
	poison_duration: float = 0.0,
	core_color: Color = Color(1.0, 0.42, 0.12, 1.0)
) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	var node := EnemyFireballNode.new()
	node.position = (parent as Node2D).to_local(world_pos) if parent is Node2D else world_pos
	node.direction = direction.normalized() if direction.length_squared() > 0.001 else Vector2.LEFT
	node.speed = maxf(50.0, speed)
	node.damage = maxi(1, damage)
	node.poison_duration = poison_duration
	node.core_color = core_color
	parent.call_deferred("add_child", node)


class FloatingTextNode extends Node2D:
	## HD crisp popping damage/status label (renders at 32-42px font scaled down to match 3x camera zoom cleanly).
	var text_content: String = ""
	var text_color: Color = Color.WHITE
	var is_crit: bool = false
	var lifetime: float = 0.72
	var _elapsed: float = 0.0
	var _vel: Vector2 = Vector2.ZERO
	var _holder: Node2D = null

	func _ready() -> void:
		z_index = 65
		_vel = Vector2(randf_range(-22.0, 22.0), -62.0 if is_crit else -46.0)
		_holder = Node2D.new()
		_holder.scale = Vector2(0.55, 0.55) if is_crit else Vector2(0.45, 0.45)
		add_child(_holder)

		var label := Label.new()
		label.text = text_content
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.position = Vector2(-130.0, -24.0)
		label.custom_minimum_size = Vector2(260.0, 44.0)
		label.add_theme_font_size_override("font_size", 40 if is_crit else 32)
		label.add_theme_color_override("font_color", text_color)
		label.add_theme_color_override("font_outline_color", Color(0.05, 0.04, 0.09, 1.0))
		label.add_theme_constant_override("outline_size", 7 if is_crit else 6)
		_holder.add_child(label)

	func _process(delta: float) -> void:
		_elapsed += delta
		position += _vel * delta
		_vel.y += 110.0 * delta
		_vel.x = move_toward(_vel.x, 0.0, 45.0 * delta)
		var target_s: float = 0.38 if is_crit else 0.31
		if _holder != null:
			var cur_s: float = lerpf(_holder.scale.x, target_s, minf(1.0, delta * 16.0))
			_holder.scale = Vector2(cur_s, cur_s)
		var ratio: float = clampf(_elapsed / lifetime, 0.0, 1.0)
		modulate.a = 1.0 if ratio < 0.55 else clampf(1.0 - (ratio - 0.55) / 0.45, 0.0, 1.0)
		if _elapsed >= lifetime:
			queue_free()


class HitSparkBurstNode extends Node2D:
	## Crisp pixel star flash + bouncing directional particle shards on melee / harvest hits.
	var primary_color: Color = Color(1.0, 0.94, 0.58, 1.0)
	var secondary_color: Color = Color.WHITE
	var particle_count: int = 8
	var dir_bias: float = 0.0
	var burst_speed: float = 95.0
	var lifetime: float = 0.32
	var _elapsed: float = 0.0
	var _particles: Array[Dictionary] = []

	func _ready() -> void:
		z_index = 42
		for i in range(particle_count):
			var ang: float = randf_range(-PI * 0.92, -0.08)
			if absf(dir_bias) > 0.1:
				var base_a: float = -0.35 if dir_bias > 0.0 else (-PI + 0.35)
				ang = base_a + randf_range(-0.95, 0.95)
			var spd: float = burst_speed * randf_range(0.45, 1.25)
			_particles.append({
				"pos": Vector2(randf_range(-2.0, 2.0), randf_range(-2.0, 2.0)),
				"vel": Vector2(cos(ang) * spd, sin(ang) * spd - randf_range(15.0, 45.0)),
				"size": randf_range(2.0, 3.8),
				"col": primary_color if (i % 3 != 0) else secondary_color
			})
		queue_redraw()

	func _process(delta: float) -> void:
		_elapsed += delta
		for p in _particles:
			var vel: Vector2 = p["vel"]
			vel.y += 320.0 * delta
			p["vel"] = vel
			p["pos"] = (p["pos"] as Vector2) + vel * delta
		if _elapsed >= lifetime:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var t: float = clampf(_elapsed / lifetime, 0.0, 1.0)
		# Crisp pixel impact cross-star during first 90ms
		if _elapsed < 0.09:
			var st: float = 1.0 - (_elapsed / 0.09)
			var arm: float = lerpf(4.0, 11.0, st)
			draw_line(Vector2(-arm, 0.0), Vector2(arm, 0.0), Color(1.0, 1.0, 1.0, st), 2.5)
			draw_line(Vector2(0.0, -arm), Vector2(0.0, arm), Color(1.0, 1.0, 1.0, st), 2.5)
			draw_rect(Rect2(-3.0, -3.0, 6.0, 6.0), Color(primary_color.r, primary_color.g, primary_color.b, st))
		var alpha: float = 1.0 - t * t
		for p in _particles:
			var pos: Vector2 = p["pos"]
			var sz: float = float(p["size"]) * (1.0 - t * 0.45)
			var c: Color = p["col"]
			draw_rect(Rect2(pos.x - sz * 0.5, pos.y - sz * 0.5, sz, sz), Color(c.r, c.g, c.b, alpha))


class SlashArcNode extends Node2D:
	## Bold sweeping crescent melee trail with bright white razor core.
	var facing_dir: float = 1.0
	var arc_color: Color = Color(1.0, 0.96, 0.78, 0.95)
	var radius: float = 22.0
	var duration: float = 0.22
	var _elapsed: float = 0.0

	func _ready() -> void:
		z_index = 28
		queue_redraw()

	func _process(delta: float) -> void:
		_elapsed += delta
		if _elapsed >= duration:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var t: float = clampf(_elapsed / duration, 0.0, 1.0)
		var alpha: float = (1.0 - t * t) * arc_color.a
		var glow_col := Color(arc_color.r, arc_color.g, arc_color.b, alpha * 0.45)
		var outer_col := Color(arc_color.r, arc_color.g, arc_color.b, alpha)
		var inner_col := Color(1.0, 1.0, 1.0, alpha)
		var start_a: float
		var end_a: float
		if facing_dir >= 0.0:
			start_a = -PI * 0.58 + t * 0.52
			end_a = PI * 0.46 + t * 0.16
		else:
			start_a = PI * 0.54 - t * 0.16
			end_a = PI * 1.58 - t * 0.52
		var r_cur: float = radius + t * 3.0
		draw_arc(Vector2.ZERO, r_cur + 2.0, start_a, end_a, 14, glow_col, maxf(2.0, 7.5 * (1.0 - t)))
		draw_arc(Vector2.ZERO, r_cur, start_a, end_a, 14, outer_col, maxf(1.8, 5.2 * (1.0 - t)))
		draw_arc(Vector2.ZERO, r_cur - 3.5, start_a, end_a, 12, inner_col, maxf(1.2, 2.8 * (1.0 - t)))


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
		draw_line(Vector2(-cur_r, -2.0), Vector2(cur_r, -2.0), col, maxf(1.5, 4.5 * (1.0 - t)))
		draw_arc(Vector2(0.0, -4.0), cur_r * 0.85, PI, TAU, 16, col, maxf(1.0, 3.2 * (1.0 - t)))
		draw_arc(Vector2(0.0, -2.0), cur_r * 0.55, PI, TAU, 12, core_col, maxf(1.0, 2.0 * (1.0 - t)))


class AllyBoltNode extends Node2D:
	var direction: Vector2 = Vector2.RIGHT
	var speed: float = 360.0
	var damage: int = 14
	var poison_dps: int = 0
	var poison_duration: float = 0.0
	var bolt_color: Color = Color(1.0, 0.94, 0.55, 1.0)
	var max_range: float = 220.0
	var _traveled: float = 0.0
	var _hit: bool = false

	func _ready() -> void:
		z_index = 24
		rotation = direction.angle()
		queue_redraw()

	func _physics_process(delta: float) -> void:
		if _hit:
			return
		if get_tree() == null or get_tree().paused or bool(get_tree().get_meta("modal_open", false)):
			return
		var step: float = speed * delta
		global_position += direction * step
		_traveled += step

		for node in get_tree().get_nodes_in_group("monsters"):
			if not (node is Node2D) or not is_instance_valid(node) or node.is_queued_for_deletion():
				continue
			if not node.has_method("take_hit"):
				continue
			var n2d := node as Node2D
			var target_center: Vector2 = n2d.global_position + Vector2(0.0, -22.0 if node.is_in_group("boss") else -12.0)
			var hit_radius: float = 28.0 if node.is_in_group("boss") else 16.0
			if global_position.distance_to(target_center) <= hit_radius:
				_hit = true
				var kb_dir: float = signf(direction.x) if absf(direction.x) > 0.05 else 1.0
				node.take_hit(damage, kb_dir, poison_dps, poison_duration)
				var sp := HitSparkBurstNode.new()
				sp.position = position
				sp.primary_color = bolt_color
				sp.secondary_color = Color.WHITE
				sp.particle_count = 6
				sp.dir_bias = kb_dir
				sp.burst_speed = 75.0
				if get_parent() != null:
					get_parent().call_deferred("add_child", sp)
				queue_free()
				return

		if _traveled >= max_range:
			queue_free()

	func _draw() -> void:
		draw_rect(Rect2(-5.0, -1.5, 10.0, 3.0), bolt_color)
		draw_rect(Rect2(2.0, -2.5, 4.0, 5.0), Color.WHITE)


class EnemyFireballNode extends Node2D:
	var direction: Vector2 = Vector2.LEFT
	var speed: float = 165.0
	var damage: int = 18
	var poison_duration: float = 2.0
	var core_color: Color = Color(1.0, 0.42, 0.12, 1.0)
	var lifetime: float = 2.4
	var _elapsed: float = 0.0
	var _hit: bool = false

	func _ready() -> void:
		z_index = 26
		queue_redraw()

	func _physics_process(delta: float) -> void:
		if _hit:
			return
		if get_tree() == null or get_tree().paused or bool(get_tree().get_meta("modal_open", false)):
			return
		_elapsed += delta
		global_position += direction * speed * delta
		queue_redraw()

		for node in get_tree().get_nodes_in_group("player"):
			if not (node is Node2D) or not is_instance_valid(node) or not node.has_method("take_damage"):
				continue
			var p2d := node as Node2D
			var target_center: Vector2 = p2d.global_position + Vector2(0.0, -12.0)
			if global_position.distance_to(target_center) <= 14.0:
				_hit = true
				var kb_dir: float = signf(direction.x) if absf(direction.x) > 0.05 else 1.0
				node.take_damage(damage, kb_dir, poison_duration)
				var sp := HitSparkBurstNode.new()
				sp.position = position
				sp.primary_color = core_color
				sp.secondary_color = Color(1.0, 0.92, 0.4)
				sp.particle_count = 8
				sp.dir_bias = kb_dir
				sp.burst_speed = 95.0
				if get_parent() != null:
					get_parent().call_deferred("add_child", sp)
				queue_free()
				return

		if _elapsed >= lifetime:
			queue_free()

	func _draw() -> void:
		var pulse: float = 1.0 + sin(_elapsed * 24.0) * 0.15
		draw_circle(Vector2.ZERO, 6.0 * pulse, Color(core_color.r, core_color.g, core_color.b, 0.88))
		draw_circle(Vector2.ZERO, 3.2 * pulse, Color(1.0, 0.94, 0.52, 0.98))
		draw_line(Vector2.ZERO, -direction * 9.0, Color(1.0, 0.58, 0.18, 0.65), 3.0)
