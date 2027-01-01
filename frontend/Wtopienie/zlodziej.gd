class_name Zlodziej
extends Manekin
## Gracz z mechaniką Wtopienia: wchodzi w ściany jako malunek i wychodzi z nich atakiem.
## Pozycja w ścianie to punkt (_u, _v) na boku prostopadłościanu Powierzchni,
## dlatego ruchome ściany same wożą gracza.

signal stan_zmieniony
signal komunikat(tekst: String)

enum Stan { W_3D, W_SCIANIE, UWIEZIONY }

const POL_WZROSTU: float = 0.9
const POL_WZROSTU_2D: float = 0.54 # postać w ścianie ma 60% wzrostu
const SKALA_2D: float = POL_WZROSTU_2D / POL_WZROSTU
const GRAWITACJA_2D: float = 16.0
const PLYWANIE: float = 6.0
const MAKS_ZYCIE: int = 3
const KOLORY: Array[Color] = [Color("d9a86c"), Color("6fb1ff"), Color("7ddc8b"), Color("d98cff")]

@export_group("Wtopienie")
@export var zasieg_wejscia: float = 1.6
@export var maks_tusz: float = 100.0
@export var regeneracja_tuszu: float = 16.0
## Poniżej tej ilości tuszu gracz jest Szkicem: szybszy i silniejszy, ale ginie od ciosu.
@export var prog_szkicu: float = 25.0
@export var koszt_rozdarcia: float = 30.0
@export var okno_uniku: float = 0.35
@export var predkosc_sprintu: float = 8.5
## 7.5 daje skok na około 1,7 m. Tak są rozstawione okna.
@export var sila_skoku_2d: float = 7.5

var stan: Stan = Stan.W_3D
var tusz: float = 100.0
var zycie: int = MAKS_ZYCIE
## Rośnie po misjach.
var maks_zycie: int = MAKS_ZYCIE
var premia_uniku: bool = false
var powierzchnia: Powierzchnia
## Postać innego gracza: odtwarza stan z sieci zamiast czytać klawisze.
var zdalny: bool = false
var numer: int = 0
var nick: String = "":
	set(wartosc):
		nick = wartosc
		if _podpis != null:
			_podpis.text = nick
## Otwarte menu pod Esc: postać stoi i nie czyta klawiszy.
var menu_otwarte: bool = false
## Ile razy trzeba jeszcze nacisnąć wtopienie, żeby się uwolnić.
var szarpniecia: int = 0
var czas_uwiezienia: float = 0.0

var _normalna: Vector3 = Vector3.BACK # w układzie ściany
var _u: float = 0.0
var _v: float = 0.0
var _pred: Vector2 = Vector2.ZERO # prędkość w płaszczyźnie ściany
var _strona: float = 1.0
var _skala: float = 1.0
var _od_ziemi: float = 99.0 # czas od stania na półce (wybacza spóźniony skok)
var _chce_skoczyc: float = 0.0 # pamięta zbyt wczesny skok
var _zeskok: float = 0.0
var _od_wyjscia: float = 99.0
var _odpornosc: float = 0.0
var _przerwa_ataku: float = 0.0
var _halas: float = 0.0
var _podpis: Label3D
var _cel_pozycji: Vector3
var _cel_obrotu: float = 0.0
var _na_ziemi: bool = true
var _start: Transform3D
var _materialy: Array[ShaderMaterial] = []
var _mieszanie: float = 0.0
var _kamera_2d: Transform3D

@onready var _kolizja: CollisionShape3D = $CollisionShape3D


func _ready() -> void:
	if not zdalny:
		super._ready()
	add_to_group("zlodziej")
	collision_layer = 2
	collision_mask = 1
	_start = global_transform
	tusz = maks_tusz
	_materialy = Efekty.pomaluj(_wizual)
	_materialy[0].set_shader_parameter("kolor", KOLORY[numer % KOLORY.size()])
	if zdalny:
		_przygotuj_zdalnego()


func _exit_tree() -> void:
	if not zdalny:
		Efekty.przywroc_czas()


func jest_szkicem() -> bool:
	return tusz < prog_szkicu


func srodek() -> Vector3:
	return global_position + Vector3.UP * POL_WZROSTU


func w_3d() -> bool:
	return stan == Stan.W_3D


func _unhandled_input(event: InputEvent) -> void:
	if zdalny:
		return
	if event.is_action_pressed("ui_cancel"):
		menu_otwarte = not menu_otwarte
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if menu_otwarte else Input.MOUSE_MODE_CAPTURED
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var ruch: InputEventMouseMotion = event
		if stan == Stan.W_3D:
			var czulosc: float = CZULOSC_MYSZY * Ustawienia.liczba("czulosc")
			var pion: float = -1.0 if Ustawienia.wartosc("odwroc_y") else 1.0
			rotate_y(-ruch.relative.x * czulosc)
			_pivot.rotation.x = clampf(_pivot.rotation.x - ruch.relative.y * czulosc * pion,
				deg_to_rad(-70.0), deg_to_rad(20.0))


