extends Node
## Pooled 8-bit SFX player with automatic pitch randomization matching Pixel Survival Game 2 feel.
## Locked in Wave 0 & Wave 2 — see docs/CONTRACTS.md Sections 5.3 & 7.

const POOL_SIZE: int = 8

const PITCH_RANGES: Dictionary = {
	"sfx_swing": Vector2(0.92, 1.08),
	"sfx_chop": Vector2(0.90, 1.10),
	"sfx_mine": Vector2(0.92, 1.08),
	"sfx_hit_mob": Vector2(0.90, 1.10),
	"sfx_player_hurt": Vector2(0.96, 1.04),
	"sfx_slime_jump": Vector2(0.90, 1.12),
	"sfx_pickup": Vector2(0.96, 1.08),
	"sfx_craft_ok": Vector2(1.00, 1.00),
	"sfx_craft_fail": Vector2(1.00, 1.00),
	"sfx_quest_done": Vector2(1.00, 1.00),
	"sfx_ui_click": Vector2(0.98, 1.02),
	"sfx_smelt_done": Vector2(1.00, 1.00),
	"sfx_egg_hatch": Vector2(1.00, 1.00),
	"sfx_turret_shoot": Vector2(0.94, 1.06),
	"sfx_boss_warning": Vector2(1.00, 1.00),
	"sfx_jump": Vector2(0.94, 1.10),
	"sfx_crit": Vector2(0.96, 1.06),
	"sfx_chest": Vector2(1.00, 1.00),
	"sfx_bomb": Vector2(0.95, 1.05)
}

var _players: Array[AudioStreamPlayer] = []
var _next_idx: int = 0
var _stream_cache: Dictionary = {}
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	for i in range(POOL_SIZE):
		var p := AudioStreamPlayer.new()
		p.name = "SFXPlayer_%d" % i
		add_child(p)
		_players.append(p)


func play_sfx(sfx_id: String, pitch_override: float = -1.0) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if _players.is_empty():
		return
	var stream: AudioStream = _get_stream(sfx_id)
	if stream == null:
		return
	var player: AudioStreamPlayer = _players[_next_idx]
	_next_idx = (_next_idx + 1) % _players.size()
	player.stream = stream
	if pitch_override > 0.0:
		player.pitch_scale = pitch_override
	else:
		var pr: Vector2 = PITCH_RANGES.get(sfx_id, Vector2(1.0, 1.0))
		player.pitch_scale = _rng.randf_range(pr.x, pr.y)
	player.play()


func _get_stream(sfx_id: String) -> AudioStream:
	if _stream_cache.has(sfx_id):
		return _stream_cache[sfx_id]
	var res_path: String = "res://assets/audio/%s.wav" % sfx_id
	if ResourceLoader.exists(res_path):
		var imported := ResourceLoader.load(res_path) as AudioStream
		if imported != null:
			_stream_cache[sfx_id] = imported
			return imported
	var abs_path: String = ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(abs_path):
		var wav_stream: AudioStreamWAV = _load_pcm_wav_from_disk(abs_path)
		if wav_stream != null:
			_stream_cache[sfx_id] = wav_stream
			return wav_stream
	return null


func _load_pcm_wav_from_disk(abs_path: String) -> AudioStreamWAV:
	var bytes: PackedByteArray = FileAccess.get_file_as_bytes(abs_path)
	if bytes.size() < 44:
		return null
	if bytes.slice(0, 4).get_string_from_ascii() != "RIFF" or bytes.slice(8, 12).get_string_from_ascii() != "WAVE":
		return null
	var channels: int = bytes.decode_u16(22)
	var sample_rate: int = bytes.decode_u32(24)
	var bits_per_sample: int = bytes.decode_u16(34)
	var offset: int = 12
	while offset + 8 <= bytes.size():
		var chunk_id: String = bytes.slice(offset, offset + 4).get_string_from_ascii()
		var chunk_size: int = bytes.decode_u32(offset + 4)
		if chunk_id == "data":
			var data_start: int = offset + 8
			var data_end: int = mini(data_start + chunk_size, bytes.size())
			var wav := AudioStreamWAV.new()
			wav.mix_rate = sample_rate
			wav.stereo = (channels == 2)
			wav.format = AudioStreamWAV.FORMAT_16_BITS if bits_per_sample == 16 else AudioStreamWAV.FORMAT_8_BITS
			wav.data = bytes.slice(data_start, data_end)
			return wav
		offset += 8 + chunk_size
	return null
