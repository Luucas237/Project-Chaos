extends Control
## Menu gry LAN: załóż grę, wybierz ją z listy albo wpisz IP hosta.

@onready var _lista: VBoxContainer = %Lista
@onready var _ip: LineEdit = %IP
@onready var _status: Label = %Status


func _ready() -> void:
	theme = Motyw.motyw()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	%Hostuj.pressed.connect(_na_hostuj)
	%Dolacz.pressed.connect(_na_dolacz)
	%Wroc.pressed.connect(_na_wroc)
	_ip.text_submitted.connect(_polacz)
	%Nick.text = Ustawienia.nick()
	%Nick.text_changed.connect(func(tekst: String) -> void: Ustawienia.ustaw("nick", tekst))
	NetworkManager.blad.connect(_pokaz)
	NetworkManager.lista_gier_zmieniona.connect(_odswiez)
	NetworkManager.szukaj_gier(true)
	if not NetworkManager.ostatni_komunikat.is_empty():
		_pokaz(NetworkManager.ostatni_komunikat)
		NetworkManager.ostatni_komunikat = ""
	_odswiez()


func _exit_tree() -> void:
	NetworkManager.szukaj_gier(false)


func _odswiez() -> void:
	for wezel: Node in _lista.get_children():
		wezel.queue_free()
	if NetworkManager.gry.is_empty():
		var pusto: Label = Label.new()
		pusto.text = "Szukam gier w sieci..."
		_lista.add_child(pusto)
		return
	for id: String in NetworkManager.gry:
		var gra: Dictionary = NetworkManager.gry[id]
		var ip: String = gra["ip"]
		var graczy: int = gra["graczy"]
		var przycisk: Button = Button.new()
		var host: String = gra["nick"]
		przycisk.text = "%s   (%d/%d)   %s" % [host if host != "" else "Gra bez nazwy", graczy, NetworkManager.MAKS_GRACZY, ip]
		przycisk.disabled = graczy >= NetworkManager.MAKS_GRACZY
		przycisk.pressed.connect(_polacz.bind(ip))
		_lista.add_child(przycisk)


func _polacz(ip: String) -> void:
	_pokaz("Łączę z %s..." % ip)
	NetworkManager.dolacz(ip.strip_edges())


func _pokaz(tekst: String) -> void:
	_status.text = tekst


func _na_hostuj() -> void:
	Przejscie.wykonaj(get_tree(), NetworkManager.hostuj)


func _na_dolacz() -> void:
	_polacz(_ip.text)


func _na_wroc() -> void:
	Przejscie.wykonaj(get_tree(), NetworkManager.wroc_do_menu)