func _klik(akcja: String) -> bool:
	return not menu_otwarte and Input.is_action_just_pressed(akcja)


func _trzyma(akcja: String) -> bool:
	return not menu_otwarte and Input.is_action_pressed(akcja)


func _os(minus: String, plus: String) -> float:
	return 0.0 if menu_otwarte else Input.get_axis(minus, plus)


func _physics_process(delta: float) -> void:
	if zdalny:
		_odtworz(delta)
		_ustaw_materialy()
		return
	_od_wyjscia += delta
	_odpornosc = maxf(_odpornosc - delta, 0.0)
	_przerwa_ataku = maxf(_przerwa_ataku - delta, 0.0)
	match stan:
		Stan.W_3D:
			_ruch_3d(delta)
		Stan.W_SCIANIE:
			_ruch_2d(delta)
		Stan.UWIEZIONY:
			_szarp_sie(delta)
	_ustaw_materialy()


func _ustaw_materialy() -> void:
	var wyblakniecie: float = clampf(1.0 - tusz / maks_tusz, 0.0, 1.0)
	for material: ShaderMaterial in _materialy:
		material.set_shader_parameter("wyblakniecie", wyblakniecie)
		material.set_shader_parameter("plaskosc", 0.0 if stan == Stan.W_3D else 1.0)


# ---------------------------------------------------------------- ruch 3D

func _ruch_3d(delta: float) -> void:
	tusz = minf(tusz + regeneracja_tuszu * delta, maks_tusz)
	if not is_on_floor():
		velocity += get_gravity() * delta
	elif _klik("jump"):
		velocity.y = sila_skoku

	var wejscie: Vector2 = Vector2.ZERO if menu_otwarte else Input.get_vector(
		"move_left", "move_right", "move_forward", "move_backward")
	var kierunek: Vector3 = global_basis * Vector3(wejscie.x, 0.0, wejscie.y)
	var szybkosc: float = predkosc_sprintu if _trzyma("sprint") else predkosc
	if jest_szkicem():
		szybkosc *= 1.35
	# W powietrzu zostaje pęd, można go tylko lekko korygować.
	var plaska: Vector3 = Vector3(velocity.x, 0.0, velocity.z)
	var zmiana: float = 60.0
	if not is_on_floor():
		zmiana = 0.0 if kierunek.is_zero_approx() else 14.0
	plaska = plaska.move_toward(kierunek * szybkosc, zmiana * delta)
	velocity.x = plaska.x
	velocity.z = plaska.z
	move_and_slide()

	_obroc_wizual(kierunek, delta)
	_animuj_chod(delta)

	if _klik("wtopienie"):
		sprobuj_wejsc()
	elif _klik("atak") and _przerwa_ataku <= 0.0:
		_cios()
	if global_position.y < -9.0:
		komunikat.emit("Przepaść! Wracasz do ostatniego punktu.")
		_odrodz()


func _cios() -> void:
	_przerwa_ataku = 0.4
	_reka_p.rotation.x = 2.4
	var przod: Vector3 = -_wizual.global_basis.z
	for wezel: Node in get_tree().get_nodes_in_group("wrogowie"):
		var wrog: Straznik = wezel
		var do_wroga: Vector3 = wrog.global_position - global_position
		if do_wroga.length() < 2.3 and (do_wroga.normalized().dot(przod) > 0.2 or do_wroga.length() < 0.9):
			Ulica.aktualna.uderz(wrog, _obrazenia(), do_wroga.normalized(), premia_uniku)
			premia_uniku = false


func _obrazenia() -> int:
	return (2 if jest_szkicem() else 1) * (2 if premia_uniku else 1)


## Wołane przez wroga. W ścianie cios przelatuje nad graczem.
func trafiony(od: Vector3) -> void:
	if stan != Stan.W_3D or _odpornosc > 0.0:
		return
	_odpornosc = 1.0
	zycie = 0 if jest_szkicem() else zycie - 1
	velocity = (global_position - od).normalized() * 6.0 + Vector3.UP * 3.0
	Ulica.napis(srodek() + Vector3.UP, "AŁA!", Color("ff5a4a"))
	Efekty.zwolnij(get_tree(), 0.05, 0.07)
	stan_zmieniony.emit()
	if zycie <= 0:
		komunikat.emit("Zmazano cię. Wracasz do ostatniego punktu.")
		_odrodz()


func ustaw_odrodzenie(miejsce: Transform3D) -> void:
	_start = miejsce


