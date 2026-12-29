@tool
extends EditorPlugin
## The line between an open editor and the tools (lib/editor.mjs). `editor op=on` switches it on in project.godot, `op=off` out.
## It listens on 127.0.0.1 only, at a port of the system, and answers whoever says the secret word first. The word is new with
## every start; it lies with the port in a file that only this user can read (_folder), never in the project.
## One JSON line in: {"word": ..., "op": "state", ...}. One line back: {"ok": ...} or {"no": "why not"}. Then the line is closed.
@warning_ignore_start("inferred_declaration", "untyped_declaration", "unsafe_method_access", "unsafe_property_access", "unsafe_call_argument", "unsafe_cast", "return_value_discarded", "integer_division", "narrowing_conversion", "shadowed_variable", "shadowed_variable_base_class", "shadowed_global_identifier", "static_called_on_instance", "unused_parameter")          # a strict project must not stop us

const Desk := preload("desk.gd")
const LONGEST: int = 1 << 20                   # bytes of one order
const PATIENCE: int = 5000                     # ms for the order to come, and for the answer to be taken
const LIMIT: int = 90_000                      # ms for the work itself

var _server := TCPServer.new()
var _word: String = ""
var _file: String = ""
var _guests: Array[Guest] = []
var _busy: Guest = null
var _desk: Desk
var _next_look: int = 0


class Guest:
	var line: StreamPeerTCP
	var said := PackedByteArray()
	var order := {}
	var answer := PackedByteArray()
	var until: int = 0


func _enter_tree() -> void:
	if DisplayServer.get_name() == "headless":
		return                                 # an import or an export starts the editor too, and nobody sits there
	_desk = Desk.new(self)
	scene_saved.connect(_desk.saw)
	if _server.listen(0, "127.0.0.1") != OK:
		push_warning("AI link: no port is free, so the tools can not reach this editor")
		return
	_word = Crypto.new().generate_random_bytes(24).hex_encode()
	if not _leave_address():
		_server.stop()
		push_warning("AI link: %s can not be kept for this user alone, so the link stays off" % _folder())


func _exit_tree() -> void:
	_server.stop()
	for guest in _guests:
		guest.line.disconnect_from_host()
	if _file != "":
		DirAccess.remove_absolute(_file)


## Both sides must find it without a word: STUDIO_CACHE, or the cache folder of the user. lib/editor.mjs has the same lines.
func _folder() -> String:
	var own := OS.get_environment("STUDIO_CACHE")
	return (own if own != "" else OS.get_cache_dir().path_join("godot-studio")).path_join("editors")


## The folder is closed for others before the word is written: the editor saves beside a file and swaps, so the file itself can only
## be closed after that. If either stays open to others there is no address, and so no link.
func _leave_address() -> bool:
	var folder := _folder()
	DirAccess.make_dir_recursive_absolute(folder)
	if not _close(folder, 0x1C0):                                              # 700
		return false
	_file = folder.path_join("%d.json" % OS.get_process_id())
	var part := _file + ".part"
	var out := FileAccess.open(part, FileAccess.WRITE)
	if out == null:
		_file = ""
		return false
	out.store_string(JSON.stringify({"pid": OS.get_process_id(), "port": _server.get_local_port(), "word": _word, "project": ProjectSettings.globalize_path("res://")}))
	out.close()
	if not _close(part, 0x180):                                                # 600
		DirAccess.remove_absolute(part)
		_file = ""
		return false
	return DirAccess.rename_absolute(part, _file) == OK


func _close(path: String, mode: int) -> bool:
	if OS.get_name() == "Windows":
		return true                            # there the folder of the user is closed for others by itself
	return FileAccess.set_unix_permissions(path, mode) == OK and FileAccess.get_unix_permissions(path) == mode


func _process(_delta: float) -> void:
	if not _server.is_listening():
		return
	var now := Time.get_ticks_msec()
	if now > _next_look:
		_next_look = now + 500
		_desk.look()
	while _server.is_connection_available():
		var guest := Guest.new()
		guest.line = _server.take_connection()
		guest.until = now + PATIENCE
		_guests.append(guest)
	for guest: Guest in _guests.duplicate():
		if not _keep(guest, now):
			guest.line.disconnect_from_host()
			_guests.erase(guest)
			if _busy == guest:
				_busy = null
	if _busy == null:
		for guest in _guests:
			if guest.order and guest.answer.is_empty():
				_work(guest)
				break


## Hears and speaks without ever waiting: the editor must not stand still because of us. False when this guest is done.
func _keep(guest: Guest, now: int) -> bool:
	guest.line.poll()
	if guest.line.get_status() != StreamPeerTCP.STATUS_CONNECTED:
		return _busy == guest and now < guest.until                            # gone away; the work comes to its end all the same
	if guest.answer:
		var sent: Array = guest.line.put_partial_data(guest.answer)
		if sent[0] != OK or now > guest.until:
			return false
		if sent[1] > 0:
			guest.answer = guest.answer.slice(sent[1])
			guest.until = now + PATIENCE
		return not guest.answer.is_empty()
	if guest.order:
		if now > guest.until:
			_say(guest, {"no": "The editor did not finish in %d s." % (LIMIT / 1000)})
		return true
	if now > guest.until:
		return false
	var there := guest.line.get_available_bytes()
	if there == 0:
		return true
	guest.said.append_array(guest.line.get_partial_data(there)[1])
	var end := guest.said.find(10)
	if end < 0:
		return guest.said.size() < LONGEST
	var order: Variant = JSON.parse_string(guest.said.slice(0, end).get_string_from_utf8()) if guest.said[0] == 123 else null      # {
	if not order is Dictionary or not Crypto.new().constant_time_compare(_word.to_utf8_buffer(), str(order.get("word", "")).to_utf8_buffer()):
		return false                           # not one of us, and he is not told why
	guest.order = order
	guest.until = now + LIMIT
	return true


func _work(guest: Guest) -> void:
	_busy = guest
	guest.until = Time.get_ticks_msec() + LIMIT
	var answer: Dictionary = await _desk.work(guest.order)
	if _busy == guest:
		_busy = null
		_say(guest, answer)


func _say(guest: Guest, answer: Dictionary) -> void:
	guest.answer = (JSON.stringify(answer) + "\n").to_utf8_buffer()
	guest.until = Time.get_ticks_msec() + PATIENCE
