class_name SfxBank
extends Node

const POOL_SIZE := 14
const SILENT_DB := -80.0
const BUS_MUSIC_BASE_DB := -2.5
const AMBIENCE_BASE_DB := -10.5
const INTRO_HANDOFF_OVERLAP_SEC := 0.75

const SFX_NAMES := [
	"swing_staff",
	"swing_blade",
	"swing_heavy",
	"hit_light_0",
	"hit_light_1",
	"hit_heavy",
	"hit_crit",
	"parry_perfect",
	"parry_guard",
	"dodge",
	"dodge_perfect",
	"boss_slash",
	"boss_slash_heavy",
	"boss_slam",
	"boss_cast",
	"boss_step",
	"posture_break",
	"hurt",
	"gourd",
	"phase2",
]

const BGM_INTRO_PATH := "res://assets/audio/bgm_intro.wav"
const BGM_PHASE1_PATH := "res://assets/audio/bgm_phase1.wav"
const BGM_PHASE2_PATH := "res://assets/audio/bgm_phase2.wav"

var _streams: Dictionary = {}
var _pool: Array[AudioStreamPlayer] = []
var _cursor := 0
var _ambience: AudioStreamPlayer
var _bgm_intro: AudioStreamPlayer
var _bgm_a: AudioStreamPlayer
var _bgm_b: AudioStreamPlayer
var _bgm_streams: Dictionary = {}
var _bgm_active_deck: AudioStreamPlayer
var _bgm_phase := 0 # 0=stopped 1=intro/phase1 2=phase2
var _intro_handoff_pending := false
var _intro_handoff_at := 0.0
var _bgm_fade_tween: Tween
var _duck_tween: Tween

var muted := false
var music_slider := 0.75
var sfx_slider := 1.0
var _duck_db := 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for sname: String in SFX_NAMES:
		var path := "res://assets/sfx/%s.wav" % sname
		if ResourceLoader.exists(path):
			_streams[sname] = load(path)
	for i: int in POOL_SIZE:
		var p := AudioStreamPlayer.new()
		p.bus = &"SFX"
		add_child(p)
		_pool.append(p)
	_ambience = AudioStreamPlayer.new()
	_ambience.bus = &"Ambience"
	_ambience.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_ambience)
	var amb_path := "res://assets/sfx/ambience.wav"
	if ResourceLoader.exists(amb_path):
		var st := _load_wav(amb_path, true)
		_ambience.stream = st
		_ambience.volume_db = AMBIENCE_BASE_DB
		_ambience.play()

	_bgm_streams["intro"] = _load_wav(BGM_INTRO_PATH, false)
	_bgm_streams["phase1"] = _load_wav(BGM_PHASE1_PATH, true)
	_bgm_streams["phase2"] = _load_wav(BGM_PHASE2_PATH, true)

	_bgm_intro = _make_music_player("BgmIntro")
	_bgm_intro.finished.connect(_on_intro_finished)
	_bgm_a = _make_music_player("BgmDeckA")
	_bgm_b = _make_music_player("BgmDeckB")
	_apply_bus_levels()

