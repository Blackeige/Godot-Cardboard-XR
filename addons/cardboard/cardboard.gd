extends Node
## Public API of Godot Cardboard XR (autoload "Cardboard").
##
## The game keeps its normal 3D scene. In VR this node renders that scene from
## its own XRCamera3D in a stereo SubViewport and shows the lens-corrected image
## full screen. Move the player by moving `origin_target`.

signal initialized(success: bool)
signal vr_entered
signal vr_exited
signal orientation_changed(orientation: Quaternion)
signal tracking_lost
signal tracking_recovered
## Viewer button (a screen touch) pressed.
signal trigger_pressed
## Viewer button released after being held for TRIGGER_HELD_SECONDS or more.
signal trigger_held
signal viewer_changed
signal close_pressed
signal error(message: String)

const TRIGGER_HELD_SECONDS := 3.0
const TRACKING_TIMEOUT_MS := 500
const ORIENTATION_EPSILON := 0.0087 # radians, about 0.5 degree

## Per-eye resolution relative to half the screen.
var render_scale := 0.8:
	set(value):
		render_scale = clampf(value, 0.3, 1.5)
		if _xr:
			_xr.set_render_scale(render_scale)
## Node whose global transform is the player's head base position.
var origin_target: Node3D
## Draw the close button, the settings (QR) button and the centre line.
var show_ui := true
## Handle the close button by leaving VR.
var close_exits_vr := true
## Turn off to compare performance without lens correction.
var distortion_enabled := true:
	set(value):
		distortion_enabled = value
		if _xr:
			_xr.set_distortion_enabled(value)

var _xr: XRInterface
var _android: Object
var _viewport: SubViewport
var _origin: XROrigin3D
var _camera: XRCamera3D
var _layer: CanvasLayer
var _screen: Control
var _close_icon: Texture2D
var _settings_icon: Texture2D
var _output_rid: RID
var _output_generation := -1
var _active := false
var _entering := false
var _saved_root := {}
var _last_orientation := Quaternion.IDENTITY
var _tracking_ok := true
var _press_time := {} # touch index -> msec
var _timer := 0.0
var _viewer_poll_left := 0.0
var _changed_count := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 1000 # after the game has moved origin_target
	set_process(false)

## Loads the native library and the SDK. Returns false (and emits `error`) if the
## device or the project settings cannot run VR.
func initialize() -> bool:
	if _xr:
		return true
	var problem := _unsupported_reason()
	if problem.is_empty():
		_android = Engine.get_singleton("GodotCardboard")
		_android.initializeSdk()
		_xr = ClassDB.instantiate("CardboardXRInterface")
		if not _xr.is_sdk_ready():
			problem = "the Cardboard SDK did not initialize"
			_xr = null
	if not problem.is_empty():
		_fail(problem)
		initialized.emit(false)
		return false
	XRServer.add_interface(_xr)
	_xr.set_render_scale(render_scale)
	_xr.set_distortion_enabled(distortion_enabled)
	_close_icon = load("res://addons/cardboard/icons/close.png")
	_settings_icon = load("res://addons/cardboard/icons/settings.png")
	initialized.emit(true)
	return true

func _unsupported_reason() -> String:
	if OS.get_name() != "Android":
		return "Cardboard VR only runs on Android"
	if not Engine.has_singleton("GodotCardboard"):
		return "Android plugin missing: enable the addon and use a Gradle build"
	if not ClassDB.class_exists("CardboardXRInterface"):
		return "native library missing (arm64 only)"
	if RenderingServer.get_current_rendering_method() != "gl_compatibility":
		return "set the renderer to Compatibility"
	if not ProjectSettings.get_setting("xr/shaders/enabled", false):
		return "enable Project Settings > XR > Shaders > Enabled"
	if int(ProjectSettings.get_setting("rendering/driver/threads/thread_model", 1)) == 2:
		return "the Separate thread model is not supported"
	return ""

func _fail(message: String) -> void:
	push_warning("Cardboard: " + message)
	error.emit(message)

