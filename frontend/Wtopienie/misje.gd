class_name Misje
extends Node
## Przebieg misji. O postępie decyduje host i rozsyła cały stan po każdej zmianie.
## Nową misję dodaje się w tabeli MISJE, a jej miejsca i przedmioty stawia w Ulica.tscn.

signal zmieniono

## Typy kroków: dotrzyj (cel = Dzielnica), pieczecie (cele), boss, zabierz, dostarcz.
const MISJE: Array[Dictionary] = [
	{"nazwa": "Maska Świątyni", "nagroda": "+1 życie. Brama Stacji jest otwarta!", "kroki": [
		{"typ": "dotrzyj", "cel": "PlacSwiatyni", "opis": "Przejdź przez bramę na wschodzie na Plac Świątyni"},
		{"typ": "pieczecie", "cele": ["PieczecOkna", "PieczecDziedziniec", "PieczecNeon"], "opis": "Zerwij pieczęcie. Dotkniesz ich tylko jako malunek na ścianie"},
		{"typ": "zabierz", "cel": "Maska", "opis": "Krata opadła. Zabierz Maskę ze świątyni"},
		{"typ": "dostarcz", "cel": "Kryjowka", "przedmiot": "Maska", "opis": "Zanieś Maskę do kryjówki na zachodzie ulicy"}]},
	{"nazwa": "Serce Miasta", "nagroda": "+25 tuszu. Miasto znów pamięta!", "kroki": [
		{"typ": "dotrzyj", "cel": "Stacja", "opis": "Wejdź na Stację za Placem Świątyni"},
		{"typ": "dotrzyj", "cel": "PeronWschodni", "opis": "Wtop się w pociąg, przejedź nad przepaścią i wyjdź na drugim peronie"},
		{"typ": "boss", "cel": "Kapitan", "opis": "Pokonaj Kapitana. Rozdarcie zrywa pancerz, a falę przeczekasz w ścianie"},
		{"typ": "zabierz", "cel": "Serce", "opis": "Zabierz Serce Miasta"},
		{"typ": "dostarcz", "cel": "Kryjowka", "przedmiot": "Serce", "czas": 100.0, "opis": "ALARM! Wróć z Sercem do kryjówki"}]},
]
const CO_ILE_ALARM: float = 4.0

var misja: int = 0
var krok: int = 0
var zerwane: Array = []
## id sieciowe gracza niosącego skarb, 0 = nikt
var niosacy: int = 0
var czas: float = 0.0

var _alarm: float = 0.0

@onready var _ulica: Ulica = get_parent()


func _ready() -> void:
	_zastosuj.call_deferred()


func ukonczone() -> bool:
	return misja >= MISJE.size()


func dane_kroku() -> Dictionary:
	if ukonczone():
		return {}
	var kroki: Array = MISJE[misja]["kroki"]
	return kroki[krok]


func ma_limit() -> bool:
	return dane_kroku().has("czas")


func niosacy_przedmiot() -> String:
	return str(dane_kroku().get("przedmiot", "")) if niosacy != 0 else ""


## Czy ten przedmiot jest teraz celem.
func mozna_wziac(nazwa: String) -> bool:
	var dane: Dictionary = dane_kroku()
	match str(dane.get("typ", "")):
		"pieczecie":
			return nazwa in dane["cele"] and not nazwa in zerwane
		"zabierz":
			return nazwa == dane["cel"]
	return false


## Miejsca, które wskazuje znacznik na ekranie.
func cele() -> Array[Vector3]:
	var wynik: Array[Vector3] = []
	var dane: Dictionary = dane_kroku()
	var nazwy: Array = dane.get("cele", [dane.get("cel", "")])
	for nazwa: String in nazwy:
		if nazwa in zerwane or nazwa == "":
			continue
		var wezel: Node3D = _znajdz(nazwa)
		if wezel != null:
			wynik.append(wezel.global_position + Vector3.UP * (0.0 if wezel is CelMisji else 1.5))
	return wynik


# ---------------------------------------------------------------- przebieg (host)

func _physics_process(delta: float) -> void:
	if ma_limit():
		czas = maxf(czas - delta, 0.0)
	if not multiplayer.is_server() or ukonczone():
		return
	var dane: Dictionary = dane_kroku()
	match str(dane["typ"]):
		"dotrzyj":
			for id: int in _ulica.numery:
				if _jest_w(id, dane["cel"]):
					_dalej()
					return
		"boss":
			var boss: Node = _znajdz(dane["cel"])
			if boss == null or boss.is_queued_for_deletion():
				_dalej()
		"dostarcz":
			if _jest_w(niosacy, dane["cel"]):
				_dalej()
			elif ma_limit() and czas <= 0.0:
				_upusc("Czas minął! Skarb wrócił na miejsce.")
			elif ma_limit():
				_zaalarmuj(delta)


# W czasie ucieczki strażnicy po drodze co chwilę słyszą niosącego.
func _zaalarmuj(delta: float) -> void:
	_alarm -= delta
	var uciekinier: Zlodziej = _ulica.gracz(niosacy)
	if _alarm <= 0.0 and uciekinier != null:
		_alarm = CO_ILE_ALARM
		_ulica.halas(uciekinier.global_position, 16.0)


func _jest_w(id: int, nazwa: String) -> bool:
	var kto: Zlodziej = _ulica.gracz(id)
	var obszar: Dzielnica = _znajdz(nazwa) as Dzielnica
	return kto != null and obszar != null and kto.w_3d() and obszar.zawiera(kto.global_position)


