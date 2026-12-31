extends Node3D
## Test scene for the phone: red is up, green down, blue left, yellow right.
## Short press of the viewer button: lens correction on/off. Hold 3 s: recentre.

var _player := Node3D.new()
var _hud := Label3D.new()
var _menu := VBoxContainer.new()
var _status := Label.new()
var _url := LineEdit.new()
var _log: FileAccess
var _log_path := ""
var _timer := 0.0
var _events := PackedStringArray()

func _ready() -> void:
	_build_world()
	_build_menu()
	add_child(_player)
	Cardboard.origin_target = _player
	Cardboard.trigger_pressed.connect(_on_trigger)
	Cardboard.trigger_held.connect(func(): Cardboard.recenter(); _event("recentre"))
	Cardboard.tracking_lost.connect(func(): _event("tracking_lost"))
	Cardboard.tracking_recovered.connect(func(): _event("tracking_recovered"))
	Cardboard.viewer_changed.connect(func(): _event("viewer_changed"))
	Cardboard.error.connect(func(message): _event("error: " + message))
	Cardboard.vr_entered.connect(func(): _menu.visible = false; _event("vr_entered"))
	Cardboard.vr_exited.connect(func(): _menu.visible = true; _event("vr_exited"))
	_open_log()

func _marker(mesh: Mesh, color: Color, at: Vector3) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = color
	node.material_override = material
	node.position = at
	add_child(node)
	return node

func _build_world() -> void:
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.03, 0.03, 0.05)
	var world := WorldEnvironment.new()
	world.environment = environment
	add_child(world)

	var sphere := SphereMesh.new()
	sphere.radius = 0.08
	sphere.height = 0.16
	for entry in [[Color.RED, Vector3(0, 0.8, -2)], [Color.GREEN, Vector3(0, -0.8, -2)],
			[Color.BLUE, Vector3(-0.8, 0, -2)], [Color.YELLOW, Vector3(0.8, 0, -2)]]:
		_marker(sphere, entry[0], entry[1])
	var near := BoxMesh.new()
	near.size = Vector3(0.05, 0.05, 0.05)
	_marker(near, Color.MAGENTA, Vector3(0, -0.15, -0.7))
	# Grid for judging straight lines through the lenses, and markers all around.
	for i in range(-8, 9):
		var vertical := BoxMesh.new()
		vertical.size = Vector3(0.008, 4.8, 0.008)
		_marker(vertical, Color(0.45, 0.45, 0.45), Vector3(i * 0.3, 0, -2.5))
		var horizontal := BoxMesh.new()
		horizontal.size = Vector3(4.8, 0.008, 0.008)
		_marker(horizontal, Color(0.45, 0.45, 0.45), Vector3(0, i * 0.3, -2.5))
	for entry in [["DERRIÈRE", Vector3(0, 0, 3)], ["GAUCHE", Vector3(-3, 0, 0)],
			["DROITE", Vector3(3, 0, 0)], ["HAUT", Vector3(0, 3, 0)], ["BAS", Vector3(0, -1.6, -0.1)]]:
		var label := Label3D.new()
		label.text = entry[0]
		label.font_size = 96
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.position = entry[1]
		add_child(label)

	_hud.font_size = 32
	_hud.pixel_size = 0.0025
	_hud.position = Vector3(0, -0.45, -1.6)
	_hud.no_depth_test = true
	add_child(_hud)

	var camera := Camera3D.new()
	add_child(camera)

func _button(text: String, action: Callable) -> void:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(0, 90)
	button.pressed.connect(action)
	_menu.add_child(button)

func _build_menu() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	_menu.set_anchors_preset(Control.PRESET_FULL_RECT)
	_menu.add_theme_constant_override("separation", 12)
	layer.add_child(_menu)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.text = "Cardboard Demo"
	_menu.add_child(_status)
	_button("Entrer en VR", func(): Cardboard.enter_vr())
	_button("Scanner le QR code du casque", func(): Cardboard.scan_viewer_qr())
	_url.placeholder_text = "ou coller ici l'adresse du casque (https://…)"
	_menu.add_child(_url)
	_button("Enregistrer cette adresse", func(): Cardboard.set_viewer_url(_url.text.strip_edges()))

func _on_trigger() -> void:
	# Test 5: compare with and without lens correction.
	if Cardboard.distortion_enabled:
		Cardboard.distortion_enabled = false
		_event("distortion off")
	else:
		Cardboard.distortion_enabled = true
		_event("distortion on")

func _open_log() -> void:
	var file_name := "cardboard_test_%d.csv" % int(Time.get_unix_time_from_system())
	for folder in [OS.get_system_dir(OS.SYSTEM_DIR_DOWNLOADS), "user://"]:
		_log_path = folder.path_join(file_name)
		_log = FileAccess.open(_log_path, FileAccess.WRITE)
		if _log:
			break
	if _log:
		_log.store_line("seconds,event,fps,failed_frames,post_cpu_usec,gyro_hz,gyro_gaps,yaw_deg,pitch_deg,roll_deg,distortion")

func _event(text: String) -> void:
	_events.append(text)
	_status.text = "Dernier évènement : %s\nJournal : %s" % [text, _log_path]

func _process(delta: float) -> void:
	_timer += delta
	if _timer < 1.0:
		return
	_timer = 0.0
	if not Cardboard.is_vr_active():
		return
	var stats: Dictionary = Cardboard.get_stats()
	var euler: Vector3 = Cardboard.get_head_orientation().get_euler() * (180.0 / PI)
	var fps := Engine.get_frames_per_second()
	_hud.text = "%d images/s   gyro %.0f Hz, trous %d\nlacet %.0f  tangage %.0f  roulis %.0f\n%s" % [
		fps, stats["gyro_rate_hz"], stats["gyro_gaps_over_40ms"], euler.y, euler.x, euler.z, stats["last_error"]]
	if _log:
		_log.store_line("%.1f,%s,%d,%d,%.0f,%.1f,%d,%.2f,%.2f,%.2f,%s" % [Time.get_ticks_msec() / 1000.0,
			"|".join(_events).replace(",", ";"), fps, stats["failed_frames"], stats["post_process_cpu_usec"],
			stats["gyro_rate_hz"], stats["gyro_gaps_over_40ms"], euler.y, euler.x, euler.z, stats["distortion"]])
		_log.flush()
	_events.clear()
	# Keep the text in front of the user.
	var head: Basis = Basis(Cardboard.get_head_orientation())
	_hud.global_transform = Transform3D(head, _player.global_position + head * Vector3(0, -0.45, -1.6))