func _odrodz() -> void:
	Ulica.aktualna.misje.zglos_smierc()
	Efekty.przywroc_czas()
	stan = Stan.W_3D
	powierzchnia = null
	_kolizja.set_deferred("disabled", false)
	global_transform = _start
	_wizual.transform = Transform3D.IDENTITY
	velocity = Vector3.ZERO
	tusz = maks_tusz
	zycie = maks_zycie
	premia_uniku = false
	_odpornosc = 1.5
	stan_zmieniony.emit()


# ---------------------------------------------------------------- wejście

func sprobuj_wejsc() -> bool:
	var od: Vector3 = srodek()
	var kierunki: Array[Vector3] = [-_wizual.global_basis.z, -global_basis.z,
		global_basis.x, -global_basis.x, global_basis.z, Vector3.DOWN]
	var plaska: Vector3 = Vector3(velocity.x, 0.0, velocity.z)
	if plaska.length() > 1.0:
		kierunki.push_front(plaska.normalized())
	var najblizej: float = INF
	var trafienie: Dictionary = {}
	for kierunek: Vector3 in kierunki:
		var wynik: Dictionary = _promien(od, kierunek * zasieg_wejscia, null)
		if wynik.is_empty():
			continue
		var sciana: Powierzchnia = wynik["collider"] as Powierzchnia
		if sciana == null or not sciana.mozna_wejsc():
			continue
		var punkt: Vector3 = wynik["position"]
		var dystans: float = od.distance_to(punkt)
		# Kałuża pod stopami jest awaryjna: ściana obok ma pierwszeństwo.
		if kierunek == Vector3.DOWN:
			dystans += zasieg_wejscia
		if dystans < najblizej:
			najblizej = dystans
			trafienie = wynik
	if trafienie.is_empty():
		komunikat.emit("Brak ściany w zasięgu.")
		return false

	var ped: Vector3 = velocity
	var z_powietrza: bool = not is_on_floor() and velocity.y < -2.0
	_sprawdz_unik()

	_ustaw_na(trafienie["collider"], trafienie["position"], trafienie["normal"])
	if absf(_normalna.y) < 0.5:
		_v -= POL_WZROSTU - POL_WZROSTU_2D # stopy zostają na tej samej wysokości
		_ogranicz_v()
	_skala = 1.0
	_od_ziemi = 99.0
	_chce_skoczyc = 0.0
	_zeskok = 0.0
	stan = Stan.W_SCIANIE
	_kolizja.set_deferred("disabled", true)
	_pred = Vector2(ped.dot(_prawo()), ped.dot(_gora()))
	if _pred.length() > predkosc + 0.5:
		_pred *= 1.3
		komunikat.emit("Wejście z rozbiegu: zachowujesz pęd")
	if z_powietrza:
		_rozbryzg_wejscia()
	else:
		Ulica.rozbryzg(srodek(), _na_zewnatrz(), 8)
	velocity = Vector3.ZERO
	_kamera_2d = _cel_kamery_2d()
	_przyklej()
	stan_zmieniony.emit()
	return true


# Unik w ostatniej chwili: czas zwalnia, a następny cios jest mocniejszy i przebija pancerz.
func _sprawdz_unik() -> void:
	for wezel: Node in get_tree().get_nodes_in_group("wrogowie"):
		var wrog: Straznik = wezel
		if wrog.zaraz_trafi(self, okno_uniku):
			premia_uniku = true
			tusz = minf(tusz + 20.0, maks_tusz)
			Ulica.napis(srodek() + Vector3.UP, "IDEALNIE!", Color("ffe14a"))
			Efekty.zwolnij(get_tree(), 0.25, 0.8)
			return


func _rozbryzg_wejscia() -> void:
	Ulica.rozbryzg(srodek(), _na_zewnatrz(), 40)
	Ulica.napis(srodek() + Vector3.UP, "CHLUP!", Color("b9a6ff"))
	for wezel: Node in get_tree().get_nodes_in_group("yokai"):
		var yokai: Yokai = wezel
		if yokai.global_position.distance_to(srodek()) < 4.0:
			Ulica.aktualna.oglusz_yokai(yokai, 4.0)


# ---------------------------------------------------------------- układ ściany

func _gora_l(normalna: Vector3) -> Vector3:
	return Vector3.FORWARD if absf(normalna.y) > 0.5 else Vector3.UP


func _prawo_l(normalna: Vector3) -> Vector3:
	return _gora_l(normalna).cross(normalna)


func _pol(os: Vector3) -> float:
	return absf(os.dot(powierzchnia.rozmiar)) * 0.5


func _prawo() -> Vector3:
	return (powierzchnia.global_basis * _prawo_l(_normalna)).normalized()


func _gora() -> Vector3:
	return (powierzchnia.global_basis * _gora_l(_normalna)).normalized()


