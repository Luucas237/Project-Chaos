class_name Yokai
extends Node3D
## Płaski duch żyjący na ścianie (dziecko Powierzchni, na jej boku +Z lub -Z).
## Dotyk zabiera tusz. Zmazuje go pęd albo wcześniejsze ogłuszenie rozbryzgiem.

@export var predkosc: float = 1.8
## 1 = bok +Z ściany, -1 = bok -Z.
@export var bok: float = 1.0
@export var wysokosc: float = 1.0

var sciana: Powierzchnia

var _faza: float = 0.0
var _kierunek: float = 1.0
var _ogluszenie: float = 0.0
var _oczy: Array[MeshInstance3D] = []


func _ready() -> void:
	add_to_group("yokai")
	sciana = get_parent() as Powierzchnia
	position.y = -sciana.rozmiar.y * 0.5 + wysokosc
	position.z = bok * (sciana.rozmiar.z * 0.5 + 0.03)
	_plama(Vector3(0.55, 0.65, 0.02), Vector3.ZERO, Color("1b1430"))
	for x: float in [-0.28, 0.0, 0.28] as Array[float]:
		_plama(Vector3(0.17, 0.3, 0.02), Vector3(x, -0.5, 0.0), Color("1b1430"))
	for x: float in [-0.2, 0.2] as Array[float]:
		_oczy.append(_plama(Vector3(0.12, 0.17, 0.03), Vector3(x, 0.12, 0.02 * bok), Color("ff3fa4")))


func ogluszony() -> bool:
	return _ogluszenie > 0.0


func ogluszenie(sekundy: float) -> void:
	_ogluszenie = sekundy


func zmaz() -> void:
	Efekty.napis(sciana.get_parent(), global_position + Vector3.UP * 0.5, "ZMAZANY!", Color("b9a6ff"))
	Efekty.rozbryzg(sciana.get_parent(), global_position, sciana.global_basis.z * bok, 30)
	queue_free()


func zapisz_stan() -> Array:
	return [position.x, _kierunek, _ogluszenie]


func wczytaj_stan(dane: Array) -> void:
	position.x = dane[0]
	_kierunek = dane[1]
	_ogluszenie = dane[2]


func _physics_process(delta: float) -> void:
	_faza += delta
	for oko: MeshInstance3D in _oczy:
		oko.scale.y = 0.03 if ogluszony() else 0.17
	if ogluszony():
		_ogluszenie -= delta
		rotation.z = sin(_faza * 20.0) * 0.15
		return
	rotation.z = 0.0
	position.x += _kierunek * predkosc * delta
	position.y = -sciana.rozmiar.y * 0.5 + wysokosc + sin(_faza * 3.0) * 0.12
	if absf(position.x) > sciana.rozmiar.x * 0.5 - 0.7:
		_kierunek = -signf(position.x)


func _plama(skala: Vector3, miejsce: Vector3, kolor: Color) -> MeshInstance3D:
	var kula: SphereMesh = SphereMesh.new()
	kula.radius = 1.0
	kula.height = 2.0
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = kolor
	kula.material = material
	var siatka: MeshInstance3D = MeshInstance3D.new()
	siatka.mesh = kula
	siatka.scale = skala
	siatka.position = miejsce
	add_child(siatka)
	return siatka
