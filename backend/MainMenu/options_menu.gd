class_name PanelUstawien
extends Control
## Panel ustawień używany w menu głównym i w trakcie gry. Zmiany działają od razu.

var _siatka: GridContainer
var _odswiezanie: Array[Callable] = []


func _ready() -> void:
	theme = Motyw.motyw()
	var tlo: ColorRect = ColorRect.new()
	tlo.color = Color(0.05, 0.04, 0.09, 0.9)
	add_child(tlo)
	tlo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var srodek: CenterContainer = CenterContainer.new()
	add_child(srodek)
	srodek.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var kolumna: VBoxContainer = VBoxContainer.new()
	kolumna.add_theme_constant_override("separation", 14)
	srodek.add_child(kolumna)
	var tytul: Label = Label.new()
	tytul.text = "Ustawienia"
	tytul.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tytul.add_theme_font_size_override("font_size", 30)
	kolumna.add_child(tytul)
	_siatka = GridContainer.new()
	_siatka.columns = 2
	_siatka.add_theme_constant_override("h_separation", 28)
	_siatka.add_theme_constant_override("v_separation", 6)
	kolumna.add_child(_siatka)

	_nick()
	_wybor("Tryb okna", "okno", ["W oknie", "Pełny ekran bez ramek", "Pełny ekran"], [0, 1, 2])
	var nazwy: Array[String] = []
	var rozmiary: Array = []
	for rozmiar: Vector2i in Ustawienia.dostepne_rozdzielczosci():
		nazwy.append("%d x %d" % [rozmiar.x, rozmiar.y])
		rozmiary.append(rozmiar)
	_wybor("Rozdzielczość", "rozdzielczosc", nazwy, rozmiary)
	_przelacznik("Synchronizacja pionowa", "vsync")
	_wybor("Limit FPS", "limit_fps", ["Bez limitu", "30", "60", "120", "144", "240"], [0, 30, 60, 120, 144, 240])
	_wybor("Wygładzanie krawędzi", "wygladzanie", ["Wyłączone", "MSAA 2x", "MSAA 4x", "MSAA 8x"], [0, 1, 2, 3])
	_wybor("Jakość cieni", "cienie", ["Niska", "Średnia", "Wysoka"], [0, 1, 2])
	_suwak("Głośność", "glosnosc", 0.0, 1.0, 0.05, 100.0, "%")
	_suwak("Czułość myszy", "czulosc", 0.2, 3.0, 0.05, 100.0, "%")
	_suwak("Pole widzenia", "fov", 60.0, 100.0, 1.0, 1.0, "°")
	_przelacznik("Odwróć oś Y myszy", "odwroc_y")

	if Ustawienia.okno_w_edytorze():
		var uwaga: Label = Label.new()
		uwaga.text = "Gra działa w panelu edytora: tryb okna i rozdzielczość\nzadziałają po uruchomieniu w osobnym oknie."
		uwaga.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		uwaga.add_theme_color_override("font_color", Color("ffe14a"))
		kolumna.add_child(uwaga)
	var przyciski: HBoxContainer = HBoxContainer.new()
	przyciski.add_theme_constant_override("separation", 12)
	kolumna.add_child(przyciski)
	_przycisk(przyciski, "Przywróć domyślne", _na_domyslne)
	_przycisk(przyciski, "Gotowe", hide)
	visibility_changed.connect(_odswiez)
	_odswiez()


func _input(event: InputEvent) -> void:
	if is_visible_in_tree() and event.is_action_pressed("ui_cancel"):
		hide()
		get_viewport().set_input_as_handled()


func _odswiez() -> void:
	for funkcja: Callable in _odswiezanie:
		funkcja.call()


func _na_domyslne() -> void:
	Ustawienia.przywroc_domyslne()
	_odswiez()


func _wiersz(nazwa: String, pole: Control) -> void:
	var etykieta: Label = Label.new()
	etykieta.text = nazwa
	_siatka.add_child(etykieta)
	pole.custom_minimum_size = Vector2(300.0, 32.0)
	_siatka.add_child(pole)


func _nick() -> void:
	var pole: LineEdit = LineEdit.new()
	pole.max_length = Ustawienia.MAKS_NICK
	pole.placeholder_text = "Wpisz swój nick"
	# Zapis dopiero po wpisaniu, żeby w grze nie rozsyłać każdej litery.
	pole.text_submitted.connect(func(tekst: String) -> void: Ustawienia.ustaw("nick", tekst))
	pole.focus_exited.connect(func() -> void: Ustawienia.ustaw("nick", pole.text))
	_odswiezanie.append(func() -> void:
		if is_visible_in_tree():
			pole.text = Ustawienia.nick())
	_wiersz("Nick", pole)


func _wybor(nazwa: String, klucz: String, opisy: Array[String], wartosci: Array) -> void:
	var pole: OptionButton = OptionButton.new()
	for opis: String in opisy:
		pole.add_item(opis)
	pole.item_selected.connect(func(i: int) -> void: Ustawienia.ustaw(klucz, wartosci[i]))
	_odswiezanie.append(func() -> void: pole.select(wartosci.find(Ustawienia.wartosc(klucz))))
	_wiersz(nazwa, pole)


func _przelacznik(nazwa: String, klucz: String) -> void:
	var pole: CheckButton = CheckButton.new()
	pole.toggled.connect(func(wlaczony: bool) -> void: Ustawienia.ustaw(klucz, wlaczony))
	_odswiezanie.append(func() -> void: pole.set_pressed_no_signal(Ustawienia.wartosc(klucz)))
	_wiersz(nazwa, pole)


func _suwak(nazwa: String, klucz: String, od: float, do_ilu: float, krok: float, mnoznik: float, jednostka: String) -> void:
	var wiersz: HBoxContainer = HBoxContainer.new()
	var suwak: HSlider = HSlider.new()
	suwak.min_value = od
	suwak.max_value = do_ilu
	suwak.step = krok
	suwak.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	suwak.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var opis: Label = Label.new()
	opis.custom_minimum_size.x = 60.0
	opis.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	wiersz.add_child(suwak)
	wiersz.add_child(opis)
	var pokaz: Callable = func() -> void: opis.text = "%d%s" % [roundi(suwak.value * mnoznik), jednostka]
	suwak.value_changed.connect(func(nowa: float) -> void:
		Ustawienia.ustaw(klucz, nowa)
		pokaz.call())
	_odswiezanie.append(func() -> void:
		suwak.set_value_no_signal(Ustawienia.liczba(klucz))
		pokaz.call())
	_wiersz(nazwa, wiersz)


func _przycisk(rodzic: Node, tekst: String, funkcja: Callable) -> void:
	var przycisk: Button = Button.new()
	przycisk.text = tekst
	przycisk.custom_minimum_size.y = 42.0
	przycisk.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	przycisk.pressed.connect(funkcja)
	rodzic.add_child(przycisk)