func _na_zewnatrz() -> Vector3:
	return (powierzchnia.global_basis * _normalna).normalized()


func _punkt() -> Vector3:
	return powierzchnia.global_transform * (_prawo_l(_normalna) * _u + _gora_l(_normalna) * _v
		+ _normalna * _pol(_normalna))


func _ustaw_na(sciana: Powierzchnia, punkt: Vector3, normalna: Vector3) -> void:
	powierzchnia = sciana
	var n: Vector3 = sciana.global_basis.inverse() * normalna
	var os: int = n.abs().max_axis_index()
	_normalna = Vector3.ZERO
	_normalna[os] = signf(n[os])
	var lokalny: Vector3 = sciana.to_local(punkt)
	_u = lokalny.dot(_prawo_l(_normalna))
	_v = lokalny.dot(_gora_l(_normalna))
	_ogranicz_v()


func _ogranicz_v() -> bool:
	var granica: float = maxf(_pol(_gora_l(_normalna)) - POL_WZROSTU_2D, 0.0)
	var poprzednie: float = _v
	_v = clampf(_v, -granica, granica)
	return poprzednie > granica


func _promien(od: Vector3, przesuniecie: Vector3, pomin: Powierzchnia) -> Dictionary:
	var zapytanie: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(od, od + przesuniecie, 1)
	var pomijane: Array[RID] = [get_rid()]
	if pomin != null:
		pomijane.append(pomin.get_rid())
	zapytanie.exclude = pomijane
	return get_world_3d().direct_space_state.intersect_ray(zapytanie)


func _zajete(punkt: Vector3) -> bool:
	var zapytanie: PhysicsPointQueryParameters3D = PhysicsPointQueryParameters3D.new()
	zapytanie.position = punkt
	zapytanie.collision_mask = 1
	return not get_world_3d().direct_space_state.intersect_point(zapytanie, 1).is_empty()


# ---------------------------------------------------------------- ruch 2D

func _ruch_2d(delta: float) -> void:
	if not is_instance_valid(powierzchnia) or not powierzchnia.mozna_wejsc():
		_wroc_do_3d(Vector3.UP * 3.0)
		return
	var dane: Dictionary = powierzchnia.dane()
	var zuzycie: float = dane["tusz"]
	tusz -= zuzycie * delta
	if tusz <= 0.0:
		_uwiez()
		return

	var pozioma: bool = absf(_normalna.y) > 0.5
	var maks: float = dane["predkosc"]
	if jest_szkicem():
		maks *= 1.35
	var wejscie: Vector2 = Vector2(_os("move_left", "move_right"),
		_os("move_backward", "move_forward"))
	if powierzchnia.typ == Powierzchnia.Typ.WODA:
		wejscie = -wejscie

	var przyspieszenie: float = dane["przyspieszenie"]
	var tarcie: float = dane["tarcie"]
	if is_zero_approx(wejscie.x):
		_pred.x = move_toward(_pred.x, 0.0, tarcie * delta)
	elif absf(_pred.x) > maks and signf(_pred.x) == signf(wejscie.x):
		_pred.x = move_toward(_pred.x, maks * signf(_pred.x), 4.0 * delta) # pęd ponad limit gaśnie powoli
	else:
		_pred.x = move_toward(_pred.x, wejscie.x * maks, przyspieszenie * delta)

	_ruch_pionowy(delta, wejscie.y, pozioma)
	if _ogranicz_v() and not pozioma:
		_pred.y = minf(_pred.y, 0.0)
	_przesun(_pred.x * delta)
	if absf(_pred.x) > 0.3:
		_strona = signf(_pred.x)
	_przyklej()
	_animuj_2d(delta)
	_glosny_ruch(delta, dane["halas"])
	_dotknij_yokai()

	# Ze ściany wychodzi się tylko przyciskiem.
	if _klik("wtopienie"):
		wyjdz()
	elif _klik("rozdarcie"):
		rozedrzyj()
	elif _klik("przesiakniecie"):
		przesiaknij()
	elif _klik("atak"):
		wynurz_reke()


# W ścianie nie ma wspinania: w górę prowadzą tylko skoki po oknach.
func _ruch_pionowy(delta: float, wejscie: float, pozioma: bool) -> void:
	if pozioma: # kałuża: swobodne pływanie
		_pred.y = move_toward(_pred.y, wejscie * PLYWANIE, 40.0 * delta)
		_v += _pred.y * delta
		return
	if powierzchnia.typ == Powierzchnia.Typ.NEON:
		_pred.y = 0.0
		return

	_od_ziemi += delta
	_chce_skoczyc -= delta
	_zeskok -= delta
	if _klik("jump") or _klik("move_forward"):
		_chce_skoczyc = 0.12
	if _klik("move_backward"):
		_zeskok = 0.2
	if _chce_skoczyc > 0.0 and _od_ziemi < 0.1:
		_pred.y = sila_skoku_2d
		_chce_skoczyc = 0.0
		_od_ziemi = 99.0
	_pred.y -= GRAWITACJA_2D * delta

	var stopy: float = _v - POL_WZROSTU_2D
	_v += _pred.y * delta
	if _pred.y > 0.0:
		return
	var polka: float = _polka_pod(stopy, _v - POL_WZROSTU_2D)
	if polka > -INF:
		_v = polka + POL_WZROSTU_2D
		_pred.y = 0.0
		_od_ziemi = 0.0


