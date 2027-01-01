extends Control
## Ekran startowy: tytuł wjeżdża z rozbryzgiem, a potem kolejno pojawiają się przyciski.

const SINGLEPLAYER_SCENE = "res://frontend/Wtopienie/Ulica.tscn"
const MULTIPLAYER_MENU_SCENE = "res://backend/MainMenu/multiplayer_menu.tscn"

@onready var _przyciski: VBoxContainer = $VBoxContainer
@onready var _tytul: Control = $Tytul
@onready var _chaos: Label = $Tytul/Chaos
@onready var _roz: Label = $Tytul/ChaosRoz
@onready var _blekit: Label = $Tytul/ChaosBlekit
@onready var _nick: Label = $Nick

var _czas: float = 0.0
var _wejscie: Tween


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	theme = Motyw.motyw()
	var czcionka: FontVariation = Motyw.gruba_czcionka()
	for napis: Label in [$Tytul/Project, _roz, _blekit, _chaos] as Array[Label]:
		napis.add_theme_font_override("font", czcionka)
	for wezel: Node in _przyciski.get_children():
		var przycisk: Button = wezel
		przycisk.add_theme_font_override("font", czcionka)
		przycisk.mouse_entered.connect(przycisk.grab_focus)
		przycisk.focus_entered.connect(_wysun.bind(przycisk, 22.0))
		przycisk.focus_exited.connect(_wysun.bind(przycisk, 0.0))
	Ustawienia.zmieniono.connect(_na_zmiane_ustawien)
	$OptionsMenu.visibility_changed.connect(_na_zamkniecie_opcji)
	_na_zmiane_ustawien("nick")
	_zagraj_wejscie.call_deferred()


func _process(delta: float) -> void:
	_czas += delta
	# Kolorowe cienie tytułu co jakiś czas się rozjeżdżają, jakby wymiary się mieszały.
	var drgniecie: float = 14.0 if fmod(_czas, 3.7) < 0.16 else 0.0
	var skok: float = (randf() - 0.5) * drgniecie
	_roz.position = _chaos.position + Vector2(-5.0 - skok, 3.0)
	_blekit.position = _chaos.position + Vector2(5.0 + skok, -2.0)


func _input(event: InputEvent) -> void:
	# Dowolny klawisz lub klik pomija animację wejścia.
	if _wejscie != null and _wejscie.is_running() and event.is_pressed() \
			and (event is InputEventKey or event is InputEventMouseButton):
		_wejscie.custom_step(10.0)
		get_viewport().set_input_as_handled()


func _zagraj_wejscie() -> void:
	_tytul.pivot_offset = _tytul.size * 0.5
	_tytul.scale = Vector2.ONE * 2.2
	_tytul.modulate.a = 0.0
	_wejscie = create_tween()
	_wejscie.tween_interval(0.25)
	_wejscie.tween_property(_tytul, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_wejscie.parallel().tween_property(_tytul, "modulate:a", 1.0, 0.15)
	for wezel: Node in _przyciski.get_children():
		var przycisk: Button = wezel
		przycisk.modulate.a = 0.0
		_wejscie.tween_property(przycisk, "modulate:a", 1.0, 0.14)
	_wejscie.tween_callback(_przyciski.get_child(0).grab_focus)


# Przyciski leżą w kontenerze, więc zamiast pozycji wysuwa się ich margines.
func _wysun(przycisk: Button, ile: float) -> void:
	var tween: Tween = przycisk.create_tween()
	tween.tween_property(przycisk, "custom_minimum_size:x", 300.0 + ile, 0.12)


func _na_zmiane_ustawien(klucz: String) -> void:
	if klucz == "nick":
		var nick: String = Ustawienia.nick()
		_nick.text = "Grasz jako  " + nick if nick != "" else "Ustaw swój nick w Ustawieniach"


func _na_zamkniecie_opcji() -> void:
	if not $OptionsMenu.visible:
		$VBoxContainer/ButtonOptions.grab_focus()


func _on_button_single_pressed() -> void:
	NetworkManager.rozlacz()
	Przejscie.wykonaj(get_tree(), get_tree().change_scene_to_file.bind(SINGLEPLAYER_SCENE))


func _on_button_multi_pressed() -> void:
	Przejscie.wykonaj(get_tree(), get_tree().change_scene_to_file.bind(MULTIPLAYER_MENU_SCENE))


func _on_button_options_pressed() -> void:
	$OptionsMenu.show()


func _on_button_exit_pressed() -> void:
	get_tree().quit()