func enter_vr() -> bool:
	if _active:
		return true
	if _entering or not initialize():
		return false
	_entering = true
	var root := get_tree().root
	_saved_root = {"disable_3d": root.disable_3d, "scale_mode": root.content_scale_mode}
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	_android.setVrMode(true)
	DisplayServer.screen_set_orientation(DisplayServer.SCREEN_LANDSCAPE)
	DisplayServer.screen_set_keep_on(true)
	# Give Android a moment to hide the system bars before measuring the window.
	for i in 10:
		await get_tree().process_frame
	_entering = false
	_update_display()
	if not _xr.initialize():
		_fail(_xr.get_last_error())
		_restore_root()
		return false
	XRServer.primary_interface = _xr

	_viewport = SubViewport.new()
	_viewport.use_xr = true
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_viewport)
	_origin = XROrigin3D.new()
	_camera = XRCamera3D.new()
	_origin.add_child(_camera)
	_viewport.add_child(_origin)
	_origin.current = true
	_camera.current = true
	_xr.set_viewport_rid(_viewport.get_viewport_rid())
	root.disable_3d = true

	_layer = CanvasLayer.new()
	_layer.layer = 128
	_screen = Control.new()
	_screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	_screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_screen.draw.connect(_draw_screen)
	_layer.add_child(_screen)
	add_child(_layer)

	_android.startTrackingMonitor()
	_tracking_ok = true
	_changed_count = _xr.get_viewer_info()["changed_count"]
	_active = true
	set_process(true)
	vr_entered.emit()
	return true

func exit_vr() -> void:
	if not _active:
		return
	_active = false
	set_process(false)
	_android.stopTrackingMonitor()
	# Order matters: stop showing the output, turn XR off, then free GL objects.
	_layer.queue_free()
	_layer = null
	_screen = null
	_viewport.use_xr = false
	XRServer.primary_interface = null
	_free_output()
	_xr.uninitialize()
	_viewport.queue_free()
	_viewport = null
	_origin = null
	_camera = null
	_press_time.clear()
	_restore_root()
	vr_exited.emit()

func _restore_root() -> void:
	var root := get_tree().root
	root.disable_3d = _saved_root.get("disable_3d", false)
	root.content_scale_mode = _saved_root.get("scale_mode", Window.CONTENT_SCALE_MODE_DISABLED)
	_android.setVrMode(false)
	DisplayServer.screen_set_keep_on(false)

func is_vr_active() -> bool:
	return _active

## The stereo camera while in VR (for gaze ray casts), otherwise null.
func get_camera() -> XRCamera3D:
	return _camera

func get_head_orientation() -> Quaternion:
	return _xr.get_head_orientation() if _active else Quaternion.IDENTITY

## Recentres the heading. `full_reset` restarts the SDK sensor filter instead.
func recenter(full_reset := false) -> void:
	if _active:
		_xr.recenter(full_reset)

func scan_viewer_qr() -> void:
	if initialize():
		_xr.scan_viewer_qr()

## Downloads and saves a viewer profile from its Cardboard URL (needs network).
func set_viewer_url(url: String) -> void:
	if initialize():
		_xr.save_viewer_url(url)
		_viewer_poll_left = 10.0

func get_viewer_info() -> Dictionary:
	return _xr.get_viewer_info() if _xr else {}

func get_stats() -> Dictionary:
	if not _xr:
		return {}
	var stats: Dictionary = _xr.get_stats()
	stats["gyro_age_ms"] = _android.getGyroAgeMs()
	stats["gyro_rate_hz"] = _android.getGyroRateHz()
	stats["gyro_gaps_over_40ms"] = _android.getGyroGapCount()
	stats["last_error"] = _xr.get_last_error()
	return stats

func _update_display() -> void:
	var size := DisplayServer.window_get_size()
	# Surface.ROTATION_90 (1) is "landscape left" for the SDK.
	_xr.set_display(size, _android.getDisplayRotation() != 3)

