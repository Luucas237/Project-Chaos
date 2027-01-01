class_name Dzielnica
extends Marker3D
## Prostokątny obszar miasta. Misje sprawdzają, czy gracz w nim jest,
## a wejście do dzielnicy z "odradza" ustawia tam nowy punkt odrodzenia.

@export var nazwa: String = ""
@export var rozmiar: Vector2 = Vector2(10.0, 10.0)
@export var odradza: bool = true
## Miejsce odrodzenia względem środka obszaru.
@export var odrodzenie: Vector3 = Vector3.ZERO
@export var obrot_odrodzenia: float = -90.0


func _ready() -> void:
	add_to_group("dzielnica")


func zawiera(punkt: Vector3) -> bool:
	var lokalny: Vector3 = to_local(punkt)
	return absf(lokalny.x) <= rozmiar.x * 0.5 and absf(lokalny.z) <= rozmiar.y * 0.5 and punkt.y > -1.0


func punkt_odrodzenia(numer: int) -> Transform3D:
	var baza: Basis = Basis(Vector3.UP, deg_to_rad(obrot_odrodzenia))
	return Transform3D(baza, global_position + odrodzenie + baza.x * float(numer) * 1.2)
