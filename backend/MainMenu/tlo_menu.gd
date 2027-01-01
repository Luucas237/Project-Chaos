extends Node3D
## Żywe tło menu: złodziej na dachu przed księżycem, a pod nim malunek biegnący po oknach.

const KOLORY: Array[Color] = [Color("d9a86c"), Color("6fb1ff"), Color("7ddc8b"), Color("d98cff")]
const OKNA: Array[Vector2] = [Vector2(-0.2, 1.5), Vector2(2.6, 2.5), Vector2(5.4, 1.6), Vector2(8.2, 2.7)]
const POL_OKNA: float = 0.75
const PREDKOSC: float = 3.4
const START_X: float = -11.0
const KONIEC_X: float = 13.5
const DACH: float = 4.6

var _czas: float = 0.0
var _biegacz: Node3D
var _materialy_biegacza: Array[ShaderMaterial] = []
var _x: float = START_X
var _okrazenie: int = 0
var _szalik: Array[Node3D] = []
var _bohater: Node3D
var _kamera: Camera3D
var _wychylenie: Vector2 = Vector2.ZERO


func _ready() -> void:
	_zbuduj_swiatlo()
	_zbuduj_ulice()
	_zbuduj_niebo()
	_zbuduj_postacie()
	_zbuduj_platki()
	_kamera = Camera3D.new()
	_kamera.fov = 50.0
	add_child(_kamera)
	_kamera.make_current()


func _process(delta: float) -> void:
	_czas += delta
	# Lekka paralaksa za myszą i powolne kołysanie.
	var ekran: Vector2 = get_viewport().get_visible_rect().size
	var mysz: Vector2 = (get_viewport().get_mouse_position() / ekran - Vector2(0.5, 0.5)).clampf(-0.5, 0.5)
	_wychylenie = _wychylenie.lerp(mysz, 1.0 - exp(-3.0 * delta))
	_kamera.position = Vector3(_wychylenie.x * 1.4 + sin(_czas * 0.25) * 0.25, 3.0 - _wychylenie.y * 0.7, 13.0)
	_kamera.look_at(Vector3(0.0, 3.9, 0.0))
	_animuj_biegacza(delta)
	_animuj_bohatera()


func _animuj_biegacza(delta: float) -> void:
	_x += PREDKOSC * delta
	if _x > KONIEC_X:
		_x = START_X
		_okrazenie += 1
		_materialy_biegacza[0].set_shader_parameter("kolor", KOLORY[_okrazenie % KOLORY.size()])
	var stopy: float = 0.0
	var w_locie: bool = false
	var od: Vector2 = Vector2(OKNA[0].x - POL_OKNA - 1.4, 0.0) # tu zaczyna się pierwszy skok
	for okno: Vector2 in OKNA:
		var do_okna: float = okno.x - POL_OKNA
		if _x > od.x and _x < do_okna:
			var s: float = (_x - od.x) / (do_okna - od.x)
			stopy = lerpf(od.y, okno.y, s) + 2.6 * s * (1.0 - s)
			w_locie = true
			break
		if _x >= do_okna and _x <= okno.x + POL_OKNA:
			stopy = okno.y
			break
		od = Vector2(okno.x + POL_OKNA, okno.y)
		if okno == OKNA[-1] and _x > od.x: # zeskok na ulicę
			stopy = maxf(od.y + (_x - od.x) * 0.8 - (_x - od.x) * (_x - od.x) * 1.1, 0.0)
			w_locie = stopy > 0.0
	# Oś X modelu patrzy w ścianę, więc spłaszczenie jej robi z postaci malunek.
	_biegacz.transform = Transform3D(Basis(Vector3(0.0, 0.0, 0.04), Vector3(0.0, 0.62, 0.0), Vector3(-0.62, 0.0, 0.0)),
		Vector3(_x, stopy, 0.05))
	var faza: float = _czas * 11.0
	var wymach: float = sin(faza) * 0.95
	_staw(_biegacz, "NogaL", 0.9 if w_locie else wymach)
	_staw(_biegacz, "NogaP", -0.4 if w_locie else -wymach)
	_staw(_biegacz, "NogaL/Kolano", -1.2 if w_locie else -maxf(0.0, cos(faza)) * 1.2)
	_staw(_biegacz, "NogaP/Kolano", -0.7 if w_locie else -maxf(0.0, -cos(faza)) * 1.2)
	_staw(_biegacz, "RekaL", 2.2 if w_locie else -wymach)
	_staw(_biegacz, "RekaP", -0.8 if w_locie else wymach)
	_staw(_biegacz, "RekaL/Lokiec", 0.9)
	_staw(_biegacz, "RekaP/Lokiec", 0.9)


