extends Node3D

const PORT := 27840
const MAX_PLAYERS := 10
const COLORS := [Color("#e85d3f"), Color("#38a6e8"), Color("#f3c64e"), Color("#8b61c9"), Color("#54c78b"), Color("#f08fc0")]
const ROOM_SIZE := 22.0

var players: Dictionary = {}
var roles: Dictionary = {}
var local_id := 1
var is_host := false
var game_started := false
var round_time := 180.0
var menu_layer: CanvasLayer
var hud_layer: CanvasLayer
var status_label: Label
var ip_input: LineEdit
var role_label: Label
var timer_label: Label
var player_count_label: Label
var local_player: CharacterBody3D
var camera_pivot: Node3D
var camera: Camera3D
var joystick_vector := Vector2.ZERO
var camera_drag := false
var camera_yaw := 0.0
var camera_pitch := -0.22
var selected_color := 0
var last_sync := 0.0
var caught_count := 0

func _ready() -> void:
	_build_menu()
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)
	DisplayServer.window_set_title("MechaCam-Mobile")

func _process(delta: float) -> void:
	if game_started:
		if is_host:
			round_time = maxf(0.0, round_time - delta)
			if round_time <= 0.0:
				_end_round.rpc("Tempo esgotado! Os camaleões venceram.")
		if is_instance_valid(timer_label):
			timer_label.text = _format_time(round_time)
		_update_player(delta)
		_update_camera()
		_sync_local_player(delta)

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and event.position.x > get_viewport().get_visible_rect().size.x * 0.38:
			camera_drag = true
		elif not event.pressed:
			camera_drag = false
	elif event is InputEventScreenDrag and camera_drag:
		camera_yaw -= event.relative.x * 0.006
		camera_pitch = clampf(camera_pitch - event.relative.y * 0.004, -0.8, 0.35)
	elif event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		camera_yaw -= event.relative.x * 0.006
		camera_pitch = clampf(camera_pitch - event.relative.y * 0.004, -0.8, 0.35)

func _build_menu() -> void:
	menu_layer = CanvasLayer.new()
	add_child(menu_layer)
	var bg := ColorRect.new()
	bg.color = Color("#101b25")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	menu_layer.add_child(bg)
	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.position = Vector2(-210, -205)
	panel.size = Vector2(420, 410)
	menu_layer.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	panel.add_child(box)
	var title := Label.new()
	title.text = "MECHACAM"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 38)
	box.add_child(title)
	var sub := Label.new()
	sub.text = "PINTE • ESCONDA • SOBREVIVA"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(sub)
	var host_button := Button.new()
	host_button.text = "CRIAR PARTIDA (HOST)"
	host_button.custom_minimum_size.y = 54
	host_button.pressed.connect(create_room)
	box.add_child(host_button)
	ip_input = LineEdit.new()
	ip_input.placeholder_text = "IP do host (ex.: 192.168.1.5)"
	ip_input.text = "127.0.0.1"
	box.add_child(ip_input)
	var join_button := Button.new()
	join_button.text = "ENTRAR NA PARTIDA"
	join_button.custom_minimum_size.y = 54
	join_button.pressed.connect(join_room)
	box.add_child(join_button)
	status_label = Label.new()
	status_label.text = "Até 10 jogadores • LAN"
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(status_label)
	var note := Label.new()
	note.text = "Para jogar pela LAN, usem o mesmo Wi-Fi ou hotspot."
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(note)

func create_room() -> void:
	var peer := ENetMultiplayerPeer.new()
	var error := peer.create_server(PORT, MAX_PLAYERS - 1)
	if error != OK:
		_set_status("Erro ao criar sala: " + error_string(error))
		return
	multiplayer.multiplayer_peer = peer
	is_host = true
	local_id = 1
	_set_status("Sala criada! Compartilhe o IP local deste celular.")
	_start_world()
	_add_player(1, false)
	_show_hud()
	_set_status("Sala criada! Aguardando outro jogador para sortear os papéis.")

