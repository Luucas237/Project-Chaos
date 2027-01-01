extends Node3D
## Scena testowa manekina. W trybie 2D spłaszcza wygląd świata:
## ściany, w które można wejść, są jasne, a te z innej głębokości to ciemne tło.

const KOLOR_SCIANY_2D: Color = Color("e8a33d")
const KOLOR_TLA_2D: Color = Color("2b3350")
const KOLOR_PODLOGI_2D: Color = Color("55607f")

@onready var _manekin: Manekin = $Manekin
@onready var _srodowisko: Environment = $WorldEnvironment.environment
@onready var _napis: Label = $HUD/Napis


func _ready() -> void:
	_manekin.wymiar_zmieniony.connect(_na_zmiane_wymiaru)
	_na_zmiane_wymiaru(false, 0.0)


func _na_zmiane_wymiaru(tryb_2d: bool, glebokosc: float) -> void:
	_srodowisko.background_mode = Environment.BG_COLOR if tryb_2d else Environment.BG_SKY
	_napis.text = "Tryb 2D  |  A/D ruch, Spacja skok, TAB wróć do 3D" if tryb_2d \
		else "Tryb 3D  |  WASD ruch, mysz kamera, Spacja skok, TAB przejdź do 2D"

	for wezel: Node in get_tree().get_nodes_in_group("sciany"):
		var siatka: MeshInstance3D = wezel.get_node("Siatka")
		if not tryb_2d:
			siatka.material_override = null
			continue
		var kolor: Color = KOLOR_TLA_2D
		if wezel.name == "Podloga":
			kolor = KOLOR_PODLOGI_2D
		elif _na_plaszczyznie(siatka, glebokosc):
			kolor = KOLOR_SCIANY_2D
		siatka.material_override = _plaski_material(kolor)


func _na_plaszczyznie(siatka: MeshInstance3D, glebokosc: float) -> bool:
	var obszar: AABB = siatka.global_transform * siatka.get_aabb()
	return obszar.position.z < glebokosc + Manekin.PROMIEN_POSTACI \
		and obszar.end.z > glebokosc - Manekin.PROMIEN_POSTACI


func _plaski_material(kolor: Color) -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = kolor
	# Kamera 2D przecina ściany, więc musi być widać też ich wewnętrzną stronę.
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return material