func _animuj_bohatera() -> void:
	_bohater.position.y = DACH + sin(_czas * 1.6) * 0.015
	for i: int in _szalik.size():
		_szalik[i].rotation = Vector3(0.0, sin(_czas * 3.4 - i * 0.7) * 0.22, sin(_czas * 2.6 - i * 0.8) * 0.2 - 0.03)


func _staw(postac: Node3D, sciezka: String, kat: float) -> void:
	var staw: Node3D = postac.get_node(sciezka)
	staw.rotation.x = kat


# ---------------------------------------------------------------- budowa

func _zbuduj_swiatlo() -> void:
	var srodowisko: Environment = Environment.new()
	srodowisko.background_mode = Environment.BG_COLOR
	srodowisko.background_color = Color("241a4a")
	srodowisko.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	srodowisko.ambient_light_color = Color("9e99d9")
	srodowisko.ambient_light_energy = 0.7
	srodowisko.glow_enabled = true
	var wezel: WorldEnvironment = WorldEnvironment.new()
	wezel.environment = srodowisko
	add_child(wezel)
	var ksiezyc: DirectionalLight3D = DirectionalLight3D.new()
	ksiezyc.rotation_degrees = Vector3(-38.0, 35.0, 0.0)
	ksiezyc.light_color = Color("ffeeda")
	ksiezyc.shadow_enabled = true
	add_child(ksiezyc)


func _zbuduj_ulice() -> void:
	_sciana(Powierzchnia.Typ.BETON, Vector3(60.0, 1.0, 30.0), Vector3(0.0, -0.5, 5.0))
	var mur: Powierzchnia = _sciana(Powierzchnia.Typ.CEGLA, Vector3(34.0, DACH, 3.0), Vector3(0.0, DACH * 0.5, -1.5))
	_sciana(Powierzchnia.Typ.BETON, Vector3(34.4, 0.22, 3.4), Vector3(0.0, DACH + 0.0, -1.5)) # gzyms dachu
	for i: int in OKNA.size():
		var okno: Okno = Okno.new()
		okno.zapalone = i != 2
		# Gzyms nad oknem jest półką, po której biegnie malunek.
		okno.position = Vector3(OKNA[i].x, OKNA[i].y - okno.rozmiar.y * 0.5 - DACH * 0.5, 1.5)
		mur.add_child(okno)
	var duch: Yokai = Yokai.new()
	duch.wysokosc = 0.9
	mur.add_child(duch)
	_sciana(Powierzchnia.Typ.NEON, Vector3(9.0, 0.14, 0.14), Vector3(4.2, DACH - 0.45, 0.12))


func _zbuduj_niebo() -> void:
	# Ksiezyc stoi dokładnie za bohaterem, patrząc z kamery.
	_kula(Vector3(13.6, 11.2, -26.0), 6.4, Color("ffe9b8"))
	_kula(Vector3(14.0, 11.4, -30.0), 8.2, Color("5b3f86"))
	var losowe: RandomNumberGenerator = RandomNumberGenerator.new()
	losowe.seed = 7
	for i: int in 26: # sylwetki miasta
		var wysokosc: float = losowe.randf_range(5.0, 11.5)
		var x: float = -34.0 + i * 2.8
		_blok(Vector3(2.6, wysokosc, 1.0), Vector3(x, wysokosc * 0.5, -18.0 - losowe.randf() * 3.0), Color("191236"))
		for j: int in 3:
			if losowe.randf() < 0.6:
				_blok(Vector3(0.3, 0.42, 0.1), Vector3(x + losowe.randf_range(-0.8, 0.8),
					losowe.randf_range(wysokosc * 0.55, wysokosc - 0.6), -17.3), Color("ffb84d"))
	for i: int in 60:
		_kula(Vector3(losowe.randf_range(-40.0, 30.0), losowe.randf_range(10.0, 30.0), -36.0),
			losowe.randf_range(0.04, 0.12), Color("d9d2ff"))


