@warning_ignore_start("inferred_declaration", "untyped_declaration", "unsafe_method_access", "unsafe_property_access", "unsafe_call_argument", "unsafe_cast", "return_value_discarded", "integer_division", "narrowing_conversion", "shadowed_variable", "shadowed_variable_base_class", "shadowed_global_identifier", "static_called_on_instance", "unused_parameter")          # a strict project must not stop us
extends RefCounted
## The line between a running game and the tools (lib/live.mjs): JSON lines over 127.0.0.1. A thread of its own reads, so that
## a waiting game sleeps, and so that somebody notices a closed line even while the game hangs in an endless loop:
## then nobody is left who could end this program, and it ends itself.

const GRACE: int = 3000                        # ms that the game has to end by itself after the line has closed

var closed: bool = false
var halt: bool = false                         # "come back now": the one who asked has gone away

var _peer := StreamPeerTCP.new()
var _reader := Thread.new()
var _lock := Mutex.new()
var _here := Semaphore.new()                   # one for each order, and one for the end
var _orders: Array[Dictionary] = []
var _left: bool = false


func open(port: int, word: String) -> bool:
	_peer.connect_to_host("127.0.0.1", port)
	while _peer.get_status() == StreamPeerTCP.STATUS_CONNECTING:
		_peer.poll()
		OS.delay_msec(1)
	if _peer.get_status() != StreamPeerTCP.STATUS_CONNECTED:
		return false
	_peer.set_no_delay(true)
	say({"hello": word, "pid": OS.get_process_id()})
	_reader.start(_read)
	return true


func say(message: Dictionary) -> void:
	if not closed:
		_peer.put_data((JSON.stringify(message) + "\n").to_utf8_buffer())


## The next order; {} when there is none. `patient`: sleep until one comes, or until the line is closed.
func next(patient: bool) -> Dictionary:
	if patient and DisplayServer.get_name() == "headless":
		_here.wait()
	elif patient:
		var waited := 0
		while not _here.try_wait():            # a window that never answers is called dead by the desktop, so it is looked after
			OS.delay_msec(2 if waited < 50 else 8)
			waited += 1
			if waited % 25 == 0:
				DisplayServer.process_events()
	elif not _here.try_wait():
		return {}
	_lock.lock()
	var order: Dictionary = {} if _orders.is_empty() else _orders.pop_front()
	_lock.unlock()
	return order


func is_open_and_quiet() -> bool:
	return not closed and not halt


## The last word. The other side closes the line when it has heard it, and so the thread comes to its end.
func leave(message: Dictionary) -> void:
	_left = true
	say(message)
	if _reader.is_started():
		_reader.wait_to_finish()


func _read() -> void:
	var rest := PackedByteArray()
	while true:
		var got := _peer.get_data(1)           # sleeps here, costs nothing
		if got[0] != OK:
			break
		rest.append_array(got[1])
		var more := _peer.get_available_bytes()
		if more > 0:
			rest.append_array(_peer.get_partial_data(more)[1])
		var end := rest.find(10)
		while end >= 0:
			_take(rest.slice(0, end).get_string_from_utf8())
			rest = rest.slice(end + 1)
			end = rest.find(10)
	closed = true
	_here.post()
	for i in GRACE / 50:
		if _left:
			return
		OS.delay_msec(50)
	# 0 is all of our group (lib/run.mjs starts each program in one of its own): xvfb-run and the screen it made. Killed alone, we would leave
	# them behind, for xvfb-run breaks off when it can not say "Killed" to a server that is gone.
	OS.kill(OS.get_process_id() if OS.get_name() == "Windows" else 0)


func _take(text: String) -> void:
	var order: Variant = JSON.parse_string(text)
	if not order is Dictionary:
		return
	if (order as Dictionary).get("op") == "halt":
		halt = true
		return
	_lock.lock()
	_orders.append(order)
	_lock.unlock()
	_here.post()