func join_room() -> void:
	var address := ip_input.text.strip_edges()
	if address.is_empty():
		_set_status("Digite o IP do celular que criou a sala.")
		return
	var peer := ENetMultiplayerPeer.new()
	var error := peer.create_client(address, PORT)
	if error != OK:
		_set_status("Erro ao conectar: " + error_string(error))
		return
	multiplayer.multiplayer_peer = peer
	is_host = false
	_set_status("Conectando...")

func _on_connected() -> void:
	local_id = multiplayer.get_unique_id()
	_start_world()
	_show_hud()
	request_roster.rpc_id(1)

func _on_connection_failed() -> void:
	_set_status("Conexão falhou. Verifique IP e Wi-Fi.")
	multiplayer.multiplayer_peer = null

func _on_server_disconnected() -> void:
	_leave_to_menu("O host encerrou a partida.")

func _on_peer_connected(id: int) -> void:
	if not is_host or players.size() >= MAX_PLAYERS:
		return
	for existing_id in players.keys():
		spawn_player.rpc_id(id, int(existing_id), bool(roles[existing_id]))
	_add_player(id, false)
	spawn_player.rpc(id, false)
	_assign_roles()
	_set_status("Jogador conectado! Papéis sorteados. (" + str(players.size()) + "/" + str(MAX_PLAYERS) + ")")

func _on_peer_disconnected(id: int) -> void:
	if players.has(id):
		players[id].queue_free()
		players.erase(id)
		roles.erase(id)
	_update_count()
	if is_host and game_started:
		_assign_roles()

func _assign_roles() -> void:
	if not is_host or players.size() < 2:
		return
	var ids: Array = players.keys()
	ids.shuffle()
	_sync_roles.rpc(int(ids[0]))

@rpc("authority", "call_local", "reliable")
func _sync_roles(seeker_id: int) -> void:
	for id in players.keys():
		var is_seeker := int(id) == seeker_id
		roles[id] = is_seeker
		var actor := players[id] as CharacterBody3D
		actor.set_meta("seeker", is_seeker)
		var tag := actor.get_node_or_null("RoleTag") as Label3D
		if tag:
			tag.text = ("CAÇADOR " if is_seeker else "CAMUFLADO ") + str(id)
			tag.modulate = Color("#ffcf63") if is_seeker else Color.WHITE
	_update_role_text()

@rpc("any_peer", "reliable")
func request_roster() -> void:
	if not multiplayer.is_server():
		return
	var requester := multiplayer.get_remote_sender_id()
	for id in players.keys():
		spawn_player.rpc_id(requester, int(id), bool(roles[id]))

@rpc("authority", "reliable")
func spawn_player(id: int, is_seeker: bool) -> void:
	_add_player(id, is_seeker)

func _start_world() -> void:
	menu_layer.hide()
	_build_arena()
	game_started = true
	round_time = 180.0

func _build_arena() -> void:
	var environment := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#b9d4e8")
	env.ambient_light_energy = 0.8
	environment.environment = env
	add_child(environment)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, -28, 0)
	sun.light_energy = 1.25
	add_child(sun)
	_make_box("Ground", Vector3(0, -0.35, 0), Vector3(ROOM_SIZE, 0.6, ROOM_SIZE), Color("#71935d"))
	_make_box("BackWall", Vector3(0, 2.0, -ROOM_SIZE / 2), Vector3(ROOM_SIZE, 4, 0.35), Color("#e7d6b5"))
	_make_box("LeftWall", Vector3(-ROOM_SIZE / 2, 2.0, 0), Vector3(0.35, 4, ROOM_SIZE), Color("#e7d6b5"))
	_make_box("RightWall", Vector3(ROOM_SIZE / 2, 2.0, 0), Vector3(0.35, 4, ROOM_SIZE), Color("#e7d6b5"))
	_make_box("BackAccent", Vector3(0, 3.0, -10.7), Vector3(8, 1.5, 0.15), Color("#d58c59"))
	_make_box("BlueCrate", Vector3(-5, 0.65, -3), Vector3(2, 1.3, 2), Color("#3e91b7"))
	_make_box("YellowCrate", Vector3(4, 0.65, -5), Vector3(2, 1.3, 2), Color("#d9b54b"))
	_make_box("PinkPillar", Vector3(7, 1.4, 3), Vector3(1.3, 2.8, 1.3), Color("#c77d91"))
	_make_box("GreenHedge", Vector3(-7, 0.9, 5), Vector3(3.5, 1.8, 2), Color("#477e4d"))
	_make_box("TableTop", Vector3(0, 1.15, 4), Vector3(4, 0.25, 2), Color("#986b45"))
	_make_box("TableLeg1", Vector3(-1.7, 0.5, 3.2), Vector3(0.2, 1.2, 0.2), Color("#755038"))
	_make_box("TableLeg2", Vector3(1.7, 0.5, 3.2), Vector3(0.2, 1.2, 0.2), Color("#755038"))
	var title := Label3D.new()
	title.text = "MECHACAM ARENA"
	title.position = Vector3(0, 3.7, -10.5)
	title.font_size = 48
	title.modulate = Color("#283746")
	add_child(title)