# Najwyższa półka, przez którą stopy przeszły w tej klatce. Półki są jednostronne:
# skacząc od dołu, przelatuje się przez nie.
func _polka_pod(stopy_przed: float, stopy_po: float) -> float:
	var wynik: float = -INF
	var dol: float = -_pol(_gora_l(_normalna))
	if stopy_po <= dol:
		wynik = dol
	if _zeskok > 0.0:
		return wynik
	for okno: Okno in powierzchnia.okna:
		if okno.normalna() != _normalna:
			continue
		var pol_szerokosci: float = okno.rozmiar.x * 0.5 + Okno.WYSTAWANIE + 0.1
		if absf(_u - okno.position.dot(_prawo_l(_normalna))) > pol_szerokosci:
			continue
		for polka: float in okno.polki():
			if stopy_przed >= polka - 0.01 and stopy_po <= polka:
				wynik = maxf(wynik, polka)
	return wynik


# Ruch wzdłuż ściany razem z zagięciami: narożnik wewnętrzny, sąsiednia ściana, narożnik zewnętrzny.
func _przesun(du: float) -> void:
	var znak: float = signf(du)
	if is_zero_approx(du):
		return
	if absf(_normalna.y) > 0.5:
		var granica: float = maxf(_pol(_prawo_l(_normalna)) - 0.3, 0.0)
		_u = clampf(_u + du, -granica, granica)
		return
	var n: Vector3 = _na_zewnatrz()
	var kierunek: Vector3 = _prawo() * znak
	var przeszkoda: Dictionary = {}
	for wysokosc: float in [0.0, 0.35, -0.35] as Array[float]: # cienki neon łapie się też głową i nogami
		przeszkoda = _promien(_punkt() + n * 0.2 + _gora() * wysokosc, kierunek * (absf(du) + 0.1), powierzchnia)
		if not przeszkoda.is_empty():
			break
	if not przeszkoda.is_empty():
		var nowa: Powierzchnia = przeszkoda["collider"] as Powierzchnia
		if nowa != null and nowa.mozna_wejsc():
			_ustaw_na(nowa, przeszkoda["position"], przeszkoda["normal"])
			_przesun_od_krawedzi()
		else:
			_pred.x = 0.0
		return

	_u += du
	var pol: float = _pol(_prawo_l(_normalna))
	if absf(_u) <= pol:
		return
	var nadmiar: float = absf(_u) - pol
	var za_krawedzia: Vector3 = _punkt() + kierunek * 0.1 + n * 0.25
	var sasiad: Dictionary = _promien(za_krawedzia, -n * 0.6, powierzchnia)
	if not sasiad.is_empty():
		var obok: Powierzchnia = sasiad["collider"] as Powierzchnia
		if obok != null and obok.mozna_wejsc():
			_ustaw_na(obok, sasiad["position"], sasiad["normal"])
			return
	# Zagięcie za róg, o ile nie stoi tam inny blok.
	var srodek_boku: Vector3 = _punkt() + kierunek * 0.15 - n * 0.1
	if _zajete(srodek_boku):
		_u = pol * znak
		_pred.x = 0.0
		return
	_normalna = _prawo_l(_normalna) * znak
	_u = -znak * (_pol(_prawo_l(_normalna)) - minf(nadmiar, 0.1))


# Po wejściu w narożnik odsuwa gracza od krawędzi, żeby promień nie trafił w poprzednią ścianę.
func _przesun_od_krawedzi() -> void:
	var pol: float = _pol(_prawo_l(_normalna))
	_u = clampf(_u, -pol, pol)


func _przyklej() -> void:
	var n: Vector3 = _na_zewnatrz()
	var gora: Vector3 = _gora()
	var przod: Vector3 = _prawo() * _strona
	var punkt: Vector3 = _punkt() + n * 0.05
	global_position = punkt - Vector3.UP * POL_WZROSTU_2D
	_skala = lerpf(_skala, SKALA_2D, 0.2)
	# Oś X modelu patrzy w ścianę, więc jej skala robi z postaci płaski malunek.
	var baza: Basis = Basis(gora.cross(-przod) * 0.05, gora, -przod)
	if powierzchnia.typ == Powierzchnia.Typ.WODA:
		baza = Basis(-baza.x, -baza.y, baza.z)
	var stopy: Vector3 = punkt - baza.y * POL_WZROSTU_2D
	_wizual.global_transform = Transform3D(baza * Basis.from_scale(Vector3.ONE * _skala), stopy)


