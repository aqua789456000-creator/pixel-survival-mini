extends RefCounted
## Shared pixel-art UI styling & HD 1280x720 widget helpers (crisp Nearest pixel icons + razor-sharp vector Chinese fonts).

const COL_BG_DARK: Color = Color("#161324")
const COL_BG_MID: Color = Color("#242942")
const COL_BG_PANEL: Color = Color("#1d2136")
const COL_BORDER: Color = Color("#5a6988")
const COL_BORDER_LIGHT: Color = Color("#8b9bb4")
const COL_GOLD: Color = Color("#feae34")
const COL_TEXT: Color = Color("#ffffff")
const COL_TEXT_MUTED: Color = Color("#c4d0e3")
const COL_HP_RED: Color = Color("#e43b44")
const COL_HP_BG: Color = Color("#3a1b2a")
const COL_MP_BLUE: Color = Color("#3b82f6")
const COL_MP_BG: Color = Color("#152847")
const COL_STAMINA_GREEN: Color = Color("#4ade80")
const COL_STAMINA_BG: Color = Color("#163824")
const COL_CYAN: Color = Color("#4fd1ff")
const COL_POISON: Color = Color("#c2599a")
const COL_SUCCESS: Color = Color("#63c74d")
const COL_DANGER: Color = Color("#e43b44")
const COL_BTN_NORMAL: Color = Color("#374162")
const COL_BTN_HOVER: Color = Color("#53638a")
const COL_BTN_PRESSED: Color = Color("#252b44")
const COL_BTN_DISABLED: Color = Color("#1c1f2e")

const MAP_DISPLAY_NAMES: Dictionary = {
	"pixel_town": "像素镇",
	"grasslands": "翠绿草原",
	"darklands": "剧毒暗界",
	"arena": "烈焰竞技场",
	"survival": "昼夜生存战"
}

const FALLBACK_CATEGORY_COLORS: Dictionary = {
	"tool": Color("#c89d54"),
	"weapon": Color("#7aa2f7"),
	"armor": Color("#9ece6a"),
	"material": Color("#a9b1d6"),
	"placeable": Color("#b4834b"),
	"consumable": Color("#e43b44"),
	"special": Color("#feae34"),
	"book": Color("#b55088"),
	"egg": Color("#ff77a8")
}