func _make_box(node_name: String, pos: Vector3, size: Vector3, color: Color) -> void:
	var body := StaticBody3D.new()
	body.name = node_name
	body.position = pos
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh.mesh = box
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mesh.material_override = mat
	body.add_child(mesh)
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	body.add_child(collision)
	add_child(body)

func _add_player(id: int, seeker: bool) -> void:
	if players.has(id):
		return
	var actor := CharacterBody3D.new()
	actor.name = "Player_" + str(id)
	actor.position = Vector3(float((id % 4) * 2 - 3), 0.15, float((id / 4) * 2 - 2))
	actor.set_meta("peer_id", id)
	actor.set_meta("seeker", seeker)
	var capsule := MeshInstance3D.new()
	var capsule_mesh := CapsuleMesh.new()
	capsule_mesh.radius = 0.42
	capsule_mesh.height = 1.35
	capsule.mesh = capsule_mesh
	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = COLORS[(id - 1) % COLORS.size()]
	body_mat.roughness = 0.82
	capsule.material_override = body_mat
	actor.add_child(capsule)
	var head := MeshInstance3D.new()
	var head_mesh := SphereMesh.new()
	head_mesh.radius = 0.34
	head_mesh.height = 0.65
	head.mesh = head_mesh
	head.position = Vector3(0, 0.72, -0.03)
	head.material_override = body_mat
	actor.add_child(head)
	for eye_x in [-0.13, 0.13]:
		var eye := MeshInstance3D.new()
		var eye_mesh := SphereMesh.new()
		eye_mesh.radius = 0.065
		eye.mesh = eye_mesh
		eye.position = Vector3(eye_x, 0.78, -0.31)
		var eye_mat := StandardMaterial3D.new()
		eye_mat.albedo_color = Color.WHITE
		eye.material_override = eye_mat
		actor.add_child(eye)
	var tail := MeshInstance3D.new()
	var tail_mesh := TorusMesh.new()
	tail_mesh.inner_radius = 0.09
	tail_mesh.outer_radius = 0.19
	tail.mesh = tail_mesh
	tail.position = Vector3(0, -0.05, 0.48)
	tail.rotation.x = 1.1
	tail.material_override = body_mat
	actor.add_child(tail)
	var collision := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.38
	shape.height = 1.4
	collision.shape = shape
	actor.add_child(collision)
	var name_tag := Label3D.new()
	name_tag.name = "RoleTag"
	name_tag.text = ("CAÇADOR " if seeker else "CAMUFLADO ") + str(id)
	name_tag.position = Vector3(0, 1.35, 0)
	name_tag.font_size = 28
	name_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	name_tag.modulate = Color("#ffcf63") if seeker else Color.WHITE
	actor.add_child(name_tag)
	add_child(actor)
	players[id] = actor
	roles[id] = seeker
	if id == local_id:
		local_player = actor
		_setup_camera()
	_update_count()
	_update_role_text()

func _setup_camera() -> void:
	camera_pivot = Node3D.new()
	camera_pivot.position = Vector3(0, 1.0, 0)
	local_player.add_child(camera_pivot)
	camera = Camera3D.new()
	camera.position = Vector3(0, 3.4, 6.5)
	camera.rotation_degrees.x = -18
	camera.current = true
	camera_pivot.add_child(camera)

