extends Control

const PORT := 27840
const MAX_PLAYERS := 10

var status_label: Label
var address_input: LineEdit
var menu: VBoxContainer
var arena: Control
var player_marker: ColorRect
var in_game := false

func _ready() -> void:
	_build_menu()
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)

func _build_menu() -> void:
	var bg := ColorRect.new()
	bg.color = Color("#18212b")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	menu = VBoxContainer.new()
	menu.set_anchors_preset(Control.PRESET_CENTER)
	menu.position = Vector2(-190, -175)
	menu.size = Vector2(380, 350)
	menu.add_theme_constant_override("separation", 14)
	add_child(menu)

	var title := Label.new()
	title.text = "MECHACAM MOBILE"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 32)
	menu.add_child(title)

	var subtitle := Label.new()
	subtitle.text = "Pinte • Esconda • Não seja encontrado"
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	menu.add_child(subtitle)

	var host_button := Button.new()
	host_button.text = "CRIAR PARTIDA (HOST)"
	host_button.custom_minimum_size.y = 52
	host_button.pressed.connect(create_room)
	menu.add_child(host_button)

	address_input = LineEdit.new()
	address_input.placeholder_text = "IP do host (ex.: 192.168.1.10)"
	address_input.text = "127.0.0.1"
	menu.add_child(address_input)

	var join_button := Button.new()
	join_button.text = "ENTRAR NA PARTIDA"
	join_button.custom_minimum_size.y = 52
	join_button.pressed.connect(join_room)
	menu.add_child(join_button)

	status_label = Label.new()
	status_label.text = "Até 10 jogadores • LAN experimental"
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	menu.add_child(status_label)

func create_room() -> void:
	var peer := ENetMultiplayerPeer.new()
	var error := peer.create_server(PORT, MAX_PLAYERS - 1)
	if error != OK:
		_set_status("Não foi possível criar a sala: " + error_string(error))
		return
	multiplayer.multiplayer_peer = peer
	_set_status("Sala criada! Descubra o IP Wi-Fi deste celular. Porta: " + str(PORT))
	_enter_arena()

func join_room() -> void:
	var host_address := address_input.text.strip_edges()
	if host_address.is_empty():
		_set_status("Digite o IP do celular host.")
		return
	var peer := ENetMultiplayerPeer.new()
	var error := peer.create_client(host_address, PORT)
	if error != OK:
		_set_status("Não foi possível conectar: " + error_string(error))
		return
	multiplayer.multiplayer_peer = peer
	_set_status("Conectando a " + host_address + "...")

func _on_connected() -> void:
	_set_status("Conectado! Entrando na arena...")
	_enter_arena()

func _on_connection_failed() -> void:
	_set_status("Falha na conexão. Confira o Wi-Fi, IP e porta.")
	multiplayer.multiplayer_peer = null

func _on_server_disconnected() -> void:
	_set_status("O host encerrou a partida.")
	multiplayer.multiplayer_peer = null
	_return_to_menu()

func _on_peer_connected(id: int) -> void:
	_set_status("Jogador conectado: " + str(id))

func _on_peer_disconnected(id: int) -> void:
	_set_status("Jogador saiu: " + str(id))

func _set_status(message: String) -> void:
	if is_instance_valid(status_label):
		status_label.text = message

func _enter_arena() -> void:
	if in_game:
		return
	in_game = true
	menu.hide()
	arena = Control.new()
	arena.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(arena)

	var floor := ColorRect.new()
	floor.color = Color("#6b8b62")
	floor.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	arena.add_child(floor)

	var heading := Label.new()
	heading.text = "ARENA DE TESTE — CAMUFLAGEM EM DESENVOLVIMENTO"
	heading.position = Vector2(20, 16)
	heading.add_theme_font_size_override("font_size", 20)
	arena.add_child(heading)

	player_marker = ColorRect.new()
	player_marker.color = Color("#e75b3c")
	player_marker.size = Vector2(38, 38)
	player_marker.position = get_viewport_rect().size / 2.0
	arena.add_child(player_marker)

	var hint := Label.new()
	hint.text = "Use os botões para se mover. Próxima etapa: personagens, tinta e caçador."
	hint.position = Vector2(20, 52)
	arena.add_child(hint)

	var controls := HBoxContainer.new()
	controls.position = Vector2(20, get_viewport_rect().size.y - 90)
	controls.add_theme_constant_override("separation", 10)
	arena.add_child(controls)
	for direction in ["←", "↑", "↓", "→"]:
		var button := Button.new()
		button.text = direction
		button.custom_minimum_size = Vector2(64, 58)
		button.pressed.connect(_move_player.bind(direction))
		controls.add_child(button)

	var leave := Button.new()
	leave.text = "SAIR DA SALA"
	leave.position = Vector2(get_viewport_rect().size.x - 170, 20)
	leave.custom_minimum_size = Vector2(150, 48)
	leave.pressed.connect(_leave_room)
	arena.add_child(leave)

func _move_player(direction: String) -> void:
	if not is_instance_valid(player_marker):
		return
	var delta := Vector2.ZERO
	match direction:
		"←": delta.x = -1
		"→": delta.x = 1
		"↑": delta.y = -1
		"↓": delta.y = 1
	player_marker.position += delta * 46.8
	var bounds := get_viewport_rect().size - player_marker.size
	player_marker.position = player_marker.position.clamp(Vector2.ZERO, bounds)

func _leave_room() -> void:
	multiplayer.multiplayer_peer = null
	_return_to_menu()

func _return_to_menu() -> void:
	in_game = false
	if is_instance_valid(arena):
		arena.queue_free()
	menu.show()
