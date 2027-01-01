@tool
class_name Dekoracja
extends Node3D
## Ozdoby bez kolizji: wiśnia, latarnia, torii i tory.

enum Rodzaj { WISNIA, LATARNIA, TORII, TORY }

@export var rodzaj: Rodzaj = Rodzaj.WISNIA:
	set(wartosc):
		rodzaj = wartosc
		if is_inside_tree():
			_zbuduj()
## Długość torów.
@export var dlugosc: float = 10.0:
	set(wartosc):
		dlugosc = wartosc
		if is_inside_tree():
			_zbuduj()


func _ready() -> void:
	_zbuduj()


func _zbuduj() -> void:
	for dziecko: Node in get_children():
		dziecko.queue_free()
	match rodzaj:
		Rodzaj.WISNIA:
			_klocek(Vector3(0.35, 2.4, 0.35), Vector3(0.0, 1.2, 0.0), Color("4a3040"))
			var korony: Array[Vector4] = [Vector4(0.0, 3.2, 0.0, 1.3), Vector4(0.9, 2.8, 0.3, 0.9),
				Vector4(-0.9, 2.9, -0.2, 0.95), Vector4(0.1, 2.8, -0.9, 0.85), Vector4(-0.1, 2.7, 0.9, 0.85)]
			for i: int in korony.size():
				var k: Vector4 = korony[i]
				_kula(k.w, Vector3(k.x, k.y, k.z), Color("ff9ecb") if i % 2 == 0 else Color("f27fb5"))
		Rodzaj.LATARNIA:
			_klocek(Vector3(0.12, 2.6, 0.12), Vector3(0.0, 1.3, 0.0), Color("2c2433"))
			_kula(0.34, Vector3(0.0, 2.8, 0.0), Color("ffb84d"), true)
			_klocek(Vector3(0.4, 0.08, 0.4), Vector3(0.0, 3.15, 0.0), Color("2c2433"))
			var swiatlo: OmniLight3D = OmniLight3D.new()
			swiatlo.position.y = 2.8
			swiatlo.light_color = Color("ffb870")
			swiatlo.omni_range = 7.0
			add_child(swiatlo)
		Rodzaj.TORII:
			var czerwien: Color = Color("d8344a")
			for z: float in [-2.7, 2.7] as Array[float]:
				_klocek(Vector3(0.45, 5.0, 0.45), Vector3(0.0, 2.5, z), czerwien)
			_klocek(Vector3(0.35, 0.35, 6.2), Vector3(0.0, 3.9, 0.0), czerwien)
			_klocek(Vector3(0.6, 0.45, 7.6), Vector3(0.0, 5.0, 0.0), czerwien)
			_klocek(Vector3(0.75, 0.15, 8.0), Vector3(0.0, 5.3, 0.0), Color("2c2433"))
		Rodzaj.TORY:
			for z: float in [-0.6, 0.6] as Array[float]:
				_klocek(Vector3(dlugosc, 0.12, 0.12), Vector3(0.0, 0.0, z), Color("aab4c8"))
			for i: int in int(dlugosc):
				_klocek(Vector3(0.25, 0.1, 1.8), Vector3(i - dlugosc * 0.5 + 0.5, -0.1, 0.0), Color("4a3040"))


func _klocek(wymiary: Vector3, miejsce: Vector3, kolor: Color) -> void:
	var bryla: BoxMesh = BoxMesh.new()
	bryla.size = wymiary
	_dodaj(bryla, miejsce, kolor, false)


func _kula(promien: float, miejsce: Vector3, kolor: Color, swieci: bool = false) -> void:
	var bryla: SphereMesh = SphereMesh.new()
	bryla.radius = promien
	bryla.height = promien * 2.0
	_dodaj(bryla, miejsce, kolor, swieci)


func _dodaj(bryla: PrimitiveMesh, miejsce: Vector3, kolor: Color, swieci: bool) -> void:
	if swieci:
		var material: StandardMaterial3D = StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.albedo_color = kolor
		bryla.material = material
	else: # ten sam komiksowy cień co na ścianach
		var cel: ShaderMaterial = ShaderMaterial.new()
		cel.shader = preload("res://frontend/Wtopienie/powierzchnia.gdshader")
		cel.set_shader_parameter("typ", 0)
		cel.set_shader_parameter("kolor", kolor)
		bryla.material = cel
	var siatka: MeshInstance3D = MeshInstance3D.new()
	siatka.mesh = bryla
	siatka.position = miejsce
	add_child(siatka)
