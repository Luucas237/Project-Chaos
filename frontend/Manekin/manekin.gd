class_name Manekin
extends CharacterBody3D
## Postać, która przełącza się między widokiem 3D (zza pleców) a 2D (z boku).
## W 2D ruch jest zablokowany do płaszczyzny X/Y na głębokości, na której stała postać.

## Wysyłany na początku zmiany. "glebokosc" to pozycja Z płaszczyzny 2D.
signal wymiar_zmieniony(tryb_2d: bool, glebokosc: float)

const CZULOSC_MYSZY: float = 0.005
const PROMIEN_POSTACI: float = 0.3

@export var predkosc: float = 5.0
@export var sila_skoku: float = 5.0
@export var czas_zmiany: float = 0.7

@export_group("Kamera")
@export var fov_3d: float = 70.0
## Ile metrów świata widać w pionie w trybie 2D.
@export var wysokosc_kadru_2d: float = 9.0

var tryb_2d: bool = false

# 0.0 = pełne 3D, 1.0 = pełne 2D
var _przejscie: float = 0.0
var _tween: Tween
var _kierunek_2d: float = 1.0
var _faza_kroku: float = 0.0

@onready var _wizual: Node3D = $Wizual
@onready var _pivot: Node3D = $CameraPivot
@onready var _ramie_kamery: SpringArm3D = $CameraPivot/SpringArm3D
@onready var _kamera: Camera3D = $Kamera
@onready var _reka_l: Node3D = $Wizual/RekaL
@onready var _reka_p: Node3D = $Wizual/RekaP
@onready var _lokiec_l: Node3D = $Wizual/RekaL/Lokiec
@onready var _lokiec_p: Node3D = $Wizual/RekaP/Lokiec
@onready var _noga_l: Node3D = $Wizual/NogaL
@onready var _noga_p: Node3D = $Wizual/NogaP
@onready var _kolano_l: Node3D = $Wizual/NogaL/Kolano
@onready var _kolano_p: Node3D = $Wizual/NogaP/Kolano


func _ready() -> void:
	_ramie_kamery.add_excluded_object(get_rid())
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("zmien_wymiar"):
		ustaw_tryb_2d(not tryb_2d)
	elif event.is_action_pressed("ui_cancel"):
		var zlapana: bool = Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if zlapana else Input.MOUSE_MODE_CAPTURED
	elif event is InputEventMouseMotion and not tryb_2d:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			return
		var ruch: InputEventMouseMotion = event
		rotate_y(-ruch.relative.x * CZULOSC_MYSZY)
		_pivot.rotation.x = clampf(
			_pivot.rotation.x - ruch.relative.y * CZULOSC_MYSZY, deg_to_rad(-70.0), deg_to_rad(20.0))


## Przełącza tryb. Można wołać z zewnątrz, np. żeby w multiplayerze
## jeden gracz dostał rolę 2D, a drugi 3D.
func ustaw_tryb_2d(wlacz: bool) -> void:
	if wlacz == tryb_2d or w_trakcie_zmiany():
		return
	tryb_2d = wlacz
	velocity.x = 0.0
	velocity.z = 0.0
	axis_lock_linear_z = wlacz
	wymiar_zmieniony.emit(tryb_2d, global_position.z)

	_tween = create_tween()
	_tween.tween_property(self, "_przejscie", 1.0 if wlacz else 0.0, czas_zmiany) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func w_trakcie_zmiany() -> bool:
	return _tween != null and _tween.is_running()


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity += get_gravity() * delta

	var kierunek: Vector3 = Vector3.ZERO
	if not w_trakcie_zmiany():
		if Input.is_action_just_pressed("jump") and is_on_floor():
			velocity.y = sila_skoku
		if tryb_2d:
			kierunek.x = Input.get_axis("move_left", "move_right")
		else:
			var wejscie: Vector2 = Input.get_vector(
				"move_left", "move_right", "move_forward", "move_backward")
			kierunek = global_basis * Vector3(wejscie.x, 0.0, wejscie.y)

	velocity.x = kierunek.x * predkosc
	velocity.z = kierunek.z * predkosc
	move_and_slide()

	_obroc_wizual(kierunek, delta)
	_animuj_chod(delta)