func _make_music_player(node_name: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.name = node_name
	p.bus = &"Music"
	p.volume_db = SILENT_DB
	p.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(p)
	return p

func _load_wav(path: String, looping: bool) -> AudioStream:
	if not ResourceLoader.exists(path):
		return null
	var st := load(path) as AudioStream
	if st is AudioStreamWAV:
		var wav := st as AudioStreamWAV
		if looping:
			wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
			wav.loop_begin = 0
			wav.loop_end = int(round(wav.get_length() * float(wav.mix_rate)))
		else:
			wav.loop_mode = AudioStreamWAV.LOOP_DISABLED
	return st

func _process(_delta: float) -> void:
	if not _intro_handoff_pending or _bgm_phase != 1:
		return
	if _bgm_intro == null or not _bgm_intro.playing:
		return
	var pos := _bgm_intro.get_playback_position() + AudioServer.get_time_since_last_mix()
	if pos >= _intro_handoff_at:
		_intro_handoff_pending = false
		_crossfade_to_stream(_bgm_streams.get("phase1") as AudioStream, INTRO_HANDOFF_OVERLAP_SEC)

func _on_intro_finished() -> void:
	if _intro_handoff_pending and _bgm_phase == 1:
		_intro_handoff_pending = false
		_crossfade_to_stream(_bgm_streams.get("phase1") as AudioStream, 0.25)

func start_duel_bgm() -> void:
	_kill_fade_tween()
	_intro_handoff_pending = false
	_bgm_phase = 1
	_bgm_active_deck = null
	_bgm_a.stop()
	_bgm_a.volume_db = SILENT_DB
	_bgm_b.stop()
	_bgm_b.volume_db = SILENT_DB
	_bgm_intro.stop()
	var intro_st := _bgm_streams.get("intro") as AudioStream
	var p1_st := _bgm_streams.get("phase1") as AudioStream
	if intro_st != null:
		_bgm_intro.stream = intro_st
		_bgm_intro.volume_db = 0.0
		_bgm_intro.play()
		_bgm_active_deck = _bgm_intro
		if p1_st != null:
			_intro_handoff_at = maxf(0.0, intro_st.get_length() - INTRO_HANDOFF_OVERLAP_SEC)
			_intro_handoff_pending = true
	elif p1_st != null:
		_crossfade_to_stream(p1_st, 0.45)

func set_bgm_phase(phase: int, fade_sec := 1.6) -> void:
	var target := clampi(phase, 1, 2)
	if _bgm_phase == target and not _intro_handoff_pending:
		return
	_bgm_phase = target
	_intro_handoff_pending = false
	var key := "phase2" if target == 2 else "phase1"
	var st := _bgm_streams.get(key) as AudioStream
	if st == null:
		return
	if _bgm_active_deck != null and _bgm_active_deck.playing and _bgm_active_deck.stream == st:
		return
	_crossfade_to_stream(st, fade_sec)

func stop_duel_bgm(fade_sec := 2.2) -> void:
	_kill_fade_tween()
	_bgm_phase = 0
	_intro_handoff_pending = false
	var decks: Array[AudioStreamPlayer] = [_bgm_intro, _bgm_a, _bgm_b]
	var active: Array[AudioStreamPlayer] = []
	var starts: Array[float] = []
	for d: AudioStreamPlayer in decks:
		if d != null and d.playing:
			active.append(d)
			starts.append(db_to_linear(d.volume_db))
	_bgm_active_deck = null
	if active.is_empty():
		return
	if fade_sec <= 0.01:
		for d: AudioStreamPlayer in active:
			d.stop()
			d.volume_db = SILENT_DB
		return
	_bgm_fade_tween = create_tween()
	_bgm_fade_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_bgm_fade_tween.tween_method(func(u: float) -> void:
		var g := cos(u * PI * 0.5)
		for i: int in active.size():
			active[i].volume_db = _lin_to_db(starts[i] * g)
	, 0.0, 1.0, fade_sec)
	_bgm_fade_tween.tween_callback(func() -> void:
		for d: AudioStreamPlayer in active:
			d.stop()
			d.volume_db = SILENT_DB
	)

func set_bgm_duck(duck_db: float, dur := 0.25) -> void:
	var clamped := clampf(duck_db, -36.0, 0.0)
	if _duck_tween != null and _duck_tween.is_valid():
		_duck_tween.kill()
	if dur <= 0.01:
		_duck_db = clamped
		_apply_bus_levels()
		return
	var from_db := _duck_db
	_duck_tween = create_tween()
	_duck_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_duck_tween.set_trans(Tween.TRANS_SINE)
	_duck_tween.set_ease(Tween.EASE_OUT)
	_duck_tween.tween_method(func(v: float) -> void:
		_duck_db = v
		_apply_bus_levels()
	, from_db, clamped, dur)

func set_music_volume(slider01: float) -> void:
	music_slider = clampf(slider01, 0.0, 1.0)
	_apply_bus_levels()

func set_sfx_volume(slider01: float) -> void:
	sfx_slider = clampf(slider01, 0.0, 1.0)
	_apply_bus_levels()

func set_muted(val: bool) -> void:
	muted = val
	_apply_bus_levels()

func get_bgm_state() -> Dictionary:
	var playing := (_bgm_intro != null and _bgm_intro.playing) or (_bgm_a != null and _bgm_a.playing) or (_bgm_b != null and _bgm_b.playing)
	return {
		"phase": _bgm_phase,
		"playing": playing,
		"intro_handoff_pending": _intro_handoff_pending,
		"active_name": _bgm_active_deck.name if _bgm_active_deck != null else "",
		"active_bus": String(_bgm_active_deck.bus) if _bgm_active_deck != null else "",
		"duck_db": _duck_db,
		"music_slider": music_slider,
		"sfx_slider": sfx_slider,
		"p1_loop": (_bgm_streams.get("phase1") as AudioStreamWAV).loop_mode if _bgm_streams.get("phase1") is AudioStreamWAV else -1,
		"p2_loop": (_bgm_streams.get("phase2") as AudioStreamWAV).loop_mode if _bgm_streams.get("phase2") is AudioStreamWAV else -1,
	}

func _crossfade_to_stream(st: AudioStream, fade_sec: float) -> void:
	if st == null:
		return
	_kill_fade_tween()
	var incoming := _bgm_b if _bgm_active_deck == _bgm_a else _bgm_a
	var all_decks: Array[AudioStreamPlayer] = [_bgm_intro, _bgm_a, _bgm_b]
	var outgoing: Array[AudioStreamPlayer] = []
	var out_starts: Array[float] = []
	for d: AudioStreamPlayer in all_decks:
		if d != null and d != incoming and d.playing:
			outgoing.append(d)
			out_starts.append(db_to_linear(d.volume_db))
	incoming.stop()
	incoming.stream = st
	incoming.volume_db = 0.0 if fade_sec <= 0.01 else SILENT_DB
	incoming.play()
	_bgm_active_deck = incoming
	if fade_sec <= 0.01:
		for d: AudioStreamPlayer in outgoing:
			d.stop()
			d.volume_db = SILENT_DB
		return
	_bgm_fade_tween = create_tween()
	_bgm_fade_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_bgm_fade_tween.tween_method(func(u: float) -> void:
		var g_in := sin(u * PI * 0.5)
		var g_out := cos(u * PI * 0.5)
		incoming.volume_db = _lin_to_db(g_in)
		for i: int in outgoing.size():
			outgoing[i].volume_db = _lin_to_db(out_starts[i] * g_out)
	, 0.0, 1.0, fade_sec)
	_bgm_fade_tween.tween_callback(func() -> void:
		for d: AudioStreamPlayer in outgoing:
			d.stop()
			d.volume_db = SILENT_DB
	)

func _kill_fade_tween() -> void:
	if _bgm_fade_tween != null and _bgm_fade_tween.is_valid():
		_bgm_fade_tween.kill()
	_bgm_fade_tween = null

func _apply_bus_levels() -> void:
	var idx_music := AudioServer.get_bus_index(&"Music")
	var idx_sfx := AudioServer.get_bus_index(&"SFX")
	var idx_amb := AudioServer.get_bus_index(&"Ambience")
	var idx_ui := AudioServer.get_bus_index(&"UI")
	# Squared taper maps 0..1 UI choices to smooth perceptual loudness steps, muting cleanly at 0
	var m_silent := muted or music_slider <= 0.001
	var s_silent := muted or sfx_slider <= 0.001
	if idx_music >= 0:
		AudioServer.set_bus_mute(idx_music, m_silent)
		if not m_silent:
			var m_lin := music_slider * music_slider * db_to_linear(BUS_MUSIC_BASE_DB + _duck_db)
			AudioServer.set_bus_volume_db(idx_music, _lin_to_db(m_lin))
	if idx_sfx >= 0:
		AudioServer.set_bus_mute(idx_sfx, s_silent)
		if not s_silent:
			AudioServer.set_bus_volume_db(idx_sfx, _lin_to_db(sfx_slider * sfx_slider))
	if idx_amb >= 0:
		AudioServer.set_bus_mute(idx_amb, s_silent)
		if not s_silent:
			AudioServer.set_bus_volume_db(idx_amb, _lin_to_db(sfx_slider * sfx_slider))
	if idx_ui >= 0:
		AudioServer.set_bus_mute(idx_ui, s_silent)
		if not s_silent:
			AudioServer.set_bus_volume_db(idx_ui, _lin_to_db(sfx_slider * sfx_slider))

func _lin_to_db(lin: float) -> float:
	return SILENT_DB if lin <= 0.0001 else maxf(SILENT_DB, linear_to_db(lin))

func play(sname: String, volume_db := 0.0, pitch_jitter := 0.06, pitch_base := 1.0) -> void:
	if muted or sfx_slider <= 0.001 or not _streams.has(sname):
		return
	var p := _pool[_cursor]
	_cursor = (_cursor + 1) % POOL_SIZE
	p.stream = _streams[sname]
	p.volume_db = volume_db
	p.pitch_scale = maxf(0.2, pitch_base + randf_range(-pitch_jitter, pitch_jitter))
	p.play()

func play_hit(tier: int) -> void:
	if tier >= 2:
		play("hit_crit", 2.0, 0.04)
	elif tier == 1:
		play("hit_heavy", 1.2, 0.05)
	else:
		play("hit_light_0" if randi() % 2 == 0 else "hit_light_1", -0.5, 0.08)