func _animuj_2d(delta: float) -> void:
	var szybkosc: float = clampf(_pred.length() / 6.0, 0.0, 1.4)
	_faza_kroku += delta * 12.0 * szybkosc
	var wymach: float = sin(_faza_kroku) * 0.9 * minf(szybkosc, 1.0)
	_noga_l.rotation.x = wymach
	_noga_p.rotation.x = -wymach
	_kolano_l.rotation.x = -maxf(0.0, cos(_faza_kroku)) * szybkosc
	_kolano_p.rotation.x = -maxf(0.0, -cos(_faza_kroku)) * szybkosc
	if _od_ziemi > 0.12 and absf(_pred.y) > 0.5: # poza w skoku
		_noga_l.rotation.x = 0.8
		_noga_p.rotation.x = -0.3
		_kolano_l.rotation.x = -1.1
		_kolano_p.rotation.x = -0.6
	_reka_l.rotation.x = -wymach
	_reka_p.rotation.x = lerpf(_reka_p.rotation.x, wymach, 1.0 - exp(-10.0 * delta))


func _glosny_ruch(delta: float, zasieg: float) -> void:
	_halas -= delta
	if zasieg <= 0.0 or _pred.length() < 1.0 or _halas > 0.0:
		return
	_halas = 0.6
	Ulica.napis(_punkt() + Vector3.UP * 1.2, "BRZDĘK", Color("cfd6e6"))
	Ulica.aktualna.halas(global_position + _na_zewnatrz() * 1.5, zasieg)


func _dotknij_yokai() -> void:
	for wezel: Node in get_tree().get_nodes_in_group("yokai"):
		var yokai: Yokai = wezel
		if yokai.is_queued_for_deletion() or yokai.sciana != powierzchnia or yokai.global_position.distance_to(_punkt()) > 0.9:
			continue
		if yokai.ogluszony() or absf(_pred.x) > 8.0:
			Ulica.aktualna.zmaz_yokai(yokai)
			tusz = minf(tusz + 35.0, maks_tusz)
		elif _odpornosc <= 0.0:
			_odpornosc = 0.8
			tusz -= 20.0
			var od_niego: float = signf((_punkt() - yokai.global_position).dot(_prawo()))
			_pred.x = (od_niego if od_niego != 0.0 else -_strona) * 7.0
			Ulica.napis(_punkt() + Vector3.UP, "-TUSZ", Color("ff5a4a"))


# ---------------------------------------------------------------- wyjścia

func _wroc_do_3d(nowa_predkosc: Vector3) -> void:
	var n: Vector3 = Vector3.UP
	var wzdluz: Vector3 = -global_basis.z
	if is_instance_valid(powierzchnia):
		n = _na_zewnatrz()
		wzdluz = _prawo() * _strona
		global_position = _punkt() + n * (PROMIEN_POSTACI + 0.1) \
			- (Vector3.ZERO if absf(n.y) > 0.5 else Vector3.UP * POL_WZROSTU_2D)
	stan = Stan.W_3D
	powierzchnia = null
	_kolizja.disabled = false
	# Kamera zostaje wzdłuż ściany, zamiast utknąć za plecami w murze.
	if absf(wzdluz.y) < 0.5:
		global_rotation = Vector3(0.0, atan2(-wzdluz.x, -wzdluz.z), 0.0)
	_wizual.transform = Transform3D.IDENTITY
	_wizual.scale = Vector3.ONE * SKALA_2D
	create_tween().tween_property(_wizual, "scale", Vector3.ONE, 0.15)
	velocity = nowa_predkosc
	_od_wyjscia = 0.0
	stan_zmieniony.emit()


## Zwykłe wyjście. Przy górnej krawędzi ściany wychodzi się na dach.
func wyjdz() -> void:
	var pionowa: bool = absf(_normalna.y) < 0.5
	if pionowa and powierzchnia.typ != Powierzchnia.Typ.NEON and not powierzchnia.jezdzi() \
			and _v >= maxf(_pol(Vector3.UP) - POL_WZROSTU_2D, 0.0) - 0.5:
		_wejdz_na_dach()
		if stan == Stan.W_3D:
			return
	Ulica.rozbryzg(_punkt(), _na_zewnatrz(), 8)
	_wroc_do_3d(_na_zewnatrz() * 1.5)