func _process(_delta: float) -> void:
	_ustaw_kamere()


func _obroc_wizual(kierunek: Vector3, delta: float) -> void:
	var cel: float = _wizual.global_rotation.y
	if tryb_2d:
		if not is_zero_approx(kierunek.x):
			_kierunek_2d = signf(kierunek.x)
		cel = -PI / 2.0 * _kierunek_2d
	elif kierunek.length_squared() > 0.01:
		cel = atan2(-kierunek.x, -kierunek.z)
	_wizual.global_rotation.y = lerp_angle(_wizual.global_rotation.y, cel, 1.0 - exp(-14.0 * delta))


func _animuj_chod(delta: float) -> void:
	var szybkosc: float = Vector2(velocity.x, velocity.z).length() / predkosc
	_faza_kroku += delta * 10.0 * szybkosc
	var wymach: float = sin(_faza_kroku) * 0.65 * szybkosc
	var noga_l: float = wymach
	var noga_p: float = -wymach
	var kolano_l: float = -maxf(0.0, cos(_faza_kroku)) * 0.9 * szybkosc
	var kolano_p: float = -maxf(0.0, -cos(_faza_kroku)) * 0.9 * szybkosc
	if not is_on_floor():
		noga_l = 0.7
		noga_p = -0.2
		kolano_l = -1.0
		kolano_p = -0.5

	var waga: float = 1.0 - exp(-18.0 * delta)
	_noga_l.rotation.x = lerpf(_noga_l.rotation.x, noga_l, waga)
	_noga_p.rotation.x = lerpf(_noga_p.rotation.x, noga_p, waga)
	_kolano_l.rotation.x = lerpf(_kolano_l.rotation.x, kolano_l, waga)
	_kolano_p.rotation.x = lerpf(_kolano_p.rotation.x, kolano_p, waga)
	_reka_l.rotation.x = lerpf(_reka_l.rotation.x, -noga_l * 0.8, waga)
	_reka_p.rotation.x = lerpf(_reka_p.rotation.x, -noga_p * 0.8, waga)
	_lokiec_l.rotation.x = lerpf(_lokiec_l.rotation.x, 0.15 + 0.5 * szybkosc, waga)
	_lokiec_p.rotation.x = lerpf(_lokiec_p.rotation.x, 0.15 + 0.5 * szybkosc, waga)


# Efekt "dolly zoom": kamera odjeżdża i jednocześnie zwęża kąt widzenia, więc
# perspektywa płynnie się spłaszcza, a na końcu włącza się rzut ortogonalny.
func _ustaw_kamere() -> void:
	var t: float = _przejscie
	var odleglosc_3d: float = maxf(_ramie_kamery.get_hit_length(), 0.5)
	var kadr_3d: float = 2.0 * odleglosc_3d * tan(deg_to_rad(fov_3d) / 2.0)
	var kadr: float = lerpf(kadr_3d, wysokosc_kadru_2d, t)
	var fov: float = lerpf(fov_3d, 4.0, t)
	var odleglosc: float = kadr / (2.0 * tan(deg_to_rad(fov) / 2.0))

	var obrot_3d: Quaternion = _pivot.global_basis.get_rotation_quaternion()
	var obrot: Quaternion = obrot_3d.slerp(Quaternion.IDENTITY, t)
	var punkt: Vector3 = _pivot.global_position + Vector3.UP * 1.2 * t
	_kamera.global_transform = Transform3D(Basis(obrot), punkt + obrot * Vector3(0.0, 0.0, odleglosc))

	# W 2D kamera "przekrawa" świat tuż przed postacią, żeby nic jej nie zasłaniało.
	_kamera.near = lerpf(0.05, odleglosc - PROMIEN_POSTACI - 0.3, t * t * t)
	if t >= 1.0:
		_kamera.projection = Camera3D.PROJECTION_ORTHOGONAL
		_kamera.size = wysokosc_kadru_2d
	else:
		_kamera.projection = Camera3D.PROJECTION_PERSPECTIVE
		_kamera.fov = fov
