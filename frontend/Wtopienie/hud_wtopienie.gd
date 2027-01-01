class_name HudWtopienie
extends CanvasLayer
## Pasek tuszu, życie, rodzaj ściany, podpowiedzi, misja ze znacznikiem celu i życie bossa.

const KOLOR_TUSZU: Color = Color("8f6bff")
const KOLOR_SZKICU: Color = Color("ff5a4a")

var _pasek: ProgressBar
var _wypelnienie: StyleBoxFlat
var _stan: Label
var _lup: Label
var _podpowiedz: Label
var _komunikat: Label
var _czas_komunikatu: float = 0.0
var _gracz: Zlodziej
var _pauza: VBoxContainer
var _sklad: Label
var _ustawienia: PanelUstawien
var _misja: Label
var _cel: Label
var _dzielnica: Label
var _znacznik: Label
var _boss: VBoxContainer
var _boss_imie: Label
var _boss_pasek: ProgressBar


func _ready() -> void:
	var lewy: VBoxContainer = VBoxContainer.new()
	lewy.position = Vector2(24.0, 18.0)
	add_child(lewy)
	_stan = _napis(lewy, 24)
	_pasek = ProgressBar.new()
	_pasek.custom_minimum_size = Vector2(320.0, 24.0)
	_pasek.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_pasek.show_percentage = false
	_wypelnienie = StyleBoxFlat.new()
	_wypelnienie.set_corner_radius_all(6)
	_pasek.add_theme_stylebox_override("fill", _wypelnienie)
	lewy.add_child(_pasek)
	_lup = _napis(lewy, 22)

	_zbuduj_misje()
	_zbuduj_bossa()
	_znacznik = _napis(self, 20)
	_znacznik.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_znacznik.add_theme_color_override("font_color", Color("ffd23f"))
	_znacznik.size = Vector2(120.0, 56.0)
	_dzielnica = _napis(self, 46)
	_dzielnica.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_dzielnica.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_dzielnica.offset_top = 200.0
	_dzielnica.modulate.a = 0.0

	_komunikat = _napis(self, 28)
	_komunikat.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_komunikat.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_komunikat.offset_top = 120.0
	_podpowiedz = _napis(self, 20)
	_podpowiedz.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_podpowiedz.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_podpowiedz.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_podpowiedz.offset_bottom = -16.0

	_pauza = VBoxContainer.new()
	_pauza.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_pauza.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_pauza.grow_vertical = Control.GROW_DIRECTION_BOTH
	add_child(_pauza)
	if NetworkManager.w_sieci() and multiplayer.is_server():
		_napis(_pauza, 24).text = "Twoje IP: " + "  lub  ".join(NetworkManager.adresy_lan())
	_sklad = _napis(_pauza, 22)
	_sklad.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var opcje: Button = Button.new()
	opcje.text = "Ustawienia"
	opcje.custom_minimum_size = Vector2(280.0, 48.0)
	opcje.focus_mode = Control.FOCUS_NONE
	opcje.pressed.connect(func() -> void: _ustawienia.show())
	_pauza.add_child(opcje)
	var powrot: Button = Button.new()
	powrot.text = "Wróć do menu"
	powrot.custom_minimum_size = Vector2(280.0, 48.0)
	powrot.focus_mode = Control.FOCUS_NONE # inaczej Spacja klikałaby go w trakcie gry
	powrot.pressed.connect(func() -> void: NetworkManager.wroc_do_menu())
	_pauza.add_child(powrot)
	_napis(_pauza, 20).text = "Esc: wróć do gry"
	var scena: PackedScene = load("res://backend/MainMenu/options_menu.tscn")
	_ustawienia = scena.instantiate()
	_ustawienia.hide()
	add_child(_ustawienia)


func ustaw_gracza(gracz: Zlodziej) -> void:
	_gracz = gracz
	_pasek.max_value = _gracz.maks_tusz
	_gracz.komunikat.connect(pokaz)


func ustaw_lup(zebrane: int, razem: int) -> void:
	_lup.text = "Wspomnienia: %d / %d" % [zebrane, razem]


func pokaz_dzielnice(nazwa: String) -> void:
	_dzielnica.text = nazwa
	var tween: Tween = create_tween()
	tween.tween_property(_dzielnica, "modulate:a", 1.0, 0.3)
	tween.tween_interval(1.8)
	tween.tween_property(_dzielnica, "modulate:a", 0.0, 0.6)


func pokaz(tekst: String, sekundy: float = 2.0) -> void:
	_komunikat.text = tekst
	_czas_komunikatu = sekundy


func _process(delta: float) -> void:
	_czas_komunikatu -= delta
	if _czas_komunikatu <= 0.0:
		_komunikat.text = ""
	_pauza.visible = _gracz == null or _gracz.menu_otwarte
	if _pauza.visible and Ulica.aktualna != null and NetworkManager.w_sieci():
		_sklad.text = "Gracze: " + ", ".join(PackedStringArray(Ulica.aktualna.nicki.values()))
	if _gracz == null:
		return
	_odswiez_misje()
	_odswiez_bossa()
	_pasek.max_value = _gracz.maks_tusz
	_pasek.value = _gracz.tusz
	_wypelnienie.bg_color = KOLOR_SZKICU if _gracz.jest_szkicem() else KOLOR_TUSZU
	var opis: String = "Życie: %d / %d" % [_gracz.zycie, _gracz.maks_zycie]
	if _gracz.jest_szkicem():
		opis += "   SZKIC"
	if _gracz.premia_uniku:
		opis += "   KONTRA!"
	match _gracz.stan:
		Zlodziej.Stan.W_3D:
			_podpowiedz.text = "WASD ruch   Shift bieg   Spacja skok   LPM cios   E wtopienie w ścianę"
		Zlodziej.Stan.W_SCIANIE:
			if is_instance_valid(_gracz.powierzchnia) and _gracz.powierzchnia.mozna_wejsc():
				opis += "   " + str(_gracz.powierzchnia.dane()["nazwa"])
			_podpowiedz.text = "A/D bieg   Spacja skok po oknach   S zeskok   E wyjście (u góry ściany: na dach)\nLPM ręka ze ściany   PPM Rozdarcie   Q przesiąknięcie"
		Zlodziej.Stan.UWIEZIONY:
			_podpowiedz.text = "JESTEŚ MALUNKIEM! Wciskaj E: jeszcze %d   (%.1f s)" % [_gracz.szarpniecia, _gracz.czas_uwiezienia]
	_stan.text = opis