func _zbuduj_postacie() -> void:
	_biegacz = _postac()
	add_child(_biegacz)
	_materialy_biegacza = Efekty.pomaluj(_biegacz)
	for material: ShaderMaterial in _materialy_biegacza:
		material.set_shader_parameter("plaskosc", 1.0)

	_bohater = _postac()
	_bohater.position = Vector3(4.9, DACH, -0.6)
	_bohater.rotation.y = deg_to_rad(150.0)
	_bohater.scale = Vector3.ONE * 1.35
	add_child(_bohater)
	Efekty.pomaluj(_bohater)
	# Pewna siebie poza: rozstawione nogi, ręce na biodrach.
	for strona: float in [-1.0, 1.0] as Array[float]:
		var litera: String = "L" if strona < 0.0 else "P"
		_bohater.get_node("Noga" + litera).rotation.z = strona * 0.2
		_bohater.get_node("Reka" + litera).rotation.z = strona * 0.75
		_bohater.get_node("Reka" + litera + "/Lokiec").rotation.z = strona * -1.6
	var rodzic: Node3D = Node3D.new()
	rodzic.position = Vector3(4.9, DACH + 2.06, -0.62)
	add_child(rodzic)
	_blok(Vector3(0.36, 0.16, 0.34), Vector3.ZERO, Color("e8274b"), rodzic)
	for i: int in 9:
		var ogniwo: Node3D = Node3D.new()
		ogniwo.position = Vector3(0.14 if i == 0 else 0.25, 0.0, 0.0)
		rodzic.add_child(ogniwo)
		_blok(Vector3(0.28, 0.2 - i * 0.008, 0.03), Vector3(0.13, 0.0, 0.0), Color("e8274b"), ogniwo)
		_szalik.append(ogniwo)
		rodzic = ogniwo


func _zbuduj_platki() -> void:
	var platki: CPUParticles3D = CPUParticles3D.new()
	var platek: QuadMesh = QuadMesh.new()
	platek.size = Vector2(0.13, 0.09)
	platek.material = _plaski(Color("ff9ecb"))
	platki.mesh = platek
	platki.amount = 70
	platki.lifetime = 9.0
	platki.preprocess = 9.0
	platki.position = Vector3(3.0, 9.0, 3.0)
	platki.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	platki.emission_box_extents = Vector3(14.0, 1.0, 3.0)
	platki.direction = Vector3(-1.0, -0.4, 0.0)
	platki.initial_velocity_min = 0.6
	platki.initial_velocity_max = 1.4
	platki.gravity = Vector3(-0.05, -0.12, 0.0)
	platki.particle_flag_rotate_y = true
	platki.angle_max = 360.0
	platki.angular_velocity_min = -120.0
	platki.angular_velocity_max = 120.0
	add_child(platki)


# Sam wygląd manekina, bez sterowania i kamery.
func _postac() -> Node3D:
	var scena: PackedScene = load("res://frontend/Manekin/manekin.tscn")
	var manekin: Node = scena.instantiate()
	var wizual: Node3D = manekin.get_node("Wizual")
	manekin.remove_child(wizual)
	wizual.owner = null
	manekin.free()
	return wizual


func _sciana(typ: Powierzchnia.Typ, rozmiar: Vector3, miejsce: Vector3) -> Powierzchnia:
	var sciana: Powierzchnia = Powierzchnia.new()
	sciana.typ = typ
	sciana.rozmiar = rozmiar
	sciana.position = miejsce
	add_child(sciana)
	return sciana


func _kula(miejsce: Vector3, promien: float, kolor: Color) -> void:
	var kula: SphereMesh = SphereMesh.new()
	kula.radius = promien
	kula.height = promien * 2.0
	_siatka(kula, miejsce, kolor, self)


func _blok(rozmiar: Vector3, miejsce: Vector3, kolor: Color, rodzic: Node3D = self) -> void:
	var bryla: BoxMesh = BoxMesh.new()
	bryla.size = rozmiar
	_siatka(bryla, miejsce, kolor, rodzic)


func _siatka(bryla: PrimitiveMesh, miejsce: Vector3, kolor: Color, rodzic: Node3D) -> void:
	bryla.material = _plaski(kolor)
	var siatka: MeshInstance3D = MeshInstance3D.new()
	siatka.mesh = bryla
	siatka.position = miejsce
	siatka.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rodzic.add_child(siatka)


func _plaski(kolor: Color) -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = kolor
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return material
