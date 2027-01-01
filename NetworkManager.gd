extends Node
## Gra w sieci LAN (autoload). Host jest jednocześnie serwerem i graczem.
## Host co sekundę rozgłasza się w sieci, więc inni widzą go na liście bez wpisywania IP.

signal lista_gier_zmieniona
signal blad(tekst: String)

const PORT: int = 24565 # UDP, gra
const PORT_WYKRYWANIA: int = 24566 # UDP, lista gier
const MAKS_GRACZY: int = 4
const WERSJA: int = 3 # zwiększ po zmianie RPC, żeby stare wersje się nie łączyły
const ZNACZNIK: String = "project-chaos"
const SCENA_GRY: String = "res://frontend/Wtopienie/Ulica.tscn"
const SCENA_MENU: String = "res://backend/MainMenu/main_menu.tscn"
const SCENA_LAN: String = "res://backend/MainMenu/multiplayer_menu.tscn"
const LIMIT_LACZENIA: float = 6.0

## id gry -> {"ip", "nick", "graczy", "czas"}
var gry: Dictionary = {}
## Powód powrotu do menu, do pokazania po zmianie sceny.
var ostatni_komunikat: String = ""

var _nadajnik: PacketPeerUDP
var _odbiornik: PacketPeerUDP
var _odliczanie: float = 0.0
var _laczenie: float = 0.0
var _id_gry: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	multiplayer.connected_to_server.connect(_na_polaczenie)
	multiplayer.connection_failed.connect(_na_nieudane.bind("Nie udało się połączyć."))
	multiplayer.server_disconnected.connect(_na_utrate_hosta)


func w_sieci() -> bool:
	return multiplayer.multiplayer_peer is ENetMultiplayerPeer


func hostuj() -> bool:
	rozlacz()
	var peer: ENetMultiplayerPeer = ENetMultiplayerPeer.new()
	if peer.create_server(PORT, MAKS_GRACZY - 1) != OK:
		blad.emit("Nie można założyć gry. Port %d jest zajęty, może gra już działa?" % PORT)
		return false
	multiplayer.multiplayer_peer = peer
	_id_gry = randi()
	_nadajnik = PacketPeerUDP.new()
	_nadajnik.set_broadcast_enabled(true)
	_odliczanie = 0.0
	get_tree().change_scene_to_file(SCENA_GRY)
	return true


func dolacz(ip: String) -> bool:
	rozlacz()
	var peer: ENetMultiplayerPeer = ENetMultiplayerPeer.new()
	if not ip.is_valid_ip_address() or peer.create_client(ip, PORT) != OK:
		blad.emit("Niepoprawny adres IP.")
		return false
	multiplayer.multiplayer_peer = peer
	_laczenie = LIMIT_LACZENIA
	return true


func rozlacz() -> void:
	_laczenie = 0.0
	if _nadajnik != null:
		_nadajnik.close()
		_nadajnik = null
	if w_sieci():
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()


func wroc_do_menu(powod: String = "") -> void:
	ostatni_komunikat = powod
	rozlacz()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().change_scene_to_file(SCENA_MENU if powod.is_empty() else SCENA_LAN)


func szukaj_gier(wlacz: bool) -> void:
	if _odbiornik != null:
		_odbiornik.close()
		_odbiornik = null
	gry.clear()
	if not wlacz:
		return
	_odbiornik = PacketPeerUDP.new()
	if _odbiornik.bind(PORT_WYKRYWANIA) != OK:
		_odbiornik = null
		blad.emit("Lista gier jest niedostępna na tym komputerze. Wpisz IP ręcznie.")


## Adresy tego komputera w sieciach prywatnych.
func adresy_lan() -> PackedStringArray:
	var wynik: PackedStringArray = []
	for adres: String in IP.get_local_addresses():
		var czesci: PackedStringArray = adres.split(".")
		if czesci.size() != 4:
			continue
		var druga: int = int(czesci[1])
		if czesci[0] == "10" or (czesci[0] == "192" and druga == 168) \
				or (czesci[0] == "172" and druga >= 16 and druga <= 31):
			wynik.append(adres)
	return wynik


func _process(delta: float) -> void:
	if _laczenie > 0.0:
		_laczenie -= delta
		if _laczenie <= 0.0:
			_na_nieudane("Host nie odpowiada albo gra jest pełna. Sprawdź IP i zaporę Windows na komputerze hosta.")
	if _nadajnik != null:
		_odliczanie -= delta
		if _odliczanie <= 0.0:
			_odliczanie = 1.0
			_rozglos()
	if _odbiornik != null:
		_odbierz()


func _rozglos() -> void:
	var dane: Dictionary = {"gra": ZNACZNIK, "wersja": WERSJA, "id": str(_id_gry),
		"graczy": multiplayer.get_peers().size() + 1, "nick": Ustawienia.nick()}
	var pakiet: PackedByteArray = JSON.stringify(dane).to_utf8_buffer()
	var cele: PackedStringArray = ["255.255.255.255", "127.0.0.1"]
	# Windows wysyła ogólne rozgłoszenie tylko jedną kartą, więc celujemy też w każdą podsieć.
	for adres: String in adresy_lan():
		cele.append(adres.substr(0, adres.rfind(".")) + ".255")
	for cel: String in cele:
		_nadajnik.set_dest_address(cel, PORT_WYKRYWANIA)
		_nadajnik.put_packet(pakiet)


func _odbierz() -> void:
	var teraz: int = Time.get_ticks_msec()
	var zmiana: bool = false
	while _odbiornik.get_available_packet_count() > 0:
		var tekst: String = _odbiornik.get_packet().get_string_from_utf8()
		var ip: String = _odbiornik.get_packet_ip()
		var json: JSON = JSON.new()
		if json.parse(tekst) != OK or not json.data is Dictionary:
			continue
		var dane: Dictionary = json.data
		if str(dane.get("gra", "")) != ZNACZNIK or int(str(dane.get("wersja", 0)).to_float()) != WERSJA:
			continue
		var id: String = str(dane.get("id", ""))
		var graczy: int = clampi(int(str(dane.get("graczy", 1)).to_float()), 1, MAKS_GRACZY)
		var nick: String = Ustawienia.oczysc_nick(str(dane.get("nick", "")))
		if not gry.has(id):
			gry[id] = {"ip": ip, "nick": nick, "graczy": graczy, "czas": teraz}
			zmiana = true
		else:
			zmiana = zmiana or gry[id]["graczy"] != graczy or gry[id]["nick"] != nick
			gry[id]["nick"] = nick
			gry[id]["graczy"] = graczy
			gry[id]["czas"] = teraz
	for id: String in gry.keys():
		var czas: int = gry[id]["czas"]
		if teraz - czas > 3500:
			gry.erase(id)
			zmiana = true
	if zmiana:
		lista_gier_zmieniona.emit()


func _na_polaczenie() -> void:
	_laczenie = 0.0
	get_tree().change_scene_to_file(SCENA_GRY)


func _na_nieudane(tekst: String) -> void:
	rozlacz()
	blad.emit(tekst)


func _na_utrate_hosta() -> void:
	wroc_do_menu("Host zakończył grę albo połączenie zostało zerwane.")
