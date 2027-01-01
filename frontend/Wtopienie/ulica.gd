class_name Ulica
extends Node3D
## Poziom z Wtopieniem, solo i w LAN. Cała synchronizacja idzie przez ten węzeł.
## Każdy steruje własną postacią, a host rządzi strażnikami, yokai, łupem i ścianami.
## Solo to samo działa lokalnie: gracz jest wtedy hostem bez innych graczy.

const SCENA_GRACZA: String = "res://frontend/Wtopienie/zlodziej.tscn"
const CO_ILE_WYSYLAC: float = 0.05

static var aktualna: Ulica

var lokalny: Zlodziej
## id sieciowe -> numer gracza (0-3)
var numery: Dictionary = {}
## id sieciowe -> nick
var nicki: Dictionary = {}

var _razem: int = 0
var _zabrane: Array[String] = []
var _zniszczone: Array[String] = []
var _do_wyslania: float = 0.0
var _do_zgloszenia: float = 0.0
var _dzielnica: Dzielnica

@onready var misje: Misje = $Misje
@onready var _hud: HudWtopienie = $HUD
@onready var _gracze: Node3D = $Gracze
@onready var _start: Marker3D = $Start


func _enter_tree() -> void:
	aktualna = self


func _exit_tree() -> void:
	if aktualna == self:
		aktualna = null


func _ready() -> void:
	_razem = get_tree().get_nodes_in_group("lup").size()
	_hud.ustaw_lup(0, _razem)
	multiplayer.peer_disconnected.connect(_usun_gracza)
	Ustawienia.zmieniono.connect(_na_zmiane_ustawien)
	if multiplayer.is_server():
		_dodaj_gracza(1, 0, _wolny_nick(Ustawienia.nick(), 1, 0))
	else:
		_hud.pokaz("Dołączam do gry...", 5.0)


func _physics_process(delta: float) -> void:
	if lokalny == null:
		# Host mógł jeszcze nie wczytać poziomu, więc zgłaszamy się do skutku.
		_do_zgloszenia -= delta
		if _do_zgloszenia <= 0.0:
			_do_zgloszenia = 0.5
			_zglos_gotowosc.rpc_id(1, Ustawienia.nick())
		return
	_sprawdz_dzielnice()
	_do_wyslania -= delta
	if _do_wyslania > 0.0 or numery.size() < 2:
		return
	_do_wyslania = CO_ILE_WYSYLAC
	var stan_gracza: Array = lokalny.zapisz_stan()
	for id: int in _inni():
		_stan_gracza.rpc_id(id, stan_gracza)
	if multiplayer.is_server():
		var stan_swiata: Dictionary = _zapisz_swiat()
		for id: int in _inni():
			_stan_swiata.rpc_id(id, stan_swiata)


func pokaz(tekst: String, sekundy: float = 2.0) -> void:
	_hud.pokaz(tekst, sekundy)


# Wejście do nowej dzielnicy pokazuje jej nazwę i przenosi tam punkt odrodzenia.
func _sprawdz_dzielnice() -> void:
	if not lokalny.w_3d() or not lokalny.is_on_floor():
		return
	for wezel: Node in get_tree().get_nodes_in_group("dzielnica"):
		var obszar: Dzielnica = wezel
		if not obszar.odradza or obszar == _dzielnica or not obszar.zawiera(lokalny.global_position):
			continue
		if _dzielnica != null:
			_hud.pokaz_dzielnice(obszar.nazwa)
		_dzielnica = obszar
		lokalny.ustaw_odrodzenie(obszar.punkt_odrodzenia(numery[multiplayer.get_unique_id()]))
		return


func gracz(id: int) -> Zlodziej:
	return _gracze.get_node_or_null(str(id)) as Zlodziej


func _inni() -> Array[int]:
	var wynik: Array[int] = []
	var polaczeni: PackedInt32Array = multiplayer.get_peers()
	for id: int in numery:
		if id in polaczeni:
			wynik.append(id)
	return wynik


# ---------------------------------------------------------------- dołączanie