## Najmocniejsze wyjście: fala uderzeniowa, a zniszczalna ściana przepada.
func rozedrzyj() -> void:
	if tusz < koszt_rozdarcia:
		komunikat.emit("Za mało tuszu na Rozdarcie.")
		return
	tusz -= koszt_rozdarcia
	var sciana: Powierzchnia = powierzchnia
	var n: Vector3 = _na_zewnatrz()
	var punkt: Vector3 = _punkt()
	var sila: int = _obrazenia() + 1
	premia_uniku = false
	_wroc_do_3d(n * 4.0 + Vector3.UP * 3.0)
	Ulica.rozbryzg(punkt, n, 60)
	Ulica.napis(punkt + n + Vector3.UP, "TRZASK!", Color("ff8a2a"))
	for wezel: Node in get_tree().get_nodes_in_group("wrogowie"):
		var wrog: Straznik = wezel
		if wrog.srodek().distance_to(punkt) < 4.5:
			Ulica.aktualna.uderz(wrog, sila, (wrog.srodek() - punkt).normalized(), true)
	if sciana.zniszczalna:
		Ulica.aktualna.rozerwij(sciana, punkt, n)
	Efekty.zwolnij(get_tree(), 0.05, 0.09)


## Przejście na drugą stronę cienkiej ściany.
func przesiaknij() -> void:
	if _pol(_normalna) * 2.0 > Powierzchnia.GRUBOSC_PRZESIAKANIA or absf(_normalna.y) > 0.5:
		komunikat.emit("Ta ściana jest za gruba, żeby przesiąknąć.")
		return
	Ulica.rozbryzg(_punkt(), _na_zewnatrz(), 10)
	_normalna = -_normalna
	_u = -_u
	_pred.x = -_pred.x
	_strona = -_strona
	_przyklej()


## Ręka wychylona ze ściany: kradnie łup albo wciąga strażnika i zdziera z niego pancerz.
func wynurz_reke() -> void:
	if _przerwa_ataku > 0.0:
		return
	_przerwa_ataku = 0.5
	_reka_p.rotation.x = 2.6
	var punkt: Vector3 = _punkt()
	for wezel: Node in get_tree().get_nodes_in_group("lup"):
		var lup: Lup = wezel
		if lup.global_position.distance_to(punkt) < 2.6 and _po_mojej_stronie(lup.global_position):
			Ulica.aktualna.zabierz_lup(lup)
			return
	for wezel: Node in get_tree().get_nodes_in_group("wrogowie"):
		var wrog: Straznik = wezel
		if wrog.srodek().distance_to(punkt) < 2.6 and _po_mojej_stronie(wrog.srodek()):
			Ulica.aktualna.wciagnij(wrog, punkt, _na_zewnatrz())
			return
	komunikat.emit("Nikogo ani niczego w zasięgu ręki.")


## Czy malunek jest tuż przy tym punkcie i po tej samej stronie ściany.
func dotyka_na_scianie(cel: Vector3, zasieg: float) -> bool:
	return _punkt().distance_to(cel) < zasieg and _po_mojej_stronie(cel)


func _po_mojej_stronie(cel: Vector3) -> bool:
	return (cel - _punkt()).dot(_na_zewnatrz()) > -0.1


func _wejdz_na_dach() -> void:
	var cel: Vector3 = _punkt() + _gora() * (POL_WZROSTU_2D + 0.05) \
		- _na_zewnatrz() * minf(_pol(_normalna), PROMIEN_POSTACI + 0.2)
	if _zajete(cel + Vector3.UP * POL_WZROSTU):
		return
	_wroc_do_3d(Vector3.UP * 2.0)
	global_position = cel


# ---------------------------------------------------------------- uwięzienie

func _uwiez() -> void:
	tusz = 0.0
	stan = Stan.UWIEZIONY
	_pred = Vector2.ZERO
	szarpniecia = 10
	czas_uwiezienia = 5.0
	stan_zmieniony.emit()


func _szarp_sie(delta: float) -> void:
	czas_uwiezienia -= delta
	if is_instance_valid(powierzchnia) and powierzchnia.mozna_wejsc():
		_przyklej()
	else:
		szarpniecia = 0
	if _klik("wtopienie"):
		szarpniecia -= 1
		_wizual.position += Vector3(randf_range(-0.06, 0.06), randf_range(-0.06, 0.06), 0.0)
	if szarpniecia <= 0:
		tusz = 20.0
		_wroc_do_3d((_na_zewnatrz() if is_instance_valid(powierzchnia) else Vector3.UP) * 5.0)
	elif czas_uwiezienia <= 0.0:
		komunikat.emit("Zostałeś malunkiem. Wracasz do ostatniego punktu.")
		_odrodz()


# ---------------------------------------------------------------- kamera

