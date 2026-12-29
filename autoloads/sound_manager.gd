extends Node

## (Phase 97) THE SOUNDSCAPE - an autoload (a Node Godot creates at start-up and keeps for the whole run, reachable anywhere as
## `SoundManager`). The game ships no audio files: every sound is SYNTHESISED in code at start-up (_build_sounds - short sine partials
## with an exponential decay, plus shaped noise for the crowd) into AudioStreamWAV resources.
##
## - AUDIO BUSSES: Godot mixes sound through busses (channels with their own volume, like a mixing desk). ensure_buses adds any of BUSES
##   missing from the project's layout - Music, SFX and Crowd, each sending to Master - and apply_volumes sets each bus from Settings
##   (volume_* 0-100 through linear_to_db, mute_*). The Music bus is ready for music; there is no music yet.
## - UI SOUNDS (SFX bus): every button press clicks (a tab - a button in a ButtonGroup - ticks instead): buttons are wired as they enter the
##   tree (_on_node_added, a SceneTree signal). UIManager.show_toast chimes, or thuds for an error.
## - THE SHOW (event_detail_screen._run_show): a ring bell for each match (queued, BELL_GAP apart, at most MAX_BELLS), then the crowd
##   (Crowd bus, a looping murmur) swells to a level set by the show's crowd rating - flat, warm, hot or electric (get_crowd_tier) - and fades.
## - FAILING GRACEFULLY: with no audio (a headless run, or a mix rate of 0 - no device) _available is false and every play_* does nothing;
##   the busses and volumes are still set, so Settings behave the same.

const BUSES: Array[String] = ["Master", "Music", "SFX", "Crowd"]
## A bus -> its Settings key suffix (volume_<key>, mute_<key>).
const BUS_KEYS: Dictionary = {"Master": "master", "Music": "music", "SFX": "sfx", "Crowd": "crowd"}
const SAMPLE_RATE: int = 22050
const SFX_VOICES: int = 6
const BELL_GAP: float = 0.45
const MAX_BELLS: int = 3
## The crowd's loudness (dB) from a dead crowd (0 stars) to an electric one (5), and how long it holds before fading.
const CROWD_QUIET_DB: float = -24.0
const CROWD_LOUD_DB: float = -4.0
const CROWD_HOLD: float = 3.5
const CROWD_FADE: float = 2.5
## Crowd rating tiers (the crowd's stars): below each threshold, that word.
const CROWD_TIERS: Array = [[2.0, "Flat"], [3.0, "Warm"], [4.0, "Hot"], [99.0, "Electric"]]

var _available: bool = false
var _sounds: Dictionary = {}          # name -> AudioStreamWAV
var _voices: Array[AudioStreamPlayer] = []
var _next_voice: int = 0
var _crowd: AudioStreamPlayer = null
var _crowd_tween: Tween = null
var _bell_timer: Timer = null
var _bells_pending: int = 0
var _last_played: String = ""         # for checks: the last sound asked for (even when unavailable)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	ensure_buses()
	apply_volumes()
	_available = DisplayServer.get_name() != "headless" and AudioServer.get_mix_rate() > 0.0
	if not _available:
		return
	_build_sounds()
	for i in range(SFX_VOICES):
		var voice := AudioStreamPlayer.new()
		voice.bus = "SFX"
		add_child(voice)
		_voices.append(voice)
	_crowd = AudioStreamPlayer.new()
	_crowd.bus = "Crowd"
	_crowd.stream = _sounds["crowd"]
	add_child(_crowd)
	_bell_timer = Timer.new()
	_bell_timer.wait_time = BELL_GAP
	_bell_timer.timeout.connect(_on_bell_timer)
	add_child(_bell_timer)
	get_tree().node_added.connect(_on_node_added)


func is_available() -> bool:
	return _available


func get_last_played() -> String:
	return _last_played


# --- Busses and volume ---------------------------------------------------------------------------------

## Adds any of BUSES the project's bus layout lacks, each sending to Master.
func ensure_buses() -> void:
	for bus_name in BUSES:
		if AudioServer.get_bus_index(bus_name) != -1:
			continue
		AudioServer.add_bus()
		var index: int = AudioServer.bus_count - 1
		AudioServer.set_bus_name(index, bus_name)
		AudioServer.set_bus_send(index, "Master")


