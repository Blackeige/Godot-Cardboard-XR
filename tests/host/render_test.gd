extends Node3D
## Desktop test of the real addon and native code (host build of the library).
## The Android plugin is faked; this proves nothing about the phone.

class FakeAndroid extends Object:
	var gyro_age := 5
	func initializeSdk() -> void: pass
	func setVrMode(_on: bool) -> void: pass
	func getDisplayRotation() -> int: return 1
	func startTrackingMonitor() -> void: pass
	func stopTrackingMonitor() -> void: pass
	func getGyroAgeMs() -> int: return gyro_age
	func getGyroRateHz() -> float: return 100.0
	func getGyroGapCount() -> int: return 0

var _fake := FakeAndroid.new()
var _cb: Node
var _failures := 0
var _seen := {}

func _check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		_failures += 1

func _ready() -> void:
	Engine.register_singleton("GodotCardboard", _fake)
	var script := GDScript.new()
	script.source_code = "extends \"res://addons/cardboard/cardboard.gd\"\nfunc _unsupported_reason() -> String:\n\treturn \"\"\n"
	script.reload()
	_cb = script.new()
	add_child(_cb)
	for name in ["vr_entered", "vr_exited", "trigger_pressed", "trigger_held", "tracking_lost", "tracking_recovered", "close_pressed"]:
		_cb.connect(name, func(): _seen[name] = _seen.get(name, 0) + 1)
	for entry in [[Color.RED, Vector3(0, 0.8, -2)], [Color.GREEN, Vector3(0, -0.8, -2)],
			[Color.BLUE, Vector3(-0.8, 0, -2)], [Color.YELLOW, Vector3(0.8, 0, -2)]]:
		var node := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = 0.08
		sphere.height = 0.16
		node.mesh = sphere
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.albedo_color = entry[0]
		node.material_override = material
		node.position = entry[1]
		add_child(node)
	_run()

func _frames(n: int) -> void:
	for i in n:
		await RenderingServer.frame_post_draw

func _grab(name: String) -> Image:
	var image := get_viewport().get_texture().get_image()
	image.save_png("res://out/%s.png" % name)
	return image

## Centroid of a pure colour in one half of the image.
func _find(image: Image, color: Color, eye: int) -> Vector2:
	var sum := Vector2.ZERO
	var count := 0
	var half := image.get_width() / 2
	for y in range(0, image.get_height(), 2):
		for x in range(eye * half, (eye + 1) * half, 2):
			var p := image.get_pixel(x, y)
			if absf(p.r - color.r) < 0.25 and absf(p.g - color.g) < 0.25 and absf(p.b - color.b) < 0.25:
				sum += Vector2(x, y)
				count += 1
	return sum / count if count > 20 else Vector2(-1, -1)

func _layout_ok(image: Image, label: String) -> void:
	for eye in 2:
		var red := _find(image, Color.RED, eye)
		var green := _find(image, Color.GREEN, eye)
		var blue := _find(image, Color.BLUE, eye)
		var yellow := _find(image, Color.YELLOW, eye)
		_check(red.x >= 0 and green.x >= 0 and blue.x >= 0 and yellow.x >= 0
			and red.y < green.y and blue.x < yellow.x,
			"%s eye %d: red up, green down, blue left, yellow right %s %s %s %s" % [label, eye, red, green, blue, yellow])

func _touch(at: Vector2, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.position = at
	event.pressed = pressed
	_cb._input(event)

func _run() -> void:
	DirAccess.make_dir_absolute("res://out")
	for round_number in 2:
		_check(await _cb.enter_vr(), "enter_vr round %d" % round_number)
		await _frames(30)
		_layout_ok(_grab("distorted_%d" % round_number), "distorted")
		var stats: Dictionary = _cb.get_stats()
		_check(stats["failed_frames"] == 0 and stats["frames"] > 20 and stats["last_error"] == "",
			"no failed frames: %s" % stats)
		_cb.distortion_enabled = false
		await _frames(5)
		_layout_ok(_grab("undistorted_%d" % round_number), "undistorted")
		_cb.distortion_enabled = true
		_cb.render_scale = 0.5
		await _frames(10)
		_layout_ok(_grab("scaled_%d" % round_number), "render_scale 0.5")
		_cb.render_scale = 0.8
		await _frames(5)

		_touch(Vector2(800, 500), true)
		_touch(Vector2(800, 500), false)
		_fake.gyro_age = 900
		await get_tree().create_timer(0.7).timeout
		_fake.gyro_age = 5
		await get_tree().create_timer(0.7).timeout
		if round_number == 0:
			_touch(Vector2(800, 500), true)
			await get_tree().create_timer(3.1).timeout
			_touch(Vector2(800, 500), false)
			_cb.exit_vr()
		else:
			_touch(_cb._close_rect().get_center(), true)
		await _frames(5)
		_check(not _cb.is_vr_active(), "left VR, round %d" % round_number)
		_check(not get_tree().root.disable_3d, "root 3D restored")
	print("signals: ", _seen)
	_check(_seen.get("vr_entered", 0) == 2 and _seen.get("vr_exited", 0) == 2, "enter/exit signals")
	_check(_seen.get("trigger_pressed", 0) == 3 and _seen.get("trigger_held", 0) == 1, "button signals")
	_check(_seen.get("tracking_lost", 0) == 2 and _seen.get("tracking_recovered", 0) == 2, "tracking signals")
	_check(_seen.get("close_pressed", 0) == 1, "close button")
	print("RESULT failures=", _failures)
	Engine.unregister_singleton("GodotCardboard")
	_fake.free()
	get_tree().quit(1 if _failures else 0)