@rpc("any_peer", "call_remote", "reliable")
func _zglos_gotowosc(nick: String) -> void:
	if not multiplayer.is_server():
		return
	var nowy: int = multiplayer.get_remote_sender_id()
	if not numery.has(nowy):
		var numer: int = 0
		while numer in numery.values():
			numer += 1
		var wolny: String = _wolny_nick(nick, nowy, numer)
		for id: int in _inni():
			_dodaj_gracza.rpc_id(id, nowy, numer, wolny)
		_dodaj_gracza(nowy, numer, wolny)
	_przyjmij_swiat.rpc_id(nowy, numery, nicki, _zabrane, _zniszczone, misje.zapisz_stan())


@rpc("authority", "call_remote", "reliable")
func _przyjmij_swiat(obecni: Dictionary, ich_nicki: Dictionary, zabrane: Array, zniszczone: Array,
		stan_misji: Array) -> void:
	if lokalny != null:
		return
	for nazwa: String in zniszczone:
		var sciana: Node = get_node_or_null(nazwa)
		if sciana != null:
			sciana.queue_free()
	for nazwa: String in zabrane:
		_usun_lup(nazwa, false)
	for id: int in obecni:
		_dodaj_gracza(id, obecni[id], ich_nicki[id])
	misje.wczytaj_stan(stan_misji)


@rpc("authority", "call_remote", "reliable")
func _dodaj_gracza(id: int, numer: int, nick: String) -> void:
	if numery.has(id):
		return
	numery[id] = numer
	nicki[id] = nick
	var scena: PackedScene = load(SCENA_GRACZA)
	var nowy: Zlodziej = scena.instantiate()
	nowy.name = str(id)
	nowy.numer = numer
	nowy.nick = nick
	nowy.zdalny = id != multiplayer.get_unique_id()
	nowy.transform = _start.transform.translated_local(Vector3(float(numer) * 1.2 - 1.8 if numer > 0 else 0.0, 0.0, 0.0))
	_gracze.add_child(nowy)
	if nowy.zdalny:
		_hud.pokaz("%s dołącza do gry" % nick)
	else:
		lokalny = nowy
		_hud.ustaw_gracza(nowy)


func _usun_gracza(id: int) -> void:
	if not numery.has(id):
		return
	_hud.pokaz("%s wychodzi z gry" % nicki[id])
	numery.erase(id)
	nicki.erase(id)
	misje.gracz_wyszedl(id)
	var stary: Zlodziej = gracz(id)
	if stary != null:
		stary.queue_free()


# ---------------------------------------------------------------- nicki

# Pusty nick zamienia na "Gracz N", a powtórzonemu dopisuje numer.
func _wolny_nick(nick: String, id: int, numer: int) -> String:
	var podstawa: String = Ustawienia.oczysc_nick(nick)
	if podstawa == "":
		podstawa = "Gracz %d" % (numer + 1)
	var zajete: Array[String] = []
	for inny: int in nicki:
		if inny != id:
			zajete.append(str(nicki[inny]))
	var wynik: String = podstawa
	var licznik: int = 2
	while wynik in zajete:
		wynik = "%s (%d)" % [podstawa, licznik]
		licznik += 1
	return wynik


func _na_zmiane_ustawien(klucz: String) -> void:
	if klucz == "nick" and lokalny != null:
		_popros_o_nick.rpc_id(1, Ustawienia.nick())


@rpc("any_peer", "call_local", "reliable")
func _popros_o_nick(nick: String) -> void:
	if not multiplayer.is_server():
		return
	var id: int = multiplayer.get_remote_sender_id()
	if id == 0:
		id = 1
	if not numery.has(id):
		return
	var nowy: String = _wolny_nick(nick, id, numery[id])
	for inny: int in _inni():
		_ustaw_nick.rpc_id(inny, id, nowy)
	_ustaw_nick(id, nowy)


@rpc("authority", "call_remote", "reliable")
func _ustaw_nick(id: int, nick: String) -> void:
	if not nicki.has(id):
		return
	nicki[id] = nick
	gracz(id).nick = nick


# ---------------------------------------------------------------- stały strumień stanu

@rpc("any_peer", "call_remote", "unreliable_ordered")
func _stan_gracza(stan: Array) -> void:
	var nadawca: Zlodziej = gracz(multiplayer.get_remote_sender_id())
	if nadawca != null and nadawca.zdalny:
		nadawca.wczytaj_stan(stan)


