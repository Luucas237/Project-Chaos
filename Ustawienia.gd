extends Node
## Ustawienia gracza (autoload), zapisywane w user://ustawienia.cfg.
## Zmieniaj je przez ustaw(), wtedy od razu działają i się zapisują.

signal zmieniono(klucz: String)

enum Okno { W_OKNIE, BEZ_RAMEK, PELNY_EKRAN }

const PLIK: String = "user://ustawienia.cfg"
const SEKCJA: String = "gra"
const MAKS_NICK: int = 16
const ROZMIAR_UI: Vector2i = Vector2i(1152, 648)
const ROZDZIELCZOSCI: Array[Vector2i] = [
	Vector2i(1024, 576), Vector2i(1152, 648), Vector2i(1280, 720), Vector2i(1366, 768),
	Vector2i(1600, 900), Vector2i(1920, 1080), Vector2i(2560, 1440), Vector2i(3440, 1440), Vector2i(3840, 2160)]
const DOMYSLNE: Dictionary = {
	"nick": "",
	"okno": Okno.W_OKNIE,
	"rozdzielczosc": Vector2i(1280, 720),
	"vsync": true,
	"limit_fps": 0,
	"wygladzanie": 1,
	"cienie": 2,
	"glosnosc": 1.0,
	"czulosc": 1.0,
	"fov": 70.0,
	"odwroc_y": false,
}

var _wartosci: Dictionary = DOMYSLNE.duplicate()


func _ready() -> void:
	# Interfejs skaluje się z oknem, a grafika 3D rysuje się w pełnej rozdzielczości.
	var okno: Window = get_window()
	okno.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	okno.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	okno.content_scale_size = ROZMIAR_UI
	_wczytaj()
	for klucz: String in _wartosci:
		if klucz != "rozdzielczosc": # stosuje się razem z "okno"
			_zastosuj(klucz)


func wartosc(klucz: String) -> Variant:
	return _wartosci[klucz]


func liczba(klucz: String) -> float:
	return float(_wartosci[klucz])


func nick() -> String:
	return str(_wartosci["nick"])


func ustaw(klucz: String, nowa: Variant) -> void:
	if klucz == "nick":
		nowa = oczysc_nick(str(nowa))
	if _wartosci[klucz] == nowa:
		return
	_wartosci[klucz] = nowa
	_zastosuj(klucz)
	_zapisz()
	zmieniono.emit(klucz)


## Przywraca wszystko oprócz nicku.
func przywroc_domyslne() -> void:
	for klucz: String in DOMYSLNE:
		if klucz != "nick":
			ustaw(klucz, DOMYSLNE[klucz])


func oczysc_nick(tekst: String) -> String:
	var wynik: String = ""
	for znak: String in tekst:
		if znak.unicode_at(0) >= 32 and znak.unicode_at(0) != 127:
			wynik += znak
	return wynik.strip_edges().left(MAKS_NICK)


## Gra uruchomiona w panelu edytora nie może zmieniać swojego okna.
func okno_w_edytorze() -> bool:
	return Engine.is_embedded_in_editor()


## Rozdzielczości, które mieszczą się na ekranie.
func dostepne_rozdzielczosci() -> Array[Vector2i]:
	var ekran: Vector2i = DisplayServer.screen_get_size(get_window().current_screen)
	var wynik: Array[Vector2i] = []
	for rozmiar: Vector2i in ROZDZIELCZOSCI:
		if ekran.x <= 0 or (rozmiar.x <= ekran.x and rozmiar.y <= ekran.y):
			wynik.append(rozmiar)
	if ekran.x > 0 and not ekran in wynik:
		wynik.append(ekran)
	var obecna: Vector2i = _wartosci["rozdzielczosc"]
	if not obecna in wynik:
		wynik.append(obecna)
	return wynik


func _zastosuj(klucz: String) -> void:
	match klucz:
		"okno", "rozdzielczosc":
			_zastosuj_okno()
		"vsync":
			var wlaczony: bool = _wartosci["vsync"]
			DisplayServer.window_set_vsync_mode(
				DisplayServer.VSYNC_ENABLED if wlaczony else DisplayServer.VSYNC_DISABLED)
		"limit_fps":
			Engine.max_fps = _wartosci["limit_fps"]
		"wygladzanie":
			var poziomy: Array[Viewport.MSAA] = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X, Viewport.MSAA_8X]
			get_window().msaa_3d = poziomy[clampi(_wartosci["wygladzanie"], 0, 3)]
		"cienie":
			var rozmiary: Array[int] = [1024, 2048, 4096]
			RenderingServer.directional_shadow_atlas_set_size(rozmiary[clampi(_wartosci["cienie"], 0, 2)], true)
		"glosnosc":
			var glosnosc: float = liczba("glosnosc")
			var szyna: int = AudioServer.get_bus_index("Master")
			AudioServer.set_bus_volume_db(szyna, linear_to_db(maxf(glosnosc, 0.0001)))
			AudioServer.set_bus_mute(szyna, glosnosc <= 0.0)


func _zastosuj_okno() -> void:
	var okno: Window = get_window()
	var tryb: int = _wartosci["okno"]
	var rozmiar: Vector2i = _wartosci["rozdzielczosc"]
	var ekran: Vector2i = DisplayServer.screen_get_size(okno.current_screen)
	# Na pełnym ekranie okno ma zawsze rozmiar monitora, więc rozdzielczość zmienia jakość 3D.
	okno.scaling_3d_scale = 1.0
	if tryb != Okno.W_OKNIE and ekran.y > 0:
		okno.scaling_3d_scale = clampf(float(rozmiar.y) / float(ekran.y), 0.25, 1.0)
	if okno_w_edytorze():
		return
	match tryb:
		Okno.BEZ_RAMEK:
			okno.mode = Window.MODE_FULLSCREEN
		Okno.PELNY_EKRAN:
			okno.mode = Window.MODE_EXCLUSIVE_FULLSCREEN
		_:
			okno.mode = Window.MODE_WINDOWED
			okno.size = rozmiar
			var obszar: Rect2i = DisplayServer.screen_get_usable_rect(okno.current_screen)
			if obszar.size.x > 0:
				# Pasek tytułu nie może wyjść poza ekran.
				okno.position = (obszar.position + (obszar.size - rozmiar) / 2).max(obszar.position + Vector2i(0, 32))


func _wczytaj() -> void:
	var plik: ConfigFile = ConfigFile.new()
	if plik.load(PLIK) != OK:
		return
	for klucz: String in DOMYSLNE:
		var odczyt: Variant = plik.get_value(SEKCJA, klucz, DOMYSLNE[klucz])
		if typeof(odczyt) == typeof(DOMYSLNE[klucz]): # uszkodzony wpis zostaje domyślny
			_wartosci[klucz] = odczyt
	_wartosci["nick"] = oczysc_nick(nick())


func _zapisz() -> void:
	var plik: ConfigFile = ConfigFile.new()
	for klucz: String in _wartosci:
		plik.set_value(SEKCJA, klucz, _wartosci[klucz])
	if plik.save(PLIK) != OK:
		push_warning("Nie udało się zapisać ustawień.")