func _update_player(_delta: float) -> void:
	if not is_instance_valid(local_player):
		return
	var input_vector := joystick_vector
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		input_vector.x -= 1
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		input_vector.x += 1
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		input_vector.y -= 1
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		input_vector.y += 1
	if input_vector.length() > 1.0:
		input_vector = input_vector.normalized()
	var forward := Vector3(sin(camera_yaw), 0, cos(camera_yaw))
	var right := Vector3(forward.z, 0, -forward.x)
	var direction := right * input_vector.x - forward * input_vector.y
	local_player.velocity.x = direction.x * 4.6
	local_player.velocity.z = direction.z * 4.6
	local_player.velocity.y = 0
	local_player.move_and_slide()
	if direction.length() > 0.1:
		local_player.rotation.y = atan2(direction.x, direction.z)

func _update_camera() -> void:
	if is_instance_valid(camera_pivot):
		camera_pivot.rotation.y = camera_yaw
		camera_pivot.rotation.x = camera_pitch

func _sync_local_player(delta: float) -> void:
	last_sync += delta
	if last_sync < 0.08 or not is_instance_valid(local_player):
		return
	last_sync = 0.0
	var p: Vector3 = local_player.global_position
	if is_host:
		relay_player_state.rpc(1, p, local_player.rotation.y, selected_color)
	else:
		submit_player_state.rpc_id(1, p, local_player.rotation.y, selected_color)

@rpc("any_peer", "unreliable")
func submit_player_state(pos: Vector3, yaw: float, color_index: int) -> void:
	if not is_host:
		return
	var sender := multiplayer.get_remote_sender_id()
	if not players.has(sender):
		return
	players[sender].global_position = pos
	players[sender].rotation.y = yaw
	relay_player_state.rpc(sender, pos, yaw, color_index)

@rpc("authority", "call_remote", "unreliable")
func relay_player_state(id: int, pos: Vector3, yaw: float, _color_index: int) -> void:
	if id == local_id or not players.has(id):
		return
	players[id].global_position = pos
	players[id].rotation.y = yaw

func _show_hud() -> void:
	hud_layer = CanvasLayer.new()
	add_child(hud_layer)
	var top := HBoxContainer.new()
	top.position = Vector2(16, 12)
	hud_layer.add_child(top)
	role_label = Label.new()
	role_label.add_theme_font_size_override("font_size", 20)
	top.add_child(role_label)
	timer_label = Label.new()
	timer_label.add_theme_font_size_override("font_size", 20)
	top.add_child(timer_label)
	player_count_label = Label.new()
	player_count_label.add_theme_font_size_override("font_size", 20)
	top.add_child(player_count_label)
	var controls := HBoxContainer.new()
	controls.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	controls.position = Vector2(18, -88)
	controls.add_theme_constant_override("separation", 8)
	hud_layer.add_child(controls)
	for item in [["←","left"],["↑","up"],["↓","down"],["→","right"]]:
		var b := Button.new()
		b.text = item[0]
		b.custom_minimum_size = Vector2(58, 58)
		b.button_down.connect(_set_direction.bind(item[1], true))
		b.button_up.connect(_set_direction.bind(item[1], false))
		controls.add_child(b)
	var actions := VBoxContainer.new()
	actions.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	actions.position = Vector2(-170, -145)
	actions.add_theme_constant_override("separation", 6)
	hud_layer.add_child(actions)
	var paint := Button.new()
	paint.text = "PINTAR"
	paint.custom_minimum_size = Vector2(145, 48)
	paint.pressed.connect(_cycle_paint)
	actions.add_child(paint)
	var hide_button := Button.new()
	hide_button.text = "CAMUFLAGEM"
	hide_button.custom_minimum_size = Vector2(145, 48)
	hide_button.pressed.connect(_camouflage)
	actions.add_child(hide_button)
	var catch_button := Button.new()
	catch_button.text = "PEGAR"
	catch_button.custom_minimum_size = Vector2(145, 48)
	catch_button.pressed.connect(_try_catch)
	actions.add_child(catch_button)
	var leave := Button.new()
	leave.text = "SAIR"
	leave.position = Vector2(16, 48)
	leave.pressed.connect(func(): _leave_to_menu("Você saiu da partida."))
	hud_layer.add_child(leave)
	_update_role_text()
	_update_count()

