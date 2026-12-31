@tool
extends EditorPlugin

var _export_plugin: EditorExportPlugin
var _debugger: EditorDebuggerPlugin
var _dock: EditorDock
var _panel: Control

func _enter_tree() -> void:
	_export_plugin = preload("export_plugin.gd").new()
	add_export_plugin(_export_plugin)
	add_autoload_singleton("Cardboard", "res://addons/cardboard/cardboard.gd")
	_debugger = preload("editor/debugger.gd").new()
	add_debugger_plugin(_debugger)
	_panel = preload("editor/panel.gd").new()
	_panel.plugin = self
	_panel.debugger = _debugger
	_dock = EditorDock.new()
	_dock.title = "Cardboard XR"
	_dock.default_slot = EditorDock.DOCK_SLOT_RIGHT_UL
	_dock.add_child(_panel)
	add_dock(_dock)
	scene_changed.connect(_on_scene_changed)

func _exit_tree() -> void:
	scene_changed.disconnect(_on_scene_changed)
	remove_dock(_dock)
	_dock.queue_free()
	_dock = null
	_panel = null
	remove_debugger_plugin(_debugger)
	_debugger = null
	remove_autoload_singleton("Cardboard")
	remove_export_plugin(_export_plugin)
	_export_plugin = null

func _on_scene_changed(_root: Node) -> void:
	if _panel:
		_panel.refresh.call_deferred()
