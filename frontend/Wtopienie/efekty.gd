class_name Efekty
## Wspólne efekty: komiksowe napisy, rozbryzg tuszu, zatrzymanie obrazu i materiały.

const TUSZ: Shader = preload("res://frontend/Wtopienie/tusz.gdshader")
const KONTUR: Shader = preload("res://frontend/Wtopienie/kontur.gdshader")

static var _numer_czasu: int = 0


static func napis(swiat: Node, pozycja: Vector3, tekst: String, kolor: Color) -> void:
	var etykieta: Label3D = Label3D.new()
	etykieta.text = tekst
	etykieta.modulate = kolor
	etykieta.outline_modulate = Color("120e1c")
	etykieta.font_size = 96
	etykieta.outline_size = 28
	etykieta.pixel_size = 0.006
	etykieta.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	etykieta.no_depth_test = true
	swiat.add_child(etykieta)
	etykieta.global_position = pozycja
	etykieta.scale = Vector3.ONE * 0.3
	var tween: Tween = etykieta.create_tween()
	tween.tween_property(etykieta, "scale", Vector3.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(etykieta, "position:y", etykieta.position.y + 0.7, 0.8)
	tween.tween_property(etykieta, "modulate:a", 0.0, 0.2)
	tween.tween_callback(etykieta.queue_free)


static func rozbryzg(swiat: Node, pozycja: Vector3, kierunek: Vector3, ile: int, kolor: Color = Color("1b1430")) -> void:
	var czastki: CPUParticles3D = CPUParticles3D.new()
	var kropla: SphereMesh = SphereMesh.new()
	kropla.radius = 0.07
	kropla.height = 0.14
	kropla.radial_segments = 8
	kropla.rings = 4
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = kolor
	kropla.material = material
	czastki.mesh = kropla
	czastki.amount = ile
	czastki.one_shot = true
	czastki.explosiveness = 1.0
	czastki.lifetime = 0.7
	czastki.direction = kierunek
	czastki.spread = 65.0
	czastki.initial_velocity_min = 2.0
	czastki.initial_velocity_max = 6.0
	czastki.scale_amount_min = 0.4
	czastki.scale_amount_max = 1.6
	czastki.emitting = false
	swiat.add_child(czastki)
	czastki.global_position = pozycja
	czastki.emitting = true
	swiat.get_tree().create_timer(1.5).timeout.connect(czastki.queue_free)


## Zwalnia grę na "sekundy" prawdziwego czasu. Nowsze wywołanie zastępuje starsze.
## W sieci nic nie robi, bo zatrzymałoby świat tylko u jednego gracza.
static func zwolnij(drzewo: SceneTree, skala: float, sekundy: float) -> void:
	if not drzewo.get_multiplayer().get_peers().is_empty():
		return
	_numer_czasu += 1
	var numer: int = _numer_czasu
	Engine.time_scale = skala
	await drzewo.create_timer(sekundy, true, false, true).timeout
	if numer == _numer_czasu:
		Engine.time_scale = 1.0


static func przywroc_czas() -> void:
	_numer_czasu += 1
	Engine.time_scale = 1.0


## Nadaje siatkom pod węzłem materiał tuszu z konturem. Zwraca materiały do sterowania.
static func pomaluj(korzen: Node) -> Array[ShaderMaterial]:
	var wynik: Array[ShaderMaterial] = []
	var wg_koloru: Dictionary = {}
	var kontur: ShaderMaterial = ShaderMaterial.new()
	kontur.shader = KONTUR
	for wezel: Node in korzen.find_children("*", "MeshInstance3D", true, false):
		var siatka: MeshInstance3D = wezel
		var kolor: Color = Color("8890a8")
		var stary: BaseMaterial3D = siatka.get_active_material(0) as BaseMaterial3D
		if stary != null:
			kolor = stary.albedo_color
		if not wg_koloru.has(kolor):
			var nowy: ShaderMaterial = ShaderMaterial.new()
			nowy.shader = TUSZ
			nowy.set_shader_parameter("kolor", kolor)
			nowy.next_pass = kontur
			wg_koloru[kolor] = nowy
			wynik.append(nowy)
		siatka.material_override = wg_koloru[kolor]
	return wynik
