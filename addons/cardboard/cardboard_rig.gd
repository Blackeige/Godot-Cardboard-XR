extends Node
## Makes the parent Camera3D the player's head in Cardboard VR.
## Added by the "Cardboard XR" editor panel; it can also be added by hand.
##
## The camera itself is not modified. The "Cardboard" autoload renders the scene
## with its own stereo XRCamera3D, placed where this camera is. Game scripts keep
## moving the camera as before.

## Start VR when the scene runs on Android.
@export var enabled := true
## Per-eye resolution relative to half the screen.
@export_range(0.3, 1.5, 0.05) var render_scale := 0.8
## Cardboard lens correction.
@export var distortion := true
## Also apply the camera's pitch and roll. Leave off so the horizon stays level.
@export var keep_camera_tilt := false
## Hold the viewer button for 3 seconds to recentre.
@export var recenter_on_long_press := true

var _anchor: Node3D
var _cardboard: Node
var _message: CanvasLayer

func _ready() -> void:
	# Run after the game scripts, just before the autoload (priority 1000).
	process_priority = 999
	_anchor = Node3D.new()
	_anchor.top_level = true
	add_child(_anchor)
	_cardboard = get_node_or_null("/root/Cardboard")
	if EngineDebugger.is_active() and not EngineDebugger.has_capture("cardboard"):
		EngineDebugger.register_message_capture("cardboard", _on_editor_message)
	if enabled and OS.has_feature("android"):
		activate.call_deferred()

func _exit_tree() -> void:
	if EngineDebugger.has_capture("cardboard"):
		EngineDebugger.unregister_message_capture("cardboard")
	if _cardboard and _cardboard.origin_target == _anchor:
		_cardboard.exit_vr()
		_cardboard.origin_target = null

func get_source_camera() -> Camera3D:
	return get_parent() as Camera3D

func activate() -> bool:
	if not _cardboard:
		return _show_error("Autoload « Cardboard » absent : activez le plugin Godot Cardboard XR.")
	if not get_source_camera():
		return _show_error("CardboardRig doit être l'enfant d'une Camera3D.")
	if not _cardboard.error.is_connected(_show_error):
		_cardboard.error.connect(_show_error)
		_cardboard.trigger_held.connect(_on_long_press)
	_cardboard.render_scale = render_scale
	_cardboard.distortion_enabled = distortion
	_cardboard.origin_target = _anchor
	_follow()
	var ok: bool = await _cardboard.enter_vr()
	if ok:
		_follow()
	return ok

func deactivate() -> void:
	if _cardboard:
		_cardboard.exit_vr()

func recenter() -> void:
	if _cardboard:
		_cardboard.recenter()

func _on_long_press() -> void:
	if recenter_on_long_press:
		recenter()

func _process(_delta: float) -> void:
	if _cardboard and _cardboard.is_vr_active():
		_follow()

func _follow() -> void:
	var source := get_source_camera()
	if not source:
		return
	var basis := source.global_basis.orthonormalized()
	if not keep_camera_tilt:
		var forward := -basis.z
		if Vector2(forward.x, forward.z).length() < 0.01:
			# Looking straight down or up: the camera's up vector gives the heading.
			forward = basis.y if forward.y < 0.0 else -basis.y
		basis = Basis(Vector3.UP, atan2(-forward.x, -forward.z))
	_anchor.global_transform = Transform3D(basis, source.global_position)
	var eye: Camera3D = _cardboard.get_camera() if _cardboard else null
	if eye:
		eye.near = source.near
		eye.far = source.far
		eye.cull_mask = source.cull_mask
		eye.environment = source.environment
		eye.attributes = source.attributes

func _show_error(message: String) -> bool:
	push_warning("Cardboard XR: " + message)
	if EngineDebugger.is_active():
		EngineDebugger.send_message("cardboard:status", ["Erreur : " + message])
	if not OS.has_feature("android"):
		return false
	if not _message:
		_message = CanvasLayer.new()
		_message.layer = 129
		var label := Label.new()
		label.name = "Text"
		label.set_anchors_preset(Control.PRESET_TOP_WIDE)
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.add_theme_font_size_override("font_size", 32)
		_message.add_child(label)
		add_child(_message)
	_message.get_node("Text").text = "Cardboard XR : " + message
	return false

## Buttons of the editor panel, while the app runs with remote debugging.
func _on_editor_message(message: String, _data: Array) -> bool:
	match message:
		"activate":
			var ok := await activate()
			EngineDebugger.send_message("cardboard:status", ["VR activée" if ok else "La VR n'a pas pu démarrer"])
		"deactivate":
			deactivate()
			EngineDebugger.send_message("cardboard:status", ["VR désactivée"])
		"recenter":
			var active: bool = _cardboard != null and _cardboard.is_vr_active()
			recenter()
			EngineDebugger.send_message("cardboard:status", ["Vue recentrée" if active else "La VR n'est pas active : rien à recentrer"])
		_:
			return false
	return true