## Each bus's volume and mute from Settings (0-100 linear -> decibels; 0 mutes).
func apply_volumes() -> void:
	for bus_name in BUSES:
		var index: int = AudioServer.get_bus_index(bus_name)
		if index == -1:
			continue
		var key: String = String(BUS_KEYS[bus_name])
		var level: float = clampf(float(Settings.get_value("volume_" + key)), 0.0, 100.0) / 100.0
		AudioServer.set_bus_volume_db(index, linear_to_db(level) if level > 0.0 else -80.0)
		AudioServer.set_bus_mute(index, bool(Settings.get_value("mute_" + key)) or level <= 0.0)


# --- Playing ---------------------------------------------------------------------------------------------

## A UI sound: "click", "tab", "error" or "toast".
func play_ui(kind: String) -> void:
	_play(kind)


## The test button in Settings: a chime on the SFX bus and a short crowd swell.
func play_test() -> void:
	_play("toast")
	start_crowd(3.5, 0.8)


## Queues `count` bell rings (at most MAX_BELLS waiting), BELL_GAP apart.
func queue_bells(count: int = 1) -> void:
	_last_played = "bell"
	if not _available:
		return
	_bells_pending = mini(_bells_pending + count, MAX_BELLS)
	if _bell_timer.is_stopped():
		_on_bell_timer()
		if _bells_pending > 0:
			_bell_timer.start()


func _on_bell_timer() -> void:
	if _bells_pending <= 0:
		_bell_timer.stop()
		return
	_bells_pending -= 1
	_play("bell")


## "Flat", "Warm", "Hot" or "Electric" for a crowd rating (stars).
static func get_crowd_tier(stars: float) -> String:
	for tier in CROWD_TIERS:
		if stars < float(tier[0]):
			return String(tier[1])
	return "Electric"


## The crowd's loudness (dB) for a rating: CROWD_QUIET_DB at 0 stars to CROWD_LOUD_DB at 5 (an electric crowd a little louder still).
static func get_crowd_db(stars: float) -> float:
	var level: float = clampf(stars / 5.0, 0.0, 1.0)
	return lerpf(CROWD_QUIET_DB, CROWD_LOUD_DB, level) + (2.0 if get_crowd_tier(stars) == "Electric" else 0.0)


## The crowd swells to the level `stars` earns, holds `hold` seconds, then fades out.
func start_crowd(stars: float, hold: float = CROWD_HOLD) -> void:
	_last_played = "crowd:%s" % get_crowd_tier(stars)
	if not _available:
		return
	if _crowd_tween != null and _crowd_tween.is_valid():
		_crowd_tween.kill()
	var target: float = get_crowd_db(stars)
	# An electric crowd is higher-pitched and busier; a flat one low and sparse.
	_crowd.pitch_scale = 0.9 + 0.2 * clampf(stars / 5.0, 0.0, 1.0)
	if not _crowd.playing:
		_crowd.volume_db = -40.0
		_crowd.play()
	_crowd_tween = create_tween()
	_crowd_tween.tween_property(_crowd, "volume_db", target, 0.6)
	_crowd_tween.tween_interval(hold)
	_crowd_tween.tween_property(_crowd, "volume_db", -40.0, CROWD_FADE)
	_crowd_tween.tween_callback(_crowd.stop)


func _play(sound_name: String) -> void:
	_last_played = sound_name
	if not _available or not _sounds.has(sound_name):
		return
	var voice: AudioStreamPlayer = _voices[_next_voice]
	_next_voice = (_next_voice + 1) % _voices.size()
	voice.stream = _sounds[sound_name]
	voice.play()


## Every button that enters the tree clicks when pressed (a tab ticks). `.bind` passes the button along.
func _on_node_added(node: Node) -> void:
	if node is BaseButton and not node.pressed.is_connected(_on_button_pressed):
		node.pressed.connect(_on_button_pressed.bind(node))


func _on_button_pressed(button: BaseButton) -> void:
	if not is_instance_valid(button):
		return
	_play("tab" if button.button_group != null else "click")


