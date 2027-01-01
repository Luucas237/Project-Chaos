class_name Straznik
extends CharacterBody3D
## Ożywiona zbroja. Od frontu blokuje ciosy, dopóki nie straci pancerza.

signal pokonany

enum Stan { PATROL, POGON, ZAMACH, ODPOCZYNEK, OGLUSZONY, W_SCIANIE, FALA }

@export var zasieg_wzroku: float = 9.0
@export var predkosc: float = 3.2
@export var czas_zamachu: float = 0.8
@export var zasieg_ciosu: float = 2.4
@export var maks_zycie: int = 4
@export_group("Boss")
## Niepuste imię robi ze strażnika bossa: ma pasek życia i nie da się go zatrzymać zwykłym ciosem.
@export var imie: String = ""
@export var skala: float = 1.0
## Co który atak jest falą uderzeniową (0 = nigdy). Chroni przed nią ściana albo skok.
@export var fala_co: int = 0
@export var zasieg_fali: float = 6.0
@export var czas_fali: float = 1.3
## Po ilu sekundach zerwany pancerz odrasta (0 = nigdy).
@export var powrot_pancerza: float = 0.0

var stan: Stan = Stan.PATROL
var zycie: int = 4
var pancerz: bool = true

var _czas: float = 0.0
var _ataki: int = 0
var _bez_pancerza: float = 0.0
var _krag: MeshInstance3D
var _cel_pozycji: Vector3
var _cel_obrotu: float = 0.0
var _dom: Vector3
var _cel: Vector3
var _wizual: Node3D
var _halabarda: Node3D
var _czesci_pancerza: Array[MeshInstance3D] = []
var _materialy: Array[ShaderMaterial] = []


func _ready() -> void:
	add_to_group("wrogowie")
	collision_layer = 4
	collision_mask = 1 | 4
	zycie = maks_zycie
	_dom = global_position
	_cel = _dom
	_cel_pozycji = _dom
	_zbuduj()


func srodek() -> Vector3:
	return global_position + Vector3.UP


## Czy cios spadnie na gracza w najbliższych "okno" sekundach.
func zaraz_trafi(gracz: Zlodziej, okno: float) -> bool:
	if stan == Stan.FALA:
		return _czas <= okno and gracz.global_position.distance_to(global_position) < zasieg_fali
	return stan == Stan.ZAMACH and _czas <= okno \
		and gracz.global_position.distance_to(global_position) < zasieg_ciosu + 0.6


func jest_bossem() -> bool:
	return imie != ""


func walczy() -> bool:
	return stan != Stan.PATROL


func uslysz(miejsce: Vector3) -> void:
	if stan == Stan.PATROL:
		_cel = miejsce
		_czas = 5.0
		Ulica.napis(srodek() + Vector3.UP * 1.4, "?", Color("ffe14a"))


func _physics_process(delta: float) -> void:
	_czas -= delta
	if not multiplayer.is_server():
		_odtworz(delta)
		return
	if global_position.y < -5.0: # spadł w przepaść
		global_position = _dom
		velocity = Vector3.ZERO
	if not pancerz and powrot_pancerza > 0.0 and stan != Stan.W_SCIANIE:
		_bez_pancerza += delta
		if _bez_pancerza >= powrot_pancerza:
			pancerz = true
			_pokaz_pancerz(true)
			Ulica.napis(srodek() + Vector3.UP * 1.5, "PANCERZ!", Color("d8b04a"))
	var gracz: Zlodziej = _najblizszy()
	var ruch: Vector3 = Vector3.ZERO
	match stan:
		Stan.PATROL:
			if gracz != null and _widzi(gracz):
				stan = Stan.POGON
				Ulica.napis(srodek() + Vector3.UP * 1.4, "!", Color("ff5a4a"))
			elif _plasko(_cel - global_position).length() > 0.5:
				ruch = _plasko(_cel - global_position).normalized() * predkosc * 0.6
			elif _czas <= 0.0:
				_czas = randf_range(1.5, 3.0)
				_cel = _dom + Vector3(randf_range(-3.0, 3.0), 0.0, randf_range(-1.0, 1.0))
		Stan.POGON:
			if gracz == null or not gracz.w_3d() or global_position.distance_to(gracz.global_position) > zasieg_wzroku * 1.6:
				stan = Stan.PATROL
				_cel = global_position
				_czas = 2.0
			else:
				var do_gracza: Vector3 = _plasko(gracz.global_position - global_position)
				if do_gracza.length() < zasieg_ciosu * 0.8:
					_ataki += 1
					var fala: bool = fala_co > 0 and _ataki % fala_co == 0
					stan = Stan.FALA if fala else Stan.ZAMACH
					_czas = czas_fali if fala else czas_zamachu
				else:
					ruch = do_gracza.normalized() * predkosc
				_patrz(do_gracza, delta)
		Stan.ZAMACH:
			if _czas <= 0.0:
				_uderz()
				stan = Stan.ODPOCZYNEK
				_czas = 0.9
		Stan.FALA:
			if _czas <= 0.0:
				_fala()
				stan = Stan.ODPOCZYNEK
				_czas = 1.4
		Stan.ODPOCZYNEK, Stan.OGLUSZONY:
			if _czas <= 0.0:
				stan = Stan.POGON
		Stan.W_SCIANIE:
			return
	if ruch != Vector3.ZERO:
		_patrz(ruch, delta)
		if not _jest_podloga(ruch.normalized()):
			ruch = Vector3.ZERO
	var hamowanie: float = 60.0 if stan != Stan.OGLUSZONY else 10.0
	velocity.x = move_toward(velocity.x, ruch.x, hamowanie * delta)
	velocity.z = move_toward(velocity.z, ruch.z, hamowanie * delta)
	velocity.y -= 9.8 * delta
	move_and_slide()
	_animuj(delta)


