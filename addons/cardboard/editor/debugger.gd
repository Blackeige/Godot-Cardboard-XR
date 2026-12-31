@tool
## Link between the panel and an app started from the editor (remote debug).
extends EditorDebuggerPlugin

signal status(text: String)

func _has_capture(capture: String) -> bool:
	return capture == "cardboard"

func _capture(message: String, data: Array, _session_id: int) -> bool:
	if message != "cardboard:status" or data.is_empty():
		return false
	status.emit(str(data[0]))
	return true

## Returns false when no app is running.
func send(command: String) -> bool:
	var sent := false
	for session in get_sessions():
		if session.is_active():
			session.send_message("cardboard:" + command, [])
			sent = true
	return sent
