extends Node
## Звук и музыка: шины Music / SFX / Ambience, плавная смена музыки, фон, эффекты.
## Сами звуки синтезирует tools/gen_audio.gd и кладёт в res://audio/.

const MUSIC := {"day": "music_day", "night": "music_night", "wagon": "music_wagon", "show": "music_show"}
## Выравнивание громкости треков (дБ)
const MUSIC_DB := {"day": 0.0, "night": 0.0, "wagon": -6.0, "show": 0.0}
const AMBIENCE := {"day": "amb_day", "night": "amb_night"}
const SFX := ["step1", "step2", "pickup", "coins", "click", "open", "close", "blip", "quest", "day", "arrive",
	"shake", "knock", "door", "place", "error", "catch", "thud", "fail", "cheer", "gift", "whoosh"]
## Высота «голоса» персонажей в диалогах
const VOICES := {"fortunato": 0.8, "pippo": 0.9, "lulu": 1.35, "bartolomeo": 0.55, "velvet": 1.1,
	"ogonyok": 1.22, "shnyr": 0.95, "player": 1.15}
const FADE := 1.6
const SILENT_DB := -40.0

var streams: Dictionary = {}
var music_players: Array = []
var music_active := 0
var music_key := ""
var amb_player: AudioStreamPlayer
var amb_key := ""
var pool: Array = []
var _next := 0
var _tweens: Dictionary = {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for bus in ["Music", "SFX", "Ambience"]:
		_ensure_bus(bus)
	for key in MUSIC.values() + AMBIENCE.values():
		_load(key, true)
	for key in SFX:
		_load(key, false)
	for i in 2:
		var p := AudioStreamPlayer.new()
		p.bus = "Music"
		p.volume_db = SILENT_DB
		add_child(p)
		music_players.append(p)
	amb_player = AudioStreamPlayer.new()
	amb_player.bus = "Ambience"
	amb_player.volume_db = SILENT_DB
	add_child(amb_player)
	for i in 10:
		var s := AudioStreamPlayer.new()
		s.bus = "SFX"
		add_child(s)
		pool.append(s)
	apply_volumes()

func _exit_tree() -> void:
	for t in _tweens.values():
		if (t as Tween).is_valid():
			(t as Tween).kill()
	_tweens.clear()
	for p in music_players + pool + [amb_player]:
		(p as AudioStreamPlayer).stop()
		(p as AudioStreamPlayer).stream = null
	streams.clear()

func _ensure_bus(bus: String) -> void:
	if AudioServer.get_bus_index(bus) != -1:
		return
	AudioServer.add_bus()
	var i := AudioServer.bus_count - 1
	AudioServer.set_bus_name(i, bus)
	AudioServer.set_bus_send(i, "Master")

func _load(key: String, looped: bool) -> void:
	var path := "res://audio/%s.wav" % key
	if not ResourceLoader.exists(path):
		return
	var s: AudioStream = load(path)
	if looped and s is AudioStreamWAV:
		var w := s as AudioStreamWAV
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = int(round(w.get_length() * w.mix_rate))
	streams[key] = s

# ---------------------------------------------------------------- громкость

func _vol(key: String, def: float) -> float:
	if Game == null:
		return def
	return clampf(float(Game.settings.get(key, def)), 0.0, 1.0)

func apply_volumes() -> void:
	var m := _vol("music_vol", 0.7)
	var s := _vol("sfx_vol", 0.8)
	_set_bus("Music", m)
	_set_bus("SFX", s)
	_set_bus("Ambience", s * 0.8)

func _set_bus(bus: String, v: float) -> void:
	var i := AudioServer.get_bus_index(bus)
	if i == -1:
		return
	AudioServer.set_bus_mute(i, v <= 0.001)
	AudioServer.set_bus_volume_db(i, linear_to_db(maxf(v, 0.001)))

func set_volume(key: String, v: float) -> void:
	Game.settings[key] = clampf(v, 0.0, 1.0)
	apply_volumes()

# ---------------------------------------------------------------- эффекты

func play(key: String, pitch: float = 1.0, vol_db: float = 0.0) -> void:
	var s: AudioStream = streams.get(key)
	if s == null:
		return
	var p: AudioStreamPlayer = null
	for i in pool.size():
		var c: AudioStreamPlayer = pool[(_next + i) % pool.size()]
		if not c.playing:
			p = c
			break
	if p == null:
		p = pool[_next]
	_next = (_next + 1) % pool.size()
	p.stream = s
	p.pitch_scale = pitch
	p.volume_db = vol_db
	p.play()

## Слог речи персонажа (в диалоге, пока печатается текст)
func voice(speaker: String) -> void:
	var base := float(VOICES.get(speaker, 1.0))
	play("blip", base * randf_range(0.93, 1.07), -9.0)

func step() -> void:
	play("step1" if randf() < 0.5 else "step2", randf_range(0.85, 1.15), -12.0)

# ---------------------------------------------------------------- музыка и фон

## Выбор музыки и фона по месту и времени. Вызывается из main несколько раз в секунду.
func update_state(area: String, show: bool) -> void:
	var night: bool = Game.is_night()
	var m := "day"
	var a := "night" if night else "day"
	if show:
		m = "show"
		a = ""
	elif area == "interior":
		m = "wagon"
		a = ""
	elif night:
		m = "night"
	play_music(m)
	set_ambience(a)

func play_music(key: String) -> void:
	if key == music_key:
		return
	music_key = key
	var s: AudioStream = streams.get(MUSIC.get(key, ""))
	var old: AudioStreamPlayer = music_players[music_active]
	music_active = 1 - music_active
	var nw: AudioStreamPlayer = music_players[music_active]
	_fade(old, SILENT_DB, true)
	if s == null:
		return
	nw.stream = s
	nw.volume_db = SILENT_DB
	nw.play()
	_fade(nw, float(MUSIC_DB.get(key, 0.0)), false)

func set_ambience(key: String) -> void:
	if key == amb_key:
		return
	amb_key = key
	var s: AudioStream = streams.get(AMBIENCE.get(key, ""))
	if s == null:
		_fade(amb_player, SILENT_DB, true)
		return
	if amb_player.playing and amb_player.stream != s:
		amb_player.stop()
	amb_player.stream = s
	if not amb_player.playing:
		amb_player.volume_db = SILENT_DB
		amb_player.play()
	_fade(amb_player, -4.0, false)

func _fade(p: AudioStreamPlayer, to_db: float, stop_after: bool) -> void:
	if _tweens.has(p) and (_tweens[p] as Tween).is_valid():
		(_tweens[p] as Tween).kill()
	if not p.playing:
		return
	var tw := create_tween()
	tw.tween_property(p, "volume_db", to_db, FADE)
	if stop_after:
		tw.tween_callback(p.stop)
	_tweens[p] = tw