# Nie wchodzi w przepaść za graczem.
func _jest_podloga(kierunek: Vector3) -> bool:
	var przed: Vector3 = global_position + kierunek * 0.9 + Vector3.UP * 0.5
	var zapytanie: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(przed, przed + Vector3.DOWN * 2.0, 1)
	return not get_world_3d().direct_space_state.intersect_ray(zapytanie).is_empty()


func _fala() -> void:
	Ulica.napis(srodek() + Vector3.UP * 1.5, "BUUUM!", Color("ff8a2a"))
	for i: int in 8:
		Ulica.rozbryzg(global_position + Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 8.0) * zasieg_fali * 0.7,
			Vector3.UP, 10, Color("ff8a2a"))
	for wezel: Node in get_tree().get_nodes_in_group("zlodziej"):
		var gracz: Zlodziej = wezel
		# Kto skoczył albo stoi na dachu, ten jest nad falą.
		if gracz.w_3d() and _plasko(gracz.global_position - global_position).length() < zasieg_fali \
				and gracz.global_position.y - global_position.y < 0.5:
			Ulica.aktualna.traf_gracza(gracz, global_position)


# Najbliższy gracz w 3D, a gdy wszyscy są w ścianach, to po prostu najbliższy.
func _najblizszy() -> Zlodziej:
	var wynik: Zlodziej = null
	var najblizej: float = INF
	for wezel: Node in get_tree().get_nodes_in_group("zlodziej"):
		var kandydat: Zlodziej = wezel
		var dystans: float = global_position.distance_to(kandydat.global_position)
		if not kandydat.w_3d():
			dystans += 1000.0
		if dystans < najblizej:
			najblizej = dystans
			wynik = kandydat
	return wynik


func _plasko(wektor: Vector3) -> Vector3:
	return Vector3(wektor.x, 0.0, wektor.z)


func _widzi(gracz: Zlodziej) -> bool:
	if not gracz.w_3d() or global_position.distance_to(gracz.global_position) > zasieg_wzroku:
		return false
	var zapytanie: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		srodek() + Vector3.UP * 0.6, gracz.srodek(), 1)
	return get_world_3d().direct_space_state.intersect_ray(zapytanie).is_empty()


func _patrz(kierunek: Vector3, delta: float) -> void:
	if kierunek.length_squared() > 0.001:
		rotation.y = lerp_angle(rotation.y, atan2(-kierunek.x, -kierunek.z), 1.0 - exp(-8.0 * delta))


func _uderz() -> void:
	Ulica.rozbryzg(global_position - global_basis.z * 1.5 + Vector3.UP * 0.3, Vector3.UP, 10, Color("8a93a8"))
	for wezel: Node in get_tree().get_nodes_in_group("zlodziej"):
		var gracz: Zlodziej = wezel
		if gracz.w_3d() and gracz.global_position.distance_to(global_position) < zasieg_ciosu:
			Ulica.aktualna.traf_gracza(gracz, global_position)


