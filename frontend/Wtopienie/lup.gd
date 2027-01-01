class_name Lup
extends Node3D
## Skradzione wspomnienie. Zbiera się je dotykiem w 3D albo ręką ze ściany.

var _faza: float = 0.0
var _przerwa: float = 0.0


func _ready() -> void:
	add_to_group("lup")
	var bryla: PrismMesh = PrismMesh.new()
	bryla.size = Vector3(0.45, 0.6, 0.45)
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = Color("ffd23f")
	material.emission_enabled = true
	material.emission = Color("ffb300")
	material.emission_energy_multiplier = 0.8
	bryla.material = material
	var siatka: MeshInstance3D = MeshInstance3D.new()
	siatka.mesh = bryla
	add_child(siatka)


func _physics_process(delta: float) -> void:
	_faza += delta
	rotation.y = _faza * 2.0
	_przerwa -= delta
	var gracz: Zlodziej = Ulica.aktualna.lokalny if Ulica.aktualna != null else null
	if gracz != null and _przerwa <= 0.0 and gracz.w_3d() and gracz.srodek().distance_to(global_position) < 1.2:
		_przerwa = 0.5 # czekamy na zgodę hosta
		Ulica.aktualna.zabierz_lup(self)


func pokaz_zabranie() -> void:
	Efekty.napis(get_parent(), global_position + Vector3.UP * 0.5, "WSPOMNIENIE!", Color("ffd23f"))
	Efekty.rozbryzg(get_parent(), global_position, Vector3.UP, 20, Color("ffd23f"))
