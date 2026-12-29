extends "job.gd"
## Plays an .ogg or .mp3 into numbers, without a loudspeaker:  {path, to} -> {rate, seconds, loop}
## The file `to` gets left, right, left, right as 32-bit numbers; lib/sound.mjs measures them.

const PART: int = 65536


func work(data: Dictionary) -> Variant:
	var stream: AudioStream = AudioStreamMP3.load_from_file(data.path) if data.path.ends_with(".mp3") else AudioStreamOggVorbis.load_from_file(data.path)
	if stream == null or stream.get_length() <= 0:
		return no("Godot can not read %s as a sound" % data.path.get_file())
	var rate := AudioServer.get_mix_rate()
	var left := ceili(stream.get_length() * rate)
	var playback := stream.instantiate_playback()
	playback.start()
	var out := FileAccess.open(data.to, FileAccess.WRITE)
	while left > 0:
		var part := playback.mix_audio(1.0, mini(left, PART))
		if part.is_empty():
			break
		out.store_buffer(part.to_byte_array())
		left -= part.size()
	out.close()
	return {"rate": rate, "seconds": stream.get_length()}
