class_name CelMisji
extends Node3D
## Przedmiot misji. Pieczęć jest dzieckiem Powierzchni i zrywa ją tylko malunek na tej ścianie.
## Skarb podnosi się w 3D, a potem unosi się nad głową niosącego.

enum Rodzaj { PIECZEC, MASKA, SERCE }

@export var rodzaj: Rodzaj = Rodzaj.PIECZEC

var _dom: Vector3
var _faza: float = 0.0
var _przerwa: float = 0.0


func _ready() -> void:
	add_to_group("cel_misji")
	_dom = global_position
	match rodzaj:
		Rodzaj.PIECZEC:
			_bryla(_klocek(Vector3(0.6, 1.0, 0.04)), Vector3.ZERO, Color("fff3d0"))
			_bryla(_klocek(Vector3(0.12, 0.7, 0.06)), Vector3.ZERO, Color("e8274b"))
			_bryla(_klocek(Vector3(0.4, 0.1, 0.06)), Vector3(0.0, 0.2, 0.0), Color("e8274b"))
			_bryla(_klocek(Vector3(0.4, 0.1, 0.06)), Vector3(0.0, -0.12, 0.0), Color("e8274b"))
		Rodzaj.MASKA:
			_bryla(_kula(0.36), Vector3.ZERO, Color("fff6e6"), Vector3(1.0, 1.25, 0.5))
			for x: float in [-0.14, 0.14] as Array[float]:
				_bryla(_klocek(Vector3(0.14, 0.05, 0.05)), Vector3(x, 0.08, 0.17), Color("1b1430"))
				_bryla(_klocek(Vector3(0.1, 0.3, 0.1)), Vector3(x * 1.6, 0.46, 0.0), Color("e8274b"))
			_bryla(_klocek(Vector3(0.2, 0.05, 0.05)), Vector3(0.0, -0.2, 0.17), Color("e8274b"))
		Rodzaj.SERCE:
			for x: float in [-0.19, 0.19] as Array[float]:
				_bryla(_kula(0.28), Vector3(x, 0.16, 0.0), Color("ff3f78"))
			var czubek: MeshInstance3D = _bryla(_klocek(Vector3(0.5, 0.5, 0.3)), Vector3(0.0, -0.05, 0.0), Color("ff3f78"))
			czubek.rotation.z = PI / 4.0
	if rodzaj != Rodzaj.PIECZEC:
		var swiatlo: OmniLight3D = OmniLight3D.new()
		swiatlo.light_color = Color("ffd6a0") if rodzaj == Rodzaj.MASKA else Color("ff5a90")
		swiatlo.omni_range = 4.0
		add_child(swiatlo)


func _physics_process(delta: float) -> void:
	_faza += delta
	_przerwa -= delta
	var ulica: Ulica = Ulica.aktualna
	if ulica == null or not visible:
		return
	if rodzaj == Rodzaj.PIECZEC:
		scale = Vector3.ONE * (1.0 + sin(_faza * 4.0) * 0.06)
	else:
		rotation.y = _faza * 1.5
		var niosacy: Zlodziej = ulica.gracz(ulica.misje.niosacy) if ulica.misje.niosacy_przedmiot() == String(name) else null
		var miejsce: Vector3 = _dom if niosacy == null else niosacy.global_position + Vector3.UP * 2.45
		scale = Vector3.ONE * (1.0 if niosacy == null else 0.45) # niesiony nie zasÅania widoku
		global_position = miejsce + Vector3.UP * sin(_faza * 2.0) * 0.1
	if ulica.lokalny != null and _przerwa <= 0.0 and ulica.misje.mozna_wziac(String(name)) and _w_zasiegu(ulica.lokalny):
		_przerwa = 0.5 # czekamy na zgodę hosta
		ulica.misje.wez(String(name))


func _w_zasiegu(gracz: Zlodziej) -> bool:
	if rodzaj == Rodzaj.PIECZEC:
		return gracz.stan == Zlodziej.Stan.W_SCIANIE and gracz.powierzchnia == get_parent() \
			and gracz.dotyka_na_scianie(global_position, 1.0)
	return gracz.w_3d() and gracz.srodek().distance_to(global_position) < 1.5


func _klocek(wymiary: Vector3) -> BoxMesh:
	var bryla: BoxMesh = BoxMesh.new()
	bryla.size = wymiary
	return bryla


func _kula(promien: float) -> SphereMesh:
	var bryla: SphereMesh = SphereMesh.new()
	bryla.radius = promien
	bryla.height = promien * 2.0
	return bryla


func _bryla(bryla: PrimitiveMesh, miejsce: Vector3, kolor: Color, proporcje: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = kolor
	material.emission_enabled = true
	material.emission = kolor
	material.emission_energy_multiplier = 0.45
	bryla.material = material
	var siatka: MeshInstance3D = MeshInstance3D.new()
	siatka.mesh = bryla
	siatka.position = miejsce
	siatka.scale = proporcje
	add_child(siatka)
	return siatka