func _zapisz_swiat() -> Dictionary:
	var wrogowie: Dictionary = {}
	for wezel: Node in get_tree().get_nodes_in_group("wrogowie"):
		var wrog: Straznik = wezel
		if not wrog.is_queued_for_deletion():
			wrogowie[String(wrog.name)] = wrog.zapisz_stan()
	var duchy: Dictionary = {}
	for wezel: Node in get_tree().get_nodes_in_group("yokai"):
		var yokai: Yokai = wezel
		if not yokai.is_queued_for_deletion():
			duchy[String(yokai.name)] = yokai.zapisz_stan()
	var ruchome: Dictionary = {}
	for wezel: Node in get_children():
		var sciana: Powierzchnia = wezel as Powierzchnia
		if sciana != null and sciana.ruchoma():
			ruchome[String(sciana.name)] = sciana.czas
	return {"wrogowie": wrogowie, "duchy": duchy, "ruchome": ruchome}


@rpc("authority", "call_remote", "unreliable_ordered")
func _stan_swiata(stan: Dictionary) -> void:
	var wrogowie: Dictionary = stan["wrogowie"]
	for wezel: Node in get_tree().get_nodes_in_group("wrogowie"):
		var wrog: Straznik = wezel
		if wrogowie.has(String(wrog.name)):
			wrog.wczytaj_stan(wrogowie[String(wrog.name)])
		else:
			wrog.queue_free() # pokonany u hosta
	var duchy: Dictionary = stan["duchy"]
	for wezel: Node in get_tree().get_nodes_in_group("yokai"):
		var yokai: Yokai = wezel
		if duchy.has(String(yokai.name)):
			yokai.wczytaj_stan(duchy[String(yokai.name)])
		elif not yokai.is_queued_for_deletion():
			yokai.zmaz()
	var ruchome: Dictionary = stan["ruchome"]
	for nazwa: String in ruchome:
		var sciana: Powierzchnia = get_node_or_null(nazwa) as Powierzchnia
		if sciana != null:
			sciana.czas = ruchome[nazwa]


# ---------------------------------------------------------------- prośby do hosta
# rpc_id(1, ...) z "call_local" u hosta i solo wykonuje się od razu na miejscu.

func uderz(wrog: Straznik, obrazenia: int, kierunek: Vector3, przebij: bool) -> void:
	_uderz.rpc_id(1, String(wrog.name), obrazenia, kierunek, przebij)


@rpc("any_peer", "call_local", "reliable")
func _uderz(nazwa: String, obrazenia: int, kierunek: Vector3, przebij: bool) -> void:
	var wrog: Straznik = get_node_or_null(nazwa) as Straznik
	if multiplayer.is_server() and wrog != null:
		wrog.oberwij(obrazenia, kierunek, przebij)


func wciagnij(wrog: Straznik, punkt: Vector3, normalna: Vector3) -> void:
	_wciagnij.rpc_id(1, String(wrog.name), punkt, normalna)


@rpc("any_peer", "call_local", "reliable")
func _wciagnij(nazwa: String, punkt: Vector3, normalna: Vector3) -> void:
	var wrog: Straznik = get_node_or_null(nazwa) as Straznik
	if multiplayer.is_server() and wrog != null:
		wrog.wciagnij(punkt, normalna)


func halas(miejsce: Vector3, zasieg: float) -> void:
	_halas.rpc_id(1, miejsce, zasieg)


@rpc("any_peer", "call_local", "reliable")
func _halas(miejsce: Vector3, zasieg: float) -> void:
	if not multiplayer.is_server():
		return
	for wezel: Node in get_tree().get_nodes_in_group("wrogowie"):
		var wrog: Straznik = wezel
		if wrog.global_position.distance_to(miejsce) < zasieg:
			wrog.uslysz(miejsce)


func zmaz_yokai(yokai: Yokai) -> void:
	_zmien_yokai.rpc_id(1, String(yokai.name), 0.0)


func oglusz_yokai(yokai: Yokai, sekundy: float) -> void:
	_zmien_yokai.rpc_id(1, String(yokai.name), sekundy)