func _dalej() -> void:
	var komunikat: String = ""
	krok += 1
	var kroki: Array = MISJE[misja]["kroki"]
	if krok >= kroki.size():
		komunikat = "MISJA UKOŃCZONA: %s\n%s" % [MISJE[misja]["nazwa"], MISJE[misja]["nagroda"]]
		misja += 1
		krok = 0
		zerwane = []
		niosacy = 0
	czas = float(dane_kroku().get("czas", 0.0))
	_alarm = 0.0
	_rozeslij(komunikat)


# Skarb wraca na miejsce, a drużyna o krok w misji.
func _upusc(komunikat: String) -> void:
	niosacy = 0
	krok -= 1
	czas = 0.0
	_rozeslij(komunikat)


## Wołane przez Ulicę, gdy niosący wyszedł z gry.
func gracz_wyszedl(id: int) -> void:
	if multiplayer.is_server() and id == niosacy:
		_upusc("Niosący wyszedł z gry. Skarb wrócił na miejsce.")


func zglos_smierc() -> void:
	if niosacy != 0 and niosacy == multiplayer.get_unique_id():
		_smierc.rpc_id(1)


@rpc("any_peer", "call_local", "reliable")
func _smierc() -> void:
	if multiplayer.is_server() and niosacy != 0 and _nadawca() == niosacy:
		_upusc("Niosący zmazany! Skarb wrócił na miejsce.")


func wez(nazwa: String) -> void:
	_popros.rpc_id(1, nazwa)


@rpc("any_peer", "call_local", "reliable")
func _popros(nazwa: String) -> void:
	var id: int = _nadawca()
	if not multiplayer.is_server() or not _ulica.numery.has(id) or not mozna_wziac(nazwa):
		return
	var cel: Node3D = _znajdz(nazwa)
	Ulica.rozbryzg(cel.global_position, Vector3.UP, 30, Color("ffd23f"))
	if dane_kroku()["typ"] == "zabierz":
		Ulica.napis(cel.global_position + Vector3.UP, "MAMY TO!", Color("ffd23f"))
		niosacy = id
		_dalej()
		return
	Ulica.napis(cel.global_position + Vector3.UP * 0.8, "ZERWANA!", Color("ff5a4a"))
	zerwane.append(nazwa)
	var wszystkie: Array = dane_kroku()["cele"]
	if zerwane.size() >= wszystkie.size():
		_dalej()
	else:
		_rozeslij("Pieczęć zerwana: %d / %d" % [zerwane.size(), wszystkie.size()])


func _nadawca() -> int:
	var id: int = multiplayer.get_remote_sender_id()
	return id if id != 0 else 1


# ---------------------------------------------------------------- stan u wszystkich

func zapisz_stan() -> Array:
	return [misja, krok, zerwane, niosacy, czas]


func wczytaj_stan(stan: Array) -> void:
	misja = stan[0]
	krok = stan[1]
	zerwane = stan[2]
	niosacy = stan[3]
	czas = stan[4]
	_zastosuj()


func _rozeslij(komunikat: String) -> void:
	for id: int in _ulica._inni():
		_przyjmij.rpc_id(id, zapisz_stan(), komunikat)
	_zastosuj()
	_powiedz(komunikat)


@rpc("authority", "call_remote", "reliable")
func _przyjmij(stan: Array, komunikat: String) -> void:
	wczytaj_stan(stan)
	_powiedz(komunikat)


func _powiedz(komunikat: String) -> void:
	if komunikat != "":
		_ulica.pokaz(komunikat, 7.0 if "\n" in komunikat else 3.0)


# Ustawia świat według stanu misji. Można wołać wiele razy, także u dołączającego.
func _zastosuj() -> void:
	for wezel: Node in get_tree().get_nodes_in_group("cel_misji"):
		var cel: CelMisji = wezel
		cel.visible = _widoczny(cel)
	if misja > 0 or krok > 1:
		_otworz("Krata")
	if misja > 0:
		_otworz("BramaStacji")
	_nagrodz()
	zmieniono.emit()


func _widoczny(cel: CelMisji) -> bool:
	match cel.rodzaj:
		CelMisji.Rodzaj.PIECZEC:
			return misja == 0 and krok <= 1 and not String(cel.name) in zerwane
		CelMisji.Rodzaj.MASKA:
			return misja == 0
		_:
			return misja <= 1


func _otworz(nazwa: String) -> void:
	var brama: Powierzchnia = _ulica.get_node_or_null(nazwa) as Powierzchnia
	if brama != null and not brama.is_queued_for_deletion():
		brama.queue_free()


func _nagrodz() -> void:
	var ja: Zlodziej = _ulica.lokalny
	if ja == null:
		return
	var nowe_zycie: int = Zlodziej.MAKS_ZYCIE + (1 if misja >= 1 else 0)
	ja.zycie += nowe_zycie - ja.maks_zycie
	ja.maks_zycie = nowe_zycie
	ja.maks_tusz = 125.0 if misja >= 2 else 100.0


func _znajdz(nazwa: String) -> Node3D:
	var wezel: Node3D = _ulica.get_node_or_null(nazwa) as Node3D
	if wezel != null:
		return wezel
	for cel: Node in get_tree().get_nodes_in_group("cel_misji"): # pieczęcie są dziećmi ścian
		if String(cel.name) == nazwa:
			return cel as Node3D
	return null