# ---------------------------------------------------------------- misja i boss

func _zbuduj_misje() -> void:
	var prawy: VBoxContainer = VBoxContainer.new()
	add_child(prawy)
	prawy.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	prawy.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	prawy.offset_left = -384.0
	prawy.offset_right = -24.0
	prawy.offset_top = 18.0
	_misja = _napis(prawy, 24)
	_misja.add_theme_color_override("font_color", Color("ffd23f"))
	_cel = _napis(prawy, 19)
	for etykieta: Label in [_misja, _cel] as Array[Label]:
		etykieta.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		etykieta.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		etykieta.custom_minimum_size.x = 360.0


func _odswiez_misje() -> void:
	var misje: Misje = Ulica.aktualna.misje
	if misje.ukonczone():
		_misja.text = "Wszystkie misje ukończone"
		_cel.text = "Zbierz pozostałe wspomnienia"
		_znacznik.hide()
		return
	var dane: Dictionary = misje.dane_kroku()
	_misja.text = "Misja %d: %s" % [misje.misja + 1, Misje.MISJE[misje.misja]["nazwa"]]
	var opis: String = dane["opis"]
	if dane.has("cele"):
		var wszystkie: Array = dane["cele"]
		opis += "  (%d / %d)" % [misje.zerwane.size(), wszystkie.size()]
	if misje.niosacy != 0:
		opis += "\nNiesie: " + str(Ulica.aktualna.nicki.get(misje.niosacy, ""))
	if misje.ma_limit():
		opis += "\nZostało: %d s" % ceili(misje.czas)
	_cel.text = opis
	_cel.modulate = Color("ff8a7a") if misje.ma_limit() and misje.czas < 25.0 else Color.WHITE
	_ustaw_znacznik(misje.cele())


# Romb nad najbliższym celem. Gdy cel jest poza ekranem, romb trzyma się krawędzi.
func _ustaw_znacznik(cele: Array[Vector3]) -> void:
	var kamera: Camera3D = get_viewport().get_camera_3d()
	_znacznik.visible = not cele.is_empty() and kamera != null and not _pauza.visible
	if not _znacznik.visible:
		return
	var cel: Vector3 = cele[0]
	for inny: Vector3 in cele:
		if inny.distance_to(_gracz.global_position) < cel.distance_to(_gracz.global_position):
			cel = inny
	var ekran: Vector2 = get_viewport().get_visible_rect().size
	var miejsce: Vector2 = kamera.unproject_position(cel)
	if kamera.is_position_behind(cel):
		var w_bok: float = kamera.to_local(cel).x
		miejsce = Vector2(ekran.x if w_bok >= 0.0 else 0.0, ekran.y * 0.6)
	_znacznik.text = "◆\n%d m" % roundi(cel.distance_to(_gracz.global_position))
	miejsce -= Vector2(_znacznik.size.x * 0.5, _znacznik.size.y)
	_znacznik.position = miejsce.clamp(Vector2(0.0, 150.0), ekran - Vector2(_znacznik.size.x, 150.0))


func _zbuduj_bossa() -> void:
	_boss = VBoxContainer.new()
	add_child(_boss)
	_boss.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_boss.offset_left = -220.0
	_boss.offset_right = 220.0
	_boss.offset_top = 18.0
	_boss_imie = _napis(_boss, 24)
	_boss_imie.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boss_pasek = ProgressBar.new()
	_boss_pasek.custom_minimum_size.y = 20.0
	_boss_pasek.show_percentage = false
	var styl: StyleBoxFlat = StyleBoxFlat.new()
	styl.bg_color = Color("e8274b")
	styl.set_corner_radius_all(4)
	_boss_pasek.add_theme_stylebox_override("fill", styl)
	_boss.add_child(_boss_pasek)
	_boss.hide()


func _odswiez_bossa() -> void:
	_boss.hide()
	for wezel: Node in get_tree().get_nodes_in_group("wrogowie"):
		var wrog: Straznik = wezel
		if not wrog.jest_bossem() or not wrog.walczy() or wrog.global_position.distance_to(_gracz.global_position) > 30.0:
			continue
		_boss_imie.text = wrog.imie + ("   [PANCERZ]" if wrog.pancerz else "   BEZ PANCERZA!")
		_boss_pasek.max_value = wrog.maks_zycie
		_boss_pasek.value = wrog.zycie
		_boss.show()
		return


func _napis(rodzic: Node, wielkosc: int) -> Label:
	var etykieta: Label = Label.new()
	etykieta.add_theme_font_size_override("font_size", wielkosc)
	etykieta.add_theme_color_override("font_outline_color", Color("120e1c"))
	etykieta.add_theme_constant_override("outline_size", 8)
	etykieta.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rodzic.add_child(etykieta)
	return etykieta