static func make_panel_style(
	bg: Color = COL_BG_PANEL,
	border: Color = COL_BORDER,
	border_w: int = 3,
	pad_h: int = 10,
	pad_v: int = 8
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.border_width_left = border_w
	sb.border_width_right = border_w
	sb.border_width_top = border_w
	sb.border_width_bottom = border_w
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	sb.anti_aliasing = false
	return sb


static func make_button_style(
	bg: Color,
	border: Color,
	border_w: int = 2,
	pad_h: int = 10,
	pad_v: int = 5
) -> StyleBoxFlat:
	return make_panel_style(bg, border, border_w, pad_h, pad_v)


static func style_button(
	btn: Button,
	accent_border: Color = COL_BORDER_LIGHT,
	font_size: int = 18,
	bg_override: Color = Color(-1.0, -1.0, -1.0, -1.0)
) -> void:
	var normal_bg: Color = bg_override if bg_override.r >= 0.0 else COL_BTN_NORMAL
	var hover_bg: Color = normal_bg.lightened(0.16)
	var pressed_bg: Color = normal_bg.darkened(0.20)
	btn.add_theme_stylebox_override("normal", make_button_style(normal_bg, accent_border, 2, 10, 5))
	btn.add_theme_stylebox_override("hover", make_button_style(hover_bg, COL_GOLD, 2, 10, 5))
	btn.add_theme_stylebox_override("pressed", make_button_style(pressed_bg, COL_GOLD, 2, 10, 5))
	btn.add_theme_stylebox_override("focus", make_button_style(hover_bg, COL_GOLD, 2, 10, 5))
	btn.add_theme_stylebox_override("disabled", make_button_style(COL_BTN_DISABLED, COL_BG_MID, 2, 10, 5))
	btn.add_theme_font_size_override("font_size", font_size)
	btn.add_theme_color_override("font_color", COL_TEXT)
	btn.add_theme_color_override("font_hover_color", COL_TEXT)
	btn.add_theme_color_override("font_pressed_color", COL_GOLD)
	btn.add_theme_color_override("font_disabled_color", Color("#6a738b"))
	btn.add_theme_color_override("font_outline_color", Color("#0b0814"))
	btn.add_theme_constant_override("outline_size", 2)
	btn.focus_mode = Control.FOCUS_NONE


static func style_label(
	lbl: Label,
	font_size: int = 18,
	color: Color = COL_TEXT,
	outline: Variant = 3
) -> void:
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", color)
	var out_sz: int = 0
	if typeof(outline) == TYPE_BOOL:
		out_sz = 3 if bool(outline) else 0
	else:
		out_sz = int(outline)
	if out_sz > 0:
		lbl.add_theme_color_override("font_outline_color", Color("#0b0814"))
		lbl.add_theme_constant_override("outline_size", out_sz)
	else:
		lbl.add_theme_constant_override("outline_size", 0)


static func get_item_display_name(item_id: String) -> String:
	if item_id.is_empty():
		return ""
	var item_def: Dictionary = DataRegistry.get_item(item_id)
	return String(item_def.get("name", item_id))


static func get_map_display_name(map_id: String) -> String:
	return String(MAP_DISPLAY_NAMES.get(map_id, map_id))


static func populate_item_icon(container: Control, item_id: String, icon_size: int = 38) -> void:
	for child in container.get_children():
		child.queue_free()
	if item_id.is_empty():
		return
	var icon_path: String = DataRegistry.get_item_icon_path(item_id)
	var tex: Texture2D = DataRegistry.load_texture(icon_path)
	if tex != null:
		var tr := TextureRect.new()
		tr.texture = tex
		tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.custom_minimum_size = Vector2(icon_size, icon_size)
		tr.size = Vector2(icon_size, icon_size)
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		container.add_child(tr)
	else:
		var item_def: Dictionary = DataRegistry.get_item(item_id)
		var cat: String = String(item_def.get("category", "material"))
		var cr := ColorRect.new()
		cr.color = FALLBACK_CATEGORY_COLORS.get(cat, COL_BORDER_LIGHT)
		cr.custom_minimum_size = Vector2(icon_size - 4, icon_size - 4)
		cr.size = Vector2(icon_size - 4, icon_size - 4)
		cr.position = Vector2(2, 2)
		cr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		container.add_child(cr)


static func get_rarity_color(rarity: String) -> Color:
	match rarity:
		"legendary":
			return Color("#fee761")
		"epic":
			return Color("#d070ff")
		"rare":
			return Color("#73eff7")
		"uncommon":
			return Color("#63c74d")
		_:
			return COL_TEXT


static func format_item_stats_summary(item_def: Dictionary) -> String:
	var parts: Array[String] = []
	var cat: String = String(item_def.get("category", ""))
	if cat == "weapon" or cat == "tool":
		var atk: int = int(item_def.get("attack", 0))
		if atk > 0:
			parts.append("攻:%d" % atk)
		if cat == "tool":
			parts.append("采集:%d" % int(item_def.get("power", 6)))
		var cd: float = float(item_def.get("cooldown", 0.30))
		if cat == "weapon":
			parts.append("速:%.2fs" % cd)
		var kb: float = float(item_def.get("knockback", 0.0))
		if kb >= 200.0:
			parts.append("强击退")
		var cb: float = float(item_def.get("crit_bonus", 0.0))
		if cb > 0.001:
			parts.append("暴+%d%%" % int(roundf(cb * 100.0)))
		var rb: float = float(item_def.get("reach_bonus", 0.0))
		if rb > 0.1:
			parts.append("距+%d" % int(roundf(rb)))
		var pd: int = int(item_def.get("poison_dps", 0))
		if pd > 0:
			parts.append("毒火:%d/s" % pd)
		var ls: float = float(item_def.get("lifesteal_chance", 0.0))
		if ls > 0.001:
			parts.append("吸血%d%%" % int(roundf(ls * 100.0)))
	elif cat == "armor":
		var d: int = int(item_def.get("defense", 0))
		if d > 0:
			parts.append("防+%d" % d)
		var hp: int = int(item_def.get("max_hp_bonus", 0))
		if hp > 0:
			parts.append("血+%d" % hp)
		var ab: int = int(item_def.get("attack_bonus", 0))
		if ab > 0:
			parts.append("攻+%d" % ab)
		var st: int = int(item_def.get("max_stamina_bonus", 0))
		if st > 0:
			parts.append("耐+%d" % st)
		var cb: float = float(item_def.get("crit_bonus", 0.0))
		if cb > 0.001:
			parts.append("暴+%d%%" % int(roundf(cb * 100.0)))
		var ls: float = float(item_def.get("lifesteal_chance", 0.0))
		if ls > 0.001:
			parts.append("吸血%d%%" % int(roundf(ls * 100.0)))
		var reg: float = float(item_def.get("hp_regen_sec", 0.0))
		if reg > 0.0:
			parts.append("%.1fs回1血" % reg)
	return " · ".join(parts)