func oberwij(obrazenia: int, kierunek: Vector3, przebij: bool) -> void:
	if stan == Stan.W_SCIANIE:
		return
	var od_frontu: bool = kierunek.dot(-global_basis.z) < -0.3
	if pancerz and od_frontu and not przebij and stan != Stan.OGLUSZONY:
		Ulica.napis(srodek() + Vector3.UP, "BLOK!", Color("cfd6e6"))
		return
	if przebij:
		_zdejmij_pancerz()
	zycie -= obrazenia
	if not jest_bossem() or przebij:
		velocity = kierunek * (3.0 if jest_bossem() else 7.0)
		stan = Stan.OGLUSZONY
		_czas = 2.0 if jest_bossem() else 0.8
	Ulica.napis(srodek() + Vector3.UP, "BAM!", Color("ffe14a"))
	Ulica.rozbryzg(srodek(), kierunek, 14)
	Efekty.zwolnij(get_tree(), 0.05, 0.06)
	if zycie <= 0:
		pokonany.emit()
		queue_free()


## Wciągnięcie: strażnik na chwilę staje się malunkiem i wypada bez pancerza.
func wciagnij(punkt: Vector3, normalna: Vector3) -> void:
	if stan == Stan.W_SCIANIE:
		return
	stan = Stan.W_SCIANIE
	velocity = Vector3.ZERO
	Ulica.napis(srodek() + Vector3.UP, "WCIĄG!", Color("b9a6ff"))
	var na_scianie: Vector3 = punkt + normalna * 0.06
	na_scianie.y = global_position.y
	rotation.y = atan2(-normalna.x, -normalna.z)
	var tween: Tween = create_tween()
	tween.tween_property(self, "global_position", na_scianie, 0.2)
	tween.parallel().tween_property(_wizual, "scale", Vector3(1.0, 1.0, 0.05) * skala, 0.2)
	tween.tween_callback(_plaskosc.bind(1.0))
	tween.tween_interval(1.6)
	tween.tween_callback(_wypadnij.bind(normalna))


func _wypadnij(normalna: Vector3) -> void:
	_plaskosc(0.0)
	_wizual.scale = Vector3.ONE * skala
	global_position += normalna * 0.6
	velocity = normalna * 5.0
	stan = Stan.OGLUSZONY
	_czas = 2.5
	_zdejmij_pancerz()


func _plaskosc(wartosc: float) -> void:
	for material: ShaderMaterial in _materialy:
		material.set_shader_parameter("plaskosc", wartosc)


func _zdejmij_pancerz() -> void:
	if not pancerz:
		return
	pancerz = false
	_bez_pancerza = 0.0
	_pokaz_pancerz(false)
	Ulica.rozbryzg(srodek(), Vector3.UP, 24, Color("d8b04a"))


func _pokaz_pancerz(widoczny: bool) -> void:
	for czesc: MeshInstance3D in _czesci_pancerza:
		czesc.visible = widoczny


func zapisz_stan() -> Array:
	return [stan, global_position, rotation.y, _czas, pancerz, zycie]


func wczytaj_stan(dane: Array) -> void:
	var nowy: Stan = dane[0]
	if (nowy == Stan.W_SCIANIE) != (stan == Stan.W_SCIANIE):
		var plaski: bool = nowy == Stan.W_SCIANIE
		_plaskosc(1.0 if plaski else 0.0)
		_wizual.scale.z = skala * (0.05 if plaski else 1.0)
	stan = nowy
	_cel_pozycji = dane[1]
	_cel_obrotu = dane[2]
	_czas = dane[3]
	zycie = dane[5]
	var ma_pancerz: bool = dane[4]
	if pancerz != ma_pancerz:
		pancerz = ma_pancerz
		_pokaz_pancerz(pancerz)


func _odtworz(delta: float) -> void:
	var waga: float = 1.0 - exp(-15.0 * delta)
	global_position = global_position.lerp(_cel_pozycji, waga)
	rotation.y = lerp_angle(rotation.y, _cel_obrotu, waga)
	if stan != Stan.W_SCIANIE:
		_animuj(delta)


