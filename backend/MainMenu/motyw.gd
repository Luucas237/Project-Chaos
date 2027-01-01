class_name Motyw
## Wspólny wygląd menu: ciemny tusz, neonowy róż i pochyłe przyciski.

const TUSZ: Color = Color("120e1c")
const ROZ: Color = Color("ff3fa4")
const PAPIER: Color = Color("f6ecd8")
const FIOLET: Color = Color("8f6bff")

static var _motyw: Theme


static func motyw() -> Theme:
	if _motyw != null:
		return _motyw
	_motyw = Theme.new()
	_motyw.default_font_size = 18
	for typ: String in ["Button", "OptionButton"] as Array[String]:
		_motyw.set_stylebox("normal", typ, _pudelko(Color(TUSZ, 0.82), Color(PAPIER, 0.25)))
		_motyw.set_stylebox("hover", typ, _pudelko(ROZ, ROZ))
		_motyw.set_stylebox("pressed", typ, _pudelko(FIOLET, FIOLET))
		_motyw.set_stylebox("disabled", typ, _pudelko(Color(TUSZ, 0.5), Color(PAPIER, 0.1)))
		var fokus: StyleBoxFlat = _pudelko(Color.TRANSPARENT, ROZ)
		fokus.draw_center = false
		_motyw.set_stylebox("focus", typ, fokus)
		_motyw.set_color("font_color", typ, PAPIER)
		_motyw.set_color("font_hover_color", typ, Color.WHITE)
	for stan: String in ["normal", "hover", "pressed", "hover_pressed"] as Array[String]:
		_motyw.set_stylebox(stan, "CheckButton", StyleBoxEmpty.new())
	var pole: StyleBoxFlat = _pudelko(Color(TUSZ, 0.9), Color(PAPIER, 0.35))
	pole.skew = Vector2.ZERO
	_motyw.set_stylebox("normal", "LineEdit", pole)
	var pole_fokus: StyleBoxFlat = pole.duplicate()
	pole_fokus.border_color = ROZ
	_motyw.set_stylebox("focus", "LineEdit", pole_fokus)
	_motyw.set_color("font_color", "Label", PAPIER)
	return _motyw


static func gruba_czcionka() -> FontVariation:
	var czcionka: FontVariation = FontVariation.new()
	czcionka.base_font = ThemeDB.fallback_font
	czcionka.variation_embolden = 1.3
	# Pochylenie jak w tytułach anime.
	czcionka.variation_transform = Transform2D(Vector2(1.0, 0.0), Vector2(0.2, 1.0), Vector2.ZERO)
	return czcionka


static func _pudelko(tlo: Color, ramka: Color) -> StyleBoxFlat:
	var styl: StyleBoxFlat = StyleBoxFlat.new()
	styl.bg_color = tlo
	styl.border_color = ramka
	styl.border_width_left = 4
	styl.border_width_bottom = 1
	styl.skew = Vector2(0.15, 0.0)
	styl.content_margin_left = 16.0
	styl.content_margin_right = 16.0
	styl.content_margin_top = 4.0
	styl.content_margin_bottom = 4.0
	return styl
