extends RefCounted
## Shared pixel-art UI styling & compact widget helpers for 480x270 viewport.

const COL_BG_DARK: Color = Color("#181425")
const COL_BG_MID: Color = Color("#262b44")
const COL_BG_PANEL: Color = Color("#1e2236")
const COL_BORDER: Color = Color("#5a6988")
const COL_BORDER_LIGHT: Color = Color("#8b9bb4")
const COL_GOLD: Color = Color("#feae34")
const COL_TEXT: Color = Color("#ffffff")
const COL_TEXT_MUTED: Color = Color("#c0cbdc")
const COL_HP_RED: Color = Color("#e43b44")
const COL_HP_BG: Color = Color("#3a1b2a")
const COL_POISON: Color = Color("#b55088")
const COL_SUCCESS: Color = Color("#63c74d")
const COL_DANGER: Color = Color("#e43b44")
const COL_BTN_NORMAL: Color = Color("#3a4466")
const COL_BTN_HOVER: Color = Color("#5a6988")
const COL_BTN_PRESSED: Color = Color("#262b44")
const COL_BTN_DISABLED: Color = Color("#1d2030")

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
	border_w: int = 2,
	pad_h: int = 4,
	pad_v: int = 3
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
	border_w: int = 1,
	pad_h: int = 4,
	pad_v: int = 2
) -> StyleBoxFlat:
	return make_panel_style(bg, border, border_w, pad_h, pad_v)


static func style_button(
	btn: Button,
	accent_border: Color = COL_BORDER_LIGHT,
	font_size: int = 9,
	bg_override: Color = Color(-1.0, -1.0, -1.0, -1.0)
) -> void:
	var normal_bg: Color = bg_override if bg_override.r >= 0.0 else COL_BTN_NORMAL
	var hover_bg: Color = normal_bg.lightened(0.18)
	var pressed_bg: Color = normal_bg.darkened(0.22)
	btn.add_theme_stylebox_override("normal", make_button_style(normal_bg, accent_border, 1, 4, 2))
	btn.add_theme_stylebox_override("hover", make_button_style(hover_bg, COL_GOLD, 1, 4, 2))
	btn.add_theme_stylebox_override("pressed", make_button_style(pressed_bg, COL_GOLD, 1, 4, 2))
	btn.add_theme_stylebox_override("focus", make_button_style(hover_bg, COL_GOLD, 1, 4, 2))
	btn.add_theme_stylebox_override("disabled", make_button_style(COL_BTN_DISABLED, COL_BG_MID, 1, 4, 2))
	btn.add_theme_font_size_override("font_size", font_size)
	btn.add_theme_color_override("font_color", COL_TEXT)
	btn.add_theme_color_override("font_hover_color", COL_TEXT)
	btn.add_theme_color_override("font_pressed_color", COL_GOLD)
	btn.add_theme_color_override("font_disabled_color", Color("#6a738b"))
	btn.focus_mode = Control.FOCUS_NONE


static func style_label(
	lbl: Label,
	font_size: int = 9,
	color: Color = COL_TEXT,
	with_outline: bool = true
) -> void:
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", color)
	if with_outline:
		lbl.add_theme_color_override("font_outline_color", Color("#0d0a16"))
		lbl.add_theme_constant_override("outline_size", 2)


static func get_item_display_name(item_id: String) -> String:
	if item_id.is_empty():
		return ""
	var item_def: Dictionary = DataRegistry.get_item(item_id)
	return String(item_def.get("name", item_id))


static func get_map_display_name(map_id: String) -> String:
	return String(MAP_DISPLAY_NAMES.get(map_id, map_id))


static func populate_item_icon(container: Control, item_id: String, icon_size: int = 16) -> void:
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
		cr.custom_minimum_size = Vector2(icon_size - 2, icon_size - 2)
		cr.size = Vector2(icon_size - 2, icon_size - 2)
		cr.position = Vector2(1, 1)
		cr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		container.add_child(cr)
