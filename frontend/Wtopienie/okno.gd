@tool
class_name Okno
extends Node3D
## Okno na ścianie: platforma dla gracza w 2D. Stoi się na parapecie i na gzymsie nad oknem.
## Dodaj jako dziecko Powierzchni i przesuwaj po niej. Do ściany przykleja się samo.

const WYSTAWANIE: float = 0.15 # o tyle parapet jest szerszy od okna z każdej strony

@export var rozmiar: Vector2 = Vector2(1.4, 1.1):
	set(wartosc):
		rozmiar = wartosc
		if is_inside_tree():
			_zbuduj()
@export var zapalone: bool = true:
	set(wartosc):
		zapalone = wartosc
		if is_inside_tree():
			_zbuduj()


func _ready() -> void:
	_zbuduj()
	var sciana: Powierzchnia = get_parent() as Powierzchnia
	if sciana == null:
		push_warning("Okno musi być dzieckiem Powierzchni.")
		return
	sciana.okna.append(self)
	var n: Vector3 = normalna()
	position += n * (absf(n.dot(sciana.rozmiar)) * 0.5 - position.dot(n))
	rotation = Vector3(0.0, atan2(n.x, n.z), 0.0)


## Bok ściany (w jej układzie), na którym jest okno: ten, do którego ma najbliżej.
func normalna() -> Vector3:
	var sciana: Powierzchnia = get_parent()
	var pol: Vector3 = sciana.rozmiar * 0.5
	if absf(position.x) - pol.x > absf(position.z) - pol.z:
		return Vector3(signf(position.x), 0.0, 0.0)
	return Vector3(0.0, 0.0, 1.0 if position.z >= 0.0 else -1.0)


## Wysokości (w układzie ściany), na których można stanąć.
func polki() -> Array[float]:
	return [position.y - rozmiar.y * 0.5, position.y + rozmiar.y * 0.5]


func _zbuduj() -> void:
	for dziecko: Node in get_children():
		dziecko.queue_free()
	var rama: Color = Color("2c2433")
	var szyba: Color = Color("ffcf70") if zapalone else Color("34406b")
	_listwa(Vector3(rozmiar.x, rozmiar.y, 0.02), Vector3(0.0, 0.0, 0.01), szyba, zapalone)
	_listwa(Vector3(0.07, rozmiar.y, 0.03), Vector3(0.0, 0.0, 0.015), rama, false)
	_listwa(Vector3(rozmiar.x, 0.06, 0.03), Vector3(0.0, 0.0, 0.015), rama, false)
	for strona: float in [-1.0, 1.0] as Array[float]:
		_listwa(Vector3(0.09, rozmiar.y, 0.04), Vector3(strona * rozmiar.x * 0.5, 0.0, 0.02), rama, false)
		# Górna krawędź listwy jest dokładnie na wysokości półki.
		_listwa(Vector3(rozmiar.x + WYSTAWANIE * 2.0, 0.12, 0.2),
			Vector3(0.0, strona * rozmiar.y * 0.5 - 0.06, 0.1), Color("e9dcc3"), false)


func _listwa(wymiary: Vector3, miejsce: Vector3, kolor: Color, swieci: bool) -> void:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = kolor
	material.roughness = 1.0
	if swieci:
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var bryla: BoxMesh = BoxMesh.new()
	bryla.size = wymiary
	bryla.material = material
	var siatka: MeshInstance3D = MeshInstance3D.new()
	siatka.mesh = bryla
	siatka.position = miejsce
	add_child(siatka)