@rpc("any_peer", "call_local", "reliable")
func _zmien_yokai(nazwa: String, ogluszenie: float) -> void:
	if not multiplayer.is_server():
		return
	for wezel: Node in get_tree().get_nodes_in_group("yokai"):
		var yokai: Yokai = wezel
		if String(yokai.name) != nazwa or yokai.is_queued_for_deletion():
			continue
		if ogluszenie > 0.0:
			yokai.ogluszenie(ogluszenie)
		else:
			yokai.zmaz()


func zabierz_lup(lup: Lup) -> void:
	_popros_o_lup.rpc_id(1, String(lup.name))


@rpc("any_peer", "call_local", "reliable")
func _popros_o_lup(nazwa: String) -> void:
	if not multiplayer.is_server() or nazwa in _zabrane or not get_node_or_null(nazwa) is Lup:
		return
	for id: int in _inni():
		_usun_lup.rpc_id(id, nazwa, true)
	_usun_lup(nazwa, true)


@rpc("authority", "call_remote", "reliable")
func _usun_lup(nazwa: String, z_efektem: bool) -> void:
	var lup: Lup = get_node_or_null(nazwa) as Lup
	if lup == null or nazwa in _zabrane:
		return
	_zabrane.append(nazwa)
	if z_efektem:
		lup.pokaz_zabranie()
	lup.queue_free()
	_hud.ustaw_lup(_zabrane.size(), _razem)
	if _zabrane.size() == _razem:
		_hud.pokaz("Całe miasto okradzione! Wszystkie wspomnienia są wasze.", 10.0)


func rozerwij(sciana: Powierzchnia, punkt: Vector3, kierunek: Vector3) -> void:
	_popros_o_rozerwanie.rpc_id(1, String(sciana.name), punkt, kierunek)


@rpc("any_peer", "call_local", "reliable")
func _popros_o_rozerwanie(nazwa: String, punkt: Vector3, kierunek: Vector3) -> void:
	var sciana: Powierzchnia = get_node_or_null(nazwa) as Powierzchnia
	if not multiplayer.is_server() or nazwa in _zniszczone or sciana == null or not sciana.zniszczalna:
		return
	_zniszczone.append(nazwa)
	for id: int in _inni():
		_rozerwij.rpc_id(id, nazwa, punkt, kierunek)
	_rozerwij(nazwa, punkt, kierunek)


@rpc("authority", "call_remote", "reliable")
func _rozerwij(nazwa: String, punkt: Vector3, kierunek: Vector3) -> void:
	var sciana: Powierzchnia = get_node_or_null(nazwa) as Powierzchnia
	if sciana != null:
		sciana.rozerwij(punkt, kierunek)


# ---------------------------------------------------------------- host do gracza

## Cios strażnika. O trafieniu decyduje właściciel postaci, więc unik działa mimo opóźnienia.
func traf_gracza(cel: Zlodziej, od: Vector3) -> void:
	if cel.zdalny:
		_trafiono.rpc_id(int(String(cel.name)), od)
	else:
		cel.trafiony(od)


@rpc("authority", "call_remote", "reliable")
func _trafiono(od: Vector3) -> void:
	if lokalny != null:
		lokalny.trafiony(od)


# ---------------------------------------------------------------- efekty widoczne u wszystkich

static func napis(pozycja: Vector3, tekst: String, kolor: Color) -> void:
	if aktualna == null:
		return
	aktualna._napis(pozycja, tekst, kolor)
	for id: int in aktualna._inni():
		aktualna._napis.rpc_id(id, pozycja, tekst, kolor)


@rpc("any_peer", "call_remote", "unreliable")
func _napis(pozycja: Vector3, tekst: String, kolor: Color) -> void:
	Efekty.napis(self, pozycja, tekst.left(24), kolor)


static func rozbryzg(pozycja: Vector3, kierunek: Vector3, ile: int, kolor: Color = Color("1b1430")) -> void:
	if aktualna == null:
		return
	aktualna._rozbryzg(pozycja, kierunek, ile, kolor)
	for id: int in aktualna._inni():
		aktualna._rozbryzg.rpc_id(id, pozycja, kierunek, ile, kolor)


@rpc("any_peer", "call_remote", "unreliable")
func _rozbryzg(pozycja: Vector3, kierunek: Vector3, ile: int, kolor: Color) -> void:
	Efekty.rozbryzg(self, pozycja, kierunek, clampi(ile, 1, 80), kolor)