func _set_direction(direction: String, pressed: bool) -> void:
	var v := joystick_vector
	match direction:
		"left": v.x = -1.0 if pressed else (0.0 if v.x < 0 else v.x)
		"right": v.x = 1.0 if pressed else (0.0 if v.x > 0 else v.x)
		"up": v.y = -1.0 if pressed else (0.0 if v.y < 0 else v.y)
		"down": v.y = 1.0 if pressed else (0.0 if v.y > 0 else v.y)
	joystick_vector = v

func _cycle_paint() -> void:
	selected_color = (selected_color + 1) % COLORS.size()
	if is_instance_valid(local_player):
		_set_player_color(local_player, COLORS[selected_color])

func _camouflage() -> void:
	if not is_instance_valid(local_player):
		return
	var best_color: Color = COLORS[selected_color]
	var nearest := 999.0
	for prop_name in ["BlueCrate", "YellowCrate", "PinkPillar", "GreenHedge", "TableTop"]:
		var prop := get_node_or_null(prop_name) as StaticBody3D
		if prop:
			var d := local_player.global_position.distance_to(prop.global_position)
			if d < nearest:
				nearest = d
				var mesh := prop.get_child(0) as MeshInstance3D
				best_color = (mesh.material_override as StandardMaterial3D).albedo_color
	if nearest < 5.0:
		_set_player_color(local_player, best_color)
		selected_color = COLORS.find(best_color) if COLORS.has(best_color) else selected_color

func _set_player_color(actor: CharacterBody3D, color: Color) -> void:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	for child in actor.get_children():
		if child is MeshInstance3D:
			child.material_override = material

func _try_catch() -> void:
	if not roles.get(local_id, false):
		return
	for id in players.keys():
		if int(id) == local_id or bool(roles[id]):
			continue
		if local_player.global_position.distance_to(players[id].global_position) < 2.2:
			if is_host:
				_mark_caught.rpc(int(id))
			else:
				request_catch.rpc_id(1, int(id))

@rpc("any_peer", "reliable")
func request_catch(target_id: int) -> void:
	if not is_host or multiplayer.get_remote_sender_id() != _seeker_id():
		return
	if players.has(target_id) and players.has(_seeker_id()) and players[_seeker_id()].global_position.distance_to(players[target_id].global_position) < 2.5:
		_mark_caught.rpc(target_id)

func _seeker_id() -> int:
	for id in roles.keys():
		if roles[id]:
			return int(id)
	return 1

@rpc("authority", "call_local", "reliable")
func _mark_caught(id: int) -> void:
	if players.has(id):
		players[id].queue_free()
		players.erase(id)
		roles.erase(id)
		caught_count += 1
	_update_count()
	if players.size() <= 1:
		_end_round.rpc("O caçador venceu!")

@rpc("authority", "call_local", "reliable")
func _end_round(message: String) -> void:
	game_started = false
	if is_instance_valid(role_label):
		role_label.text = message

func _update_role_text() -> void:
	if is_instance_valid(role_label):
		role_label.text = "VOCÊ É O CAÇADOR" if roles.get(local_id, false) else "VOCÊ ESTÁ ESCONDIDO"

func _update_count() -> void:
	if is_instance_valid(player_count_label):
		player_count_label.text = "Jogadores: " + str(players.size()) + "/" + str(MAX_PLAYERS)

func _format_time(seconds: float) -> String:
	return "%02d:%02d" % [int(seconds) / 60, int(seconds) % 60]

func _set_status(message: String) -> void:
	if is_instance_valid(status_label):
		status_label.text = message

func _leave_to_menu(message: String) -> void:
	game_started = false
	multiplayer.multiplayer_peer = null
	for id in players.keys():
		if is_instance_valid(players[id]):
			players[id].queue_free()
	players.clear()
	roles.clear()
	local_player = null
	if is_instance_valid(hud_layer):
		hud_layer.queue_free()
	if is_instance_valid(menu_layer):
		menu_layer.show()
	_set_status(message)
