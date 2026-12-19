class_name UiTheme
extends RefCounted
## L'aspetto unico dell'interfaccia: colori, pannelli, pulsanti e barre in un solo Theme.
## Si costruisce in codice (niente file da tenere allineati) e si assegna alla finestra: ogni pannello lo eredita.

const INK: Color = Color("efe9d8")
const DIM: Color = Color("9aa3ad")
const GOLD: Color = Color("ffc23a")
const PANEL: Color = Color(0.06, 0.07, 0.09, 0.94)
const LINE: Color = Color(1.0, 0.62, 0.18, 0.28)
const BUTTON: Color = Color(0.14, 0.16, 0.19, 0.97)
const ACTION: Color = Color(0.32, 0.2, 0.04, 0.97)
const DANGER: Color = Color(0.42, 0.16, 0.07, 0.9)

## Varianti di tipo: si scelgono con `theme_type_variation`.
const TITLE: StringName = &"Title"
const DIM_LABEL: StringName = &"DimLabel"
const ACTION_BUTTON: StringName = &"ActionButton"
const SELECTED_BUTTON: StringName = &"SelectedButton"


static func box(color: Color, radius: int, border: Color = Color(0, 0, 0, 0), pad_x: float = 0.0, pad_y: float = 0.0) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(radius)
	if border.a > 0.0:
		style.border_color = border
		style.set_border_width_all(1)
	style.content_margin_left = pad_x
	style.content_margin_right = pad_x
	style.content_margin_top = pad_y
	style.content_margin_bottom = pad_y
	return style


static func make() -> Theme:
	var theme := Theme.new()
	theme.default_font_size = 16
	theme.set_color(&"font_color", &"Label", INK)
	theme.set_stylebox(&"panel", &"PanelContainer", box(PANEL, 14, LINE))

	var bold := FontVariation.new()
	bold.base_font = ThemeDB.fallback_font
	bold.variation_embolden = 0.7
	theme.set_type_variation(TITLE, &"Label")
	theme.set_font(&"font", TITLE, bold)
	theme.set_type_variation(DIM_LABEL, &"Label")
	theme.set_color(&"font_color", DIM_LABEL, DIM)

	_button_styles(theme, &"Button", BUTTON, LINE)
	theme.set_type_variation(ACTION_BUTTON, &"Button")
	_button_styles(theme, ACTION_BUTTON, ACTION, Color(1.0, 0.62, 0.18, 0.55))
	theme.set_type_variation(SELECTED_BUTTON, &"Button")
	_button_styles(theme, SELECTED_BUTTON, GOLD, GOLD)
	for state: StringName in [&"font_color", &"font_hover_color", &"font_pressed_color", &"font_hover_pressed_color"]:
		theme.set_color(state, SELECTED_BUTTON, Color(0.08, 0.07, 0.03))

	theme.set_stylebox(&"background", &"ProgressBar", box(Color(1, 1, 1, 0.1), 4))
	theme.set_stylebox(&"fill", &"ProgressBar", box(GOLD, 4))
	return theme


static func _button_styles(theme: Theme, type: StringName, color: Color, border: Color) -> void:
	theme.set_stylebox(&"normal", type, box(color, 10, border, 10.0, 6.0))
	theme.set_stylebox(&"hover", type, box(color.lightened(0.12), 10, border, 10.0, 6.0))
	theme.set_stylebox(&"pressed", type, box(GOLD, 10, GOLD, 10.0, 6.0))
	theme.set_stylebox(&"hover_pressed", type, box(GOLD.lightened(0.1), 10, GOLD, 10.0, 6.0))
	theme.set_stylebox(&"disabled", type, box(Color(color.r, color.g, color.b, 0.35), 10, Color(0, 0, 0, 0), 10.0, 6.0))
	theme.set_stylebox(&"focus", type, StyleBoxEmpty.new())
	theme.set_color(&"font_color", type, INK)
	theme.set_color(&"font_hover_color", type, Color.WHITE)
	theme.set_color(&"font_pressed_color", type, Color(0.08, 0.07, 0.03))
	theme.set_color(&"font_hover_pressed_color", type, Color(0.08, 0.07, 0.03))
	theme.set_color(&"font_disabled_color", type, Color(INK.r, INK.g, INK.b, 0.32))
	theme.set_font_size(&"font_size", type, 16)