# --- Synthesis ------------------------------------------------------------------------------------------

func _build_sounds() -> void:
	_sounds["click"] = _synth(0.04, [{"freq": 1900.0, "amp": 0.35, "decay": 90.0}])
	_sounds["tab"] = _synth(0.07, [{"freq": 1150.0, "amp": 0.28, "decay": 55.0}, {"freq": 1720.0, "amp": 0.12, "decay": 70.0}])
	_sounds["error"] = _synth(0.24, [{"freq": 110.0, "amp": 0.6, "decay": 14.0}, {"freq": 82.0, "amp": 0.4, "decay": 12.0}], 0.18)
	_sounds["toast"] = _synth(0.45, [{"freq": 880.0, "amp": 0.3, "decay": 8.0}, {"freq": 1318.5, "amp": 0.3, "decay": 8.0, "start": 0.09}])
	# A ring bell: a bright strike with inharmonic partials ringing out.
	_sounds["bell"] = _synth(1.4, [
		{"freq": 1240.0, "amp": 0.45, "decay": 3.0}, {"freq": 2790.0, "amp": 0.22, "decay": 4.5},
		{"freq": 3930.0, "amp": 0.12, "decay": 6.0}, {"freq": 620.0, "amp": 0.10, "decay": 2.5}], 0.05)
	_sounds["crowd"] = _synth_crowd(3.0)


## A mono 16-bit sound `seconds` long from sine `partials` ({"freq", "amp", "decay" (per second), "start" (seconds, optional)}), plus a
## burst of `noise` at the start (a thud's or a strike's attack).
func _synth(seconds: float, partials: Array, noise: float = 0.0) -> AudioStreamWAV:
	var count: int = int(SAMPLE_RATE * seconds)
	var data := PackedByteArray()
	data.resize(count * 2)
	for i in range(count):
		var t: float = float(i) / SAMPLE_RATE
		var sample: float = 0.0
		for partial in partials:
			var start: float = float(partial.get("start", 0.0))
			if t < start:
				continue
			var local: float = t - start
			sample += sin(TAU * float(partial["freq"]) * local) * float(partial["amp"]) * exp(-float(partial["decay"]) * local)
		if noise > 0.0:
			sample += randf_range(-1.0, 1.0) * noise * exp(-40.0 * t)
		# A 3 ms fade-in so nothing pops.
		sample *= minf(t / 0.003, 1.0)
		data.encode_s16(i * 2, int(clampf(sample, -1.0, 1.0) * 32000.0))
	return _wav(data)


## A looping crowd murmur: smoothed noise (a crowd's hubbub) under a slow swell of a few low "voices", with the loop's ends cross-faded.
func _synth_crowd(seconds: float) -> AudioStreamWAV:
	var count: int = int(SAMPLE_RATE * seconds)
	var raw := PackedFloat32Array()
	raw.resize(count)
	var smooth: float = 0.0
	for i in range(count):
		var t: float = float(i) / SAMPLE_RATE
		smooth = smooth * 0.92 + randf_range(-1.0, 1.0) * 0.08
		var swell: float = 0.6 + 0.25 * sin(TAU * 0.5 * t) + 0.15 * sin(TAU * 1.3 * t + 1.0)
		var voices: float = 0.08 * sin(TAU * 180.0 * t + sin(TAU * 3.0 * t)) + 0.05 * sin(TAU * 240.0 * t + sin(TAU * 2.2 * t))
		raw[i] = (smooth * 3.2 + voices) * swell
	var data := PackedByteArray()
	data.resize(count * 2)
	var fade: int = int(SAMPLE_RATE * 0.25)
	for i in range(count):
		var sample: float = raw[i]
		# Cross-fade the last quarter-second into the first so the loop has no seam.
		if i >= count - fade:
			var k: float = float(i - (count - fade)) / fade
			sample = sample * (1.0 - k) + raw[i - (count - fade)] * k
		data.encode_s16(i * 2, int(clampf(sample * 0.7, -1.0, 1.0) * 32000.0))
	var wav: AudioStreamWAV = _wav(data)
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = count
	return wav


func _wav(data: PackedByteArray) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = data
	return wav
