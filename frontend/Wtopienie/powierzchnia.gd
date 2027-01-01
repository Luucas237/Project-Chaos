@tool
class_name Powierzchnia
extends StaticBody3D
## Prostopadłościan, w który można się wtopić. Rodzaj zmienia zasady ruchu w 2D.
## Siatka i kolizja powstają same z pola "rozmiar", także w edytorze.

enum Typ { BETON, PAPIER, CEGLA, SZKLO, NEON, WODA, METAL, TKANINA }

## predkosc, przyspieszenie, tarcie (m/s²), tusz (zużycie na sekundę), halas (m)
const DANE: Dictionary = {
	Typ.PAPIER: {"nazwa": "Papier", "predkosc": 9.0, "przyspieszenie": 40.0, "tarcie": 30.0, "tusz": 7.0, "halas": 0.0, "kolor": Color("f2e3bd")},
	Typ.CEGLA: {"nazwa": "Cegła", "predkosc": 5.5, "przyspieszenie": 30.0, "tarcie": 30.0, "tusz": 8.0, "halas": 0.0, "kolor": Color("b5533c")},
	Typ.SZKLO: {"nazwa": "Szkło", "predkosc": 7.0, "przyspieszenie": 25.0, "tarcie": 12.0, "tusz": 9.0, "halas": 0.0, "kolor": Color("8fd8e8")},
	Typ.NEON: {"nazwa": "Neon", "predkosc": 16.0, "przyspieszenie": 60.0, "tarcie": 20.0, "tusz": 12.0, "halas": 0.0, "kolor": Color("ff3fa4")},
	Typ.WODA: {"nazwa": "Woda (odwrócone sterowanie)", "predkosc": 6.0, "przyspieszenie": 14.0, "tarcie": 5.0, "tusz": 14.0, "halas": 0.0, "kolor": Color("3f7fc4")},
	Typ.METAL: {"nazwa": "Metal (głośny i śliski)", "predkosc": 8.0, "przyspieszenie": 12.0, "tarcie": 2.0, "tusz": 8.0, "halas": 12.0, "kolor": Color("7d8aa0")},
	Typ.TKANINA: {"nazwa": "Tkanina", "predkosc": 6.0, "przyspieszenie": 25.0, "tarcie": 20.0, "tusz": 6.0, "halas": 0.0, "kolor": Color("c9304f")},
}
const KOLOR_BETONU: Color = Color("59607a")
## Cieńsze ściany można przesiąknąć na drugą stronę.
const GRUBOSC_PRZESIAKANIA: float = 0.6

@export var typ: Typ = Typ.CEGLA:
	set(wartosc):
		typ = wartosc
		_odswiez()
@export var rozmiar: Vector3 = Vector3(4.0, 4.0, 0.3):
	set(wartosc):
		rozmiar = wartosc
		_odswiez()
## Czy Rozdarcie ją niszczy.
@export var zniszczalna: bool = false
## Wychylenie w stopniach. Dla flag i szyldów, które wożą gracza.
@export var kolysanie: float = 0.0
## Przesunięcie do drugiego przystanku. Ściana jeździ tam i z powrotem (pociąg).
@export var jazda: Vector3 = Vector3.ZERO
@export var czas_jazdy: float = 6.0
@export var czas_postoju: float = 3.0
## Zmienia kolor betonu i metalu. Przezroczysty = domyślny kolor rodzaju ściany.
@export var wlasny_kolor: Color = Color.TRANSPARENT:
	set(wartosc):
		wlasny_kolor = wartosc
		_odswiez()

## Czas ruchu, wyrównywany przez hosta.
var czas: float = 0.0
## Okna dopisują się tu same.
var okna: Array[Okno] = []

var _siatka: MeshInstance3D
var _kolizja: CollisionShape3D
var _obrot_start: float = 0.0
var _miejsce_start: Vector3


