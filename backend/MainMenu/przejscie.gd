class_name Przejscie
extends CanvasLayer
## Zmiana sceny zalana tuszem. Użycie: Przejscie.wykonaj(get_tree(), funkcja_zmieniajaca_scene)

static var _trwa: bool = false

var _material: ShaderMaterial


static func wykonaj(drzewo: SceneTree, w_polowie: Callable) -> void:
	if _trwa:
		return
	_trwa = true
	var przejscie: Przejscie = Przejscie.new()
	drzewo.root.add_child(przejscie)
	przejscie._zagraj(w_polowie)


func _init() -> void:
	layer = 100
	var ekran: ColorRect = ColorRect.new()
	_material = ShaderMaterial.new()
	_material.shader = preload("res://backend/MainMenu/tusz_przejscie.gdshader")
	ekran.material = _material
	add_child(ekran)
	ekran.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _exit_tree() -> void:
	_trwa = false


func _zagraj(w_polowie: Callable) -> void:
	var rozmiar: Vector2 = get_viewport().get_visible_rect().size
	_material.set_shader_parameter("proporcje", rozmiar.x / rozmiar.y)
	var tween: Tween = create_tween()
	tween.tween_method(_ustaw, 0.0, 1.0, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback(w_polowie)
	tween.tween_interval(0.15)
	tween.tween_method(_ustaw, 1.0, 0.0, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_callback(queue_free)


func _ustaw(postep: float) -> void:
	_material.set_shader_parameter("postep", postep)
