class_name SndBank
extends Resource
## Finished sounds in one small file (.res), made by a tool, loaded in a moment: the parts of SndLayers, the layers of a tune of SndBand.
## Packed by Godot itself to a fifth of a WAV (QOA), so 150 sounds are about 0.4 MB.

const BANDS: String = "res://kit/sound/bands/"
const FRAME: int = 5120          # samples that are packed together

@export var sounds: Dictionary = {}      # name -> [AudioStreamWAV, ...], brothers of the same sound
@export var levels: Dictionary = {}      # name -> [dB, ...], what each of them is played at
@export var about: Dictionary = {}       # what else belongs to it
@export var made_from: int = 0           # hash of the words it was made from; a test sees when somebody forgot to make it again


## Samples -> a packed stream. The way leads over a WAV file, because only its reader can pack. The packer needs a moment to learn the
## sound, so the first samples are rough: a loop plays its beginning once more behind its end and goes on from there, without a click.
static func pack(s: PackedFloat32Array, rate: int, loop: bool = false) -> AudioStreamWAV:
	if loop:
		s = s + s.slice(0, FRAME + 32)          # some more, because the engine looks a little ahead
	var path := OS.get_user_data_dir().path_join("snd_pack_%d.wav" % OS.get_process_id())
	SndChip.stream(s, rate).save_to_wav(path)
	var w := AudioStreamWAV.load_from_file(path, {"compress/mode": 2})
	DirAccess.remove_absolute(path)
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = FRAME
		w.loop_end = s.size() - 32
	return w


## Finished samples get their full strength in the file and are turned down when they are played, so soft ones do not hiss.
func add(id: String, brothers: Array[PackedFloat32Array], rate: int, loud: float) -> void:
	sounds[id] = brothers.map(func(s: PackedFloat32Array) -> AudioStreamWAV: return pack(s, rate))
	levels[id] = brothers.map(func(s: PackedFloat32Array) -> float: return snappedf(minf(0.0, linear_to_db(loud / SndChip.loudness(s, rate))), 0.1))