func _ready() -> void:
	_siatka = MeshInstance3D.new()
	_kolizja = CollisionShape3D.new()
	add_child(_siatka)
	add_child(_kolizja)
	_obrot_start = rotation.y
	_miejsce_start = position
	_odswiez()


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint() or not ruchoma():
		return
	czas += delta
	rotation.y = _obrot_start + deg_to_rad(kolysanie) * sin(czas * 1.3)
	if jezdzi():
		position = _miejsce_start + jazda * _postep_jazdy()


func ruchoma() -> bool:
	return jezdzi() or not is_zero_approx(kolysanie)


func jezdzi() -> bool:
	return not jazda.is_zero_approx()


# 0 = pierwszy przystanek, 1 = drugi. Kolejno: postój, jazda, postój, powrót.
func _postep_jazdy() -> float:
	var polowa: float = czas_postoju + czas_jazdy
	var t: float = fmod(czas, polowa * 2.0)
	var postep: float = smoothstep(0.0, 1.0, (fmod(t, polowa) - czas_postoju) / czas_jazdy)
	return postep if t < polowa else 1.0 - postep


func mozna_wejsc() -> bool:
	return typ != Typ.BETON and is_inside_tree() and not is_queued_for_deletion()


func dane() -> Dictionary:
	return DANE[typ]


## Rozrywa ścianę na kawałki.
func rozerwij(punkt: Vector3, kierunek: Vector3) -> void:
	var swiat: Node = get_parent()
	for i: int in 16:
		var kawalek: RigidBody3D = RigidBody3D.new()
		var bryla: BoxMesh = BoxMesh.new()
		bryla.size = Vector3(randf_range(0.2, 0.7), randf_range(0.2, 0.7), 0.12)
		var wyglad: MeshInstance3D = MeshInstance3D.new()
		wyglad.mesh = bryla
		wyglad.material_override = _siatka.material_override
		var ksztalt: BoxShape3D = BoxShape3D.new()
		ksztalt.size = bryla.size
		var kolizja: CollisionShape3D = CollisionShape3D.new()
		kolizja.shape = ksztalt
		kawalek.add_child(wyglad)
		kawalek.add_child(kolizja)
		# Własna warstwa: gruz spada na ziemię, ale nie blokuje postaci.
		kawalek.collision_layer = 8
		kawalek.collision_mask = 1
		swiat.add_child(kawalek)
		kawalek.global_position = punkt + global_basis * Vector3(
			randf_range(-1.0, 1.0) * minf(rozmiar.x * 0.4, 1.6),
			randf_range(-0.6, 1.4), randf_range(-1.0, 1.0) * minf(rozmiar.z * 0.4, 1.6))
		kawalek.linear_velocity = kierunek * randf_range(3.0, 8.0) + Vector3.UP * randf_range(1.0, 5.0)
		kawalek.angular_velocity = Vector3(randf(), randf(), randf()) * 8.0
		get_tree().create_timer(4.0).timeout.connect(kawalek.queue_free)
	queue_free()


func _odswiez() -> void:
	if _siatka == null:
		return
	var bryla: BoxMesh = BoxMesh.new()
	bryla.size = rozmiar
	_siatka.mesh = bryla
	var ksztalt: BoxShape3D = BoxShape3D.new()
	ksztalt.size = rozmiar
	_kolizja.shape = ksztalt

	var kolor: Color = KOLOR_BETONU
	if typ != Typ.BETON:
		kolor = DANE[typ]["kolor"]
	if wlasny_kolor.a > 0.0:
		kolor = wlasny_kolor
	if typ == Typ.SZKLO or typ == Typ.WODA:
		var szklo: StandardMaterial3D = StandardMaterial3D.new()
		szklo.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		szklo.albedo_color = Color(kolor, 0.35 if typ == Typ.SZKLO else 0.75)
		szklo.roughness = 0.1
		_siatka.material_override = szklo
		return
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = preload("res://frontend/Wtopienie/powierzchnia.gdshader")
	material.set_shader_parameter("typ", typ)
	material.set_shader_parameter("kolor", kolor)
	_siatka.material_override = material