func _process(delta: float) -> void:
	if not _active:
		return
	if is_instance_valid(origin_target):
		_origin.global_transform = origin_target.global_transform
	_camera.transform = _xr.get_head_transform()
	_sync_output()
	_screen.queue_redraw()

	var q: Quaternion = _xr.get_head_orientation()
	if q.angle_to(_last_orientation) > ORIENTATION_EPSILON:
		_last_orientation = q
		orientation_changed.emit(q)

	_timer += delta
	if _timer >= 0.25:
		_timer = 0.0
		_poll_slow(0.25)

func _poll_slow(step: float) -> void:
	_update_display()
	var age: int = _android.getGyroAgeMs()
	var ok := age >= 0 and age < TRACKING_TIMEOUT_MS
	if ok != _tracking_ok:
		_tracking_ok = ok
		if ok:
			tracking_recovered.emit()
		else:
			tracking_lost.emit()
	var count: int = _xr.get_viewer_info()["changed_count"]
	_viewer_poll_left = maxf(0.0, _viewer_poll_left - step)
	if count != _changed_count or _viewer_poll_left > 0.0:
		_changed_count = count
		if _xr.reload_viewer_profile():
			_viewer_poll_left = 0.0
			viewer_changed.emit()

func _sync_output() -> void:
	var generation: int = _xr.get_output_generation()
	if generation == _output_generation:
		return
	var handle: int = _xr.get_output_handle()
	if handle == 0:
		return
	_free_output()
	var size: Vector2i = _xr.get_output_size()
	_output_rid = RenderingServer.texture_create_from_native_handle(
		RenderingServer.TEXTURE_TYPE_2D, Image.FORMAT_RGBA8, handle, size.x, size.y, 1)
	_output_generation = generation

func _free_output() -> void:
	if _output_rid.is_valid():
		RenderingServer.free_rid(_output_rid)
		_output_rid = RID()
	_output_generation = -1

func _draw_screen() -> void:
	var area := _screen.size
	_screen.draw_rect(Rect2(Vector2.ZERO, area), Color.BLACK)
	if _output_rid.is_valid():
		# The SDK writes a bottom-up GL image: a negative height flips it.
		RenderingServer.canvas_item_add_texture_rect(_screen.get_canvas_item(),
			Rect2(0, 0, area.x, -area.y), _output_rid)
	if not show_ui:
		return
	var dp := DisplayServer.screen_get_dpi() / 160.0
	var mm := DisplayServer.screen_get_dpi() / 25.4
	_screen.draw_line(Vector2(area.x / 2, area.y - 24 * mm), Vector2(area.x / 2, area.y), Color.WHITE, 2 * dp)
	_screen.draw_texture_rect(_close_icon, _close_rect(), false)
	_screen.draw_texture_rect(_settings_icon, _settings_rect(), false)

func _close_rect() -> Rect2:
	var side := 42.0 * DisplayServer.screen_get_dpi() / 160.0
	return Rect2(side * 0.2, side * 0.2, side, side)

func _settings_rect() -> Rect2:
	var side := 42.0 * DisplayServer.screen_get_dpi() / 160.0
	return Rect2(_screen.size.x - side * 1.2, side * 0.2, side, side)

func _input(event: InputEvent) -> void:
	if not _active or not event is InputEventScreenTouch:
		return
	if event.pressed:
		if show_ui and _close_rect().has_point(event.position):
			close_pressed.emit()
			if close_exits_vr:
				exit_vr()
		elif show_ui and _settings_rect().has_point(event.position):
			scan_viewer_qr()
		else:
			_press_time[event.index] = Time.get_ticks_msec()
			trigger_pressed.emit()
	elif _press_time.has(event.index):
		if Time.get_ticks_msec() - _press_time[event.index] >= TRIGGER_HELD_SECONDS * 1000.0:
			trigger_held.emit()
		_press_time.erase(event.index)
	get_viewport().set_input_as_handled()

func _notification(what: int) -> void:
	if not _active:
		return
	if what == NOTIFICATION_APPLICATION_PAUSED:
		_xr.pause_tracking()
		_android.stopTrackingMonitor()
		_press_time.clear()
	elif what == NOTIFICATION_APPLICATION_RESUMED:
		_xr.resume_tracking()
		_android.startTrackingMonitor()
		_android.setVrMode(true)
		if _xr.reload_viewer_profile():
			viewer_changed.emit()
