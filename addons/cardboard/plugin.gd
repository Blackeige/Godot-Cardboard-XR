@tool
extends EditorPlugin

var _export_plugin: EditorExportPlugin

func _enter_tree() -> void:
	_export_plugin = preload("export_plugin.gd").new()
	add_export_plugin(_export_plugin)
	add_autoload_singleton("Cardboard", "res://addons/cardboard/cardboard.gd")

func _exit_tree() -> void:
	remove_autoload_singleton("Cardboard")
	remove_export_plugin(_export_plugin)
	_export_plugin = null