func _animuj(delta: float) -> void:
	if _krag != null:
		# Krąg rośnie do zasięgu fali: gdy dotknie brzegu, spada cios.
		_krag.visible = stan == Stan.FALA
		_krag.scale = Vector3.ONE * maxf(1.0 - clampf(_czas / czas_fali, 0.0, 1.0), 0.05)
	var cel: float = 0.0
	var blysk: float = 0.0
	if stan == Stan.ZAMACH:
		cel = 1.9
		blysk = 1.0 - clampf(_czas / czas_zamachu, 0.0, 1.0)
	elif stan == Stan.FALA:
		cel = 2.8
		blysk = 1.0 - clampf(_czas / czas_fali, 0.0, 1.0)
	elif stan == Stan.ODPOCZYNEK:
		cel = -1.3
	_halabarda.rotation.x = lerpf(_halabarda.rotation.x, cel, 1.0 - exp(-(8.0 if cel > 0.0 else 22.0) * delta))
	_wizual.rotation.z = sin(Time.get_ticks_msec() * 0.02) * 0.12 if stan == Stan.OGLUSZONY else 0.0
	for material: ShaderMaterial in _materialy:
		material.set_shader_parameter("sila_blysku", blysk * 0.7)


func _zbuduj() -> void:
	var ksztalt: CapsuleShape3D = CapsuleShape3D.new()
	ksztalt.radius = 0.45 * skala
	ksztalt.height = 2.0 * skala
	var kolizja: CollisionShape3D = CollisionShape3D.new()
	kolizja.shape = ksztalt
	kolizja.position.y = skala
	add_child(kolizja)
	_wizual = Node3D.new()
	add_child(_wizual)
	_wizual.scale = Vector3.ONE * skala
	if fala_co > 0:
		_zbuduj_krag()
	var czerwien: Color = Color("5a2a86") if jest_bossem() else Color("9c2f3a")
	var zloto: Color = Color("d8b04a")
	var ciemny: Color = Color("2c2b3d")
	_klocek(_wizual, Vector3(0.6, 0.8, 0.35), Vector3(0.0, 1.2, 0.0), ciemny)
	_klocek(_wizual, Vector3(0.2, 0.8, 0.25), Vector3(-0.18, 0.4, 0.0), ciemny)
	_klocek(_wizual, Vector3(0.2, 0.8, 0.25), Vector3(0.18, 0.4, 0.0), ciemny)
	_klocek(_wizual, Vector3(0.36, 0.36, 0.36), Vector3(0.0, 1.82, 0.0), ciemny)
	_klocek(_wizual, Vector3(0.26, 0.05, 0.03), Vector3(0.0, 1.84, -0.19), Color("ffe14a"))
	_czesci_pancerza.append(_klocek(_wizual, Vector3(0.74, 0.7, 0.5), Vector3(0.0, 1.28, 0.0), czerwien))
	_czesci_pancerza.append(_klocek(_wizual, Vector3(0.36, 0.16, 0.46), Vector3(-0.5, 1.56, 0.0), czerwien))
	_czesci_pancerza.append(_klocek(_wizual, Vector3(0.36, 0.16, 0.46), Vector3(0.5, 1.56, 0.0), czerwien))
	_czesci_pancerza.append(_klocek(_wizual, Vector3(0.5, 0.14, 0.5), Vector3(0.0, 2.04, 0.0), czerwien))
	_czesci_pancerza.append(_klocek(_wizual, Vector3(0.5, 0.08, 0.06), Vector3(0.0, 2.15, -0.24), zloto))
	_halabarda = Node3D.new()
	_halabarda.position = Vector3(0.55, 1.2, 0.0)
	_wizual.add_child(_halabarda)
	_klocek(_halabarda, Vector3(0.07, 2.2, 0.07), Vector3(0.0, 0.3, -0.2), Color("6b4a2f"))
	_klocek(_halabarda, Vector3(0.05, 0.5, 0.4), Vector3(0.0, 1.35, -0.32), Color("cfd6e6"))
	_materialy = Efekty.pomaluj(_wizual)


func _zbuduj_krag() -> void:
	var walec: CylinderMesh = CylinderMesh.new()
	walec.top_radius = zasieg_fali
	walec.bottom_radius = zasieg_fali
	walec.height = 0.04
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = Color(1.0, 0.35, 0.15, 0.45)
	walec.material = material
	_krag = MeshInstance3D.new()
	_krag.mesh = walec
	_krag.position.y = 0.05
	_krag.visible = false
	add_child(_krag)


func _klocek(rodzic: Node3D, wymiary: Vector3, miejsce: Vector3, kolor: Color) -> MeshInstance3D:
	var bryla: BoxMesh = BoxMesh.new()
	bryla.size = wymiary
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = kolor
	bryla.material = material
	var siatka: MeshInstance3D = MeshInstance3D.new()
	siatka.mesh = bryla
	siatka.position = miejsce
	rodzic.add_child(siatka)
	return siatka