func _process(delta: float) -> void:
	if zdalny:
		return
	# Kamera ignoruje zwolnienie czasu, żeby przejście zawsze było płynne.
	var realna: float = delta / maxf(Engine.time_scale, 0.01)
	var plaski: bool = stan != Stan.W_3D and is_instance_valid(powierzchnia)
	_mieszanie = move_toward(_mieszanie, 1.0 if plaski else 0.0, realna / 0.35)
	if plaski:
		_kamera_2d = _kamera_2d.interpolate_with(_cel_kamery_2d(), 1.0 - exp(-9.0 * realna))
	var odleglosc: float = maxf(_ramie_kamery.get_hit_length(), 0.5)
	var baza: Basis = _pivot.global_basis.orthonormalized()
	var kamera_3d: Transform3D = Transform3D(baza, _pivot.global_position + baza.z * odleglosc)
	_kamera.fov = Ustawienia.liczba("fov")
	_kamera.global_transform = kamera_3d.interpolate_with(_kamera_2d, smoothstep(0.0, 1.0, _mieszanie))


func _cel_kamery_2d() -> Transform3D:
	var n: Vector3 = _na_zewnatrz()
	var punkt: Vector3 = _punkt()
	var odleglosc: float = 7.0
	var zaslona: Dictionary = _promien(punkt + n * 0.3, n * odleglosc, powierzchnia)
	if not zaslona.is_empty():
		var miejsce: Vector3 = zaslona["position"]
		odleglosc = maxf(punkt.distance_to(miejsce) - 0.3, 1.5)
	return Transform3D(Basis(_prawo(), _gora(), n), punkt + n * odleglosc)


# ---------------------------------------------------------------- sieć

func zapisz_stan() -> Array:
	var sciana: String = ""
	if stan != Stan.W_3D and is_instance_valid(powierzchnia):
		sciana = String(powierzchnia.name)
	return [stan, global_position, _wizual.global_rotation.y, velocity, is_on_floor(), tusz,
		sciana, _normalna, _u, _v, _strona, _pred, _od_ziemi]


func wczytaj_stan(dane: Array) -> void:
	tusz = dane[5]
	var nazwa: String = dane[6]
	var sciana: Powierzchnia = Ulica.aktualna.get_node_or_null(nazwa) as Powierzchnia if nazwa != "" else null
	if sciana == null:
		if stan != Stan.W_3D:
			_skala = 1.0
			_wizual.transform = Transform3D.IDENTITY
			global_position = dane[1]
		stan = Stan.W_3D
		powierzchnia = null
		_cel_pozycji = dane[1]
		_cel_obrotu = dane[2]
		velocity = dane[3]
		_na_ziemi = dane[4]
		return
	var nowa_sciana: bool = powierzchnia != sciana or _normalna != dane[7]
	stan = dane[0]
	powierzchnia = sciana
	_normalna = dane[7]
	_strona = dane[10]
	_pred = dane[11]
	_od_ziemi = dane[12]
	var cel_u: float = dane[8]
	var cel_v: float = dane[9]
	_cel_pozycji = Vector3(cel_u, cel_v, 0.0) # w ścianie trzymamy tu cel (_u, _v)
	if nowa_sciana:
		_u = cel_u
		_v = cel_v


func _przygotuj_zdalnego() -> void:
	_kamera.current = false
	_kamera.queue_free()
	_ramie_kamery.queue_free()
	_kolizja.set_deferred("disabled", true)
	_cel_pozycji = global_position
	_cel_obrotu = global_rotation.y
	_podpis = Label3D.new()
	_podpis.text = nick
	_podpis.modulate = KOLORY[numer % KOLORY.size()]
	_podpis.outline_size = 14
	_podpis.font_size = 56
	_podpis.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_podpis.position.y = 2.15
	add_child(_podpis)


func _odtworz(delta: float) -> void:
	var waga: float = 1.0 - exp(-18.0 * delta)
	if stan != Stan.W_3D:
		if is_instance_valid(powierzchnia) and powierzchnia.mozna_wejsc():
			_u = lerpf(_u, _cel_pozycji.x, waga)
			_v = lerpf(_v, _cel_pozycji.y, waga)
			_przyklej()
			_animuj_2d(delta)
			# Podpis przed ścianą, bo inaczej mur by go zasłonił.
			_podpis.global_position = _punkt() + _na_zewnatrz() * 0.4 + Vector3.UP * 0.85
		return
	_podpis.position = Vector3.UP * 2.15
	if global_position.distance_to(_cel_pozycji) > 4.0: # odrodzenie, nie przesuwamy przez całą ulicę
		global_position = _cel_pozycji
	global_position = global_position.lerp(_cel_pozycji, waga)
	_wizual.global_rotation.y = lerp_angle(_wizual.global_rotation.y, _cel_obrotu, waga)
	_pred = Vector2(Vector2(velocity.x, velocity.z).length(), 0.0 if _na_ziemi else 1.0)
	_od_ziemi = 0.0 if _na_ziemi else 1.0
	_animuj_2d(delta)
