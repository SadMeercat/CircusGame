extends SceneTree
## Генератор всех звуков и музыки игры. Синтез «с нуля», без сэмплов.
## Запуск из папки проекта:
##   godot --headless --path . --script res://tools/gen_audio.gd
## Файлы появятся в res://audio/. Мелодии записаны ниже нотами (MIDI-номера).

const SR := 22050
const TABLE := 1024

var rng := RandomNumberGenerator.new()
var tables := {}

const CHORDS := {
	"Am": [[57, 60, 64], 45], "E": [[56, 59, 64], 40], "E7": [[56, 62, 64], 40], "Dm": [[57, 62, 65], 38],
	"C": [[55, 60, 64], 36], "G": [[55, 59, 62], 43], "G7": [[53, 59, 62], 43], "F": [[57, 60, 65], 41],
	"Em": [[55, 59, 64], 40], "D7": [[54, 57, 60], 38],
}

func _init() -> void:
	rng.seed = 20261215
	tables["sine"] = _table([1.0])
	tables["calliope"] = _table([1.0, 0.5, 0.3, 0.15, 0.08])
	tables["reed"] = _table([1.0, 0.7, 0.5, 0.35, 0.25, 0.18, 0.12, 0.08])
	tables["tuba"] = _table([1.0, 0.45, 0.15, 0.05])
	tables["ocarina"] = _table([1.0, 0.04, 0.08])
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://audio"))
	var t0 := Time.get_ticks_msec()
	_music_day()
	_music_night()
	_music_wagon()
	_music_show()
	_amb_day()
	_amb_night()
	_sfx()
	print("audio generated in %d ms" % (Time.get_ticks_msec() - t0))
	quit()

# ================================================================ синтез

func _table(harm: Array) -> PackedFloat32Array:
	var t := PackedFloat32Array()
	t.resize(TABLE)
	var mx := 0.0
	for i in TABLE:
		var ph := TAU * float(i) / TABLE
		var s := 0.0
		for k in harm.size():
			s += float(harm[k]) * sin(ph * (k + 1))
		t[i] = s
		mx = maxf(mx, absf(s))
	for i in TABLE:
		t[i] /= mx
	return t

func buf(sec: float) -> PackedFloat32Array:
	var b := PackedFloat32Array()
	b.resize(int(sec * SR))
	b.fill(0.0)
	return b

func mtof(m: float) -> float:
	return 440.0 * pow(2.0, (m - 69.0) / 12.0)

## Тон по таблице волны с огибающей: атака, спад к уровню sus, затухание после конца ноты.
func tone(b: PackedFloat32Array, t0: float, dur: float, m: float, vol: float, tbl: String = "sine",
		att: float = 0.01, dec: float = 0.0, sus: float = 1.0, rel: float = 0.05,
		vib: float = 0.0, vib_rate: float = 5.5, glide: float = 0.0, detune: float = 0.0) -> void:
	var tab: PackedFloat32Array = tables[tbl]
	var inc := mtof(m) * (1.0 + detune) * TABLE / SR
	var start := int(t0 * SR)
	var dn := int(dur * SR)
	var rn := maxi(1, int(rel * SR))
	var n := dn + rn
	var ph := rng.randf() * TABLE
	var size := b.size()
	for i in n:
		var idx := start + i
		if idx >= size:
			break
		var t := float(i) / SR
		var env := 1.0
		if t < att:
			env = t / att
		elif dec > 0.0:
			env = sus + (1.0 - sus) * exp(-(t - att) / dec)
		if i > dn:
			env *= 1.0 - float(i - dn) / rn
		var fi := inc
		if vib > 0.0:
			fi *= 1.0 + vib * sin(TAU * vib_rate * t) * minf(1.0, t * 3.0)
		if glide != 0.0:
			fi *= pow(2.0, glide * t / 12.0)
		ph = fposmod(ph + fi, TABLE)
		if idx >= 0:
			b[idx] += tab[int(ph)] * env * vol

## Колокольчик / музыкальная шкатулка
func bell(b: PackedFloat32Array, t0: float, m: float, vol: float, decay: float = 1.0) -> void:
	tone(b, t0, decay * 2.5, m, vol, "sine", 0.002, decay * 0.5, 0.0, 0.05)
	tone(b, t0, decay * 0.6, m + 29.2, vol * 0.22, "sine", 0.001, decay * 0.1, 0.0, 0.03)
	tone(b, t0, decay * 1.2, m + 12.0, vol * 0.12, "sine", 0.002, decay * 0.25, 0.0, 0.03)

## Щипок струны (Карплус — Стронг)
func pluck(b: PackedFloat32Array, t0: float, m: float, vol: float, dur: float = 1.4, bright: float = 0.5) -> void:
	var p := int(SR / mtof(m))
	if p < 2:
		return
	var ring := PackedFloat32Array()
	ring.resize(p)
	var lp := 0.0
	for i in p:
		lp += bright * (rng.randf_range(-1.0, 1.0) - lp)
		ring[i] = lp
	var start := int(t0 * SR)
	var n := int(dur * SR)
	var j := 0
	for i in n:
		var idx := start + i
		if idx >= b.size():
			break
		var nx := (j + 1) % p
		var v := ring[j]
		ring[j] = 0.5 * (ring[j] + ring[nx]) * 0.996
		var fade := 1.0 if i < n - 400 else float(n - i) / 400.0
		b[idx] += v * vol * fade
		j = nx

## Шум: lp_a — коэффициент НЧ-фильтра (1 = без фильтра), hp — оставить верха
func noise(b: PackedFloat32Array, t0: float, dur: float, vol: float, lp_a: float = 1.0, hp: bool = false,
		decay: float = 0.1, att: float = 0.001) -> void:
	var start := int(t0 * SR)
	var n := int(dur * SR)
	var lp := 0.0
	for i in n:
		var idx := start + i
		if idx >= b.size():
			break
		var t := float(i) / SR
		var env := t / att if t < att else exp(-(t - att) / decay)
		var x := rng.randf_range(-1.0, 1.0)
		lp += lp_a * (x - lp)
		var y := x - lp if hp else lp
		if idx >= 0:
			b[idx] += y * env * vol

func kick(b: PackedFloat32Array, t0: float, vol: float) -> void:
	tone(b, t0, 0.16, 45.0, vol, "sine", 0.002, 0.06, 0.0, 0.03, 0.0, 5.5, -30.0)

func snare(b: PackedFloat32Array, t0: float, vol: float) -> void:
	noise(b, t0, 0.14, vol, 0.55, false, 0.05)
	tone(b, t0, 0.06, 55.0, vol * 0.5, "sine", 0.001, 0.03, 0.0, 0.02)

func hat(b: PackedFloat32Array, t0: float, vol: float) -> void:
	noise(b, t0, 0.05, vol, 0.35, true, 0.018)

func echo(b: PackedFloat32Array, delay: float, fb: float) -> void:
	var d := int(delay * SR)
	for i in range(d, b.size()):
		b[i] += b[i - d] * fb

func lowpass(b: PackedFloat32Array, a: float) -> void:
	var y := 0.0
	for i in b.size():
		y += a * (b[i] - y)
		b[i] = y

## Сохранение. loop_len > 0 — «хвост» после конца петли переносится в её начало, чтобы шов не был слышен.
func save(b: PackedFloat32Array, file: String, loop_len: int = -1, peak: float = 0.85) -> void:
	if loop_len > 0:
		for i in range(loop_len, b.size()):
			b[i - loop_len] += b[i]
		b.resize(loop_len)
	var mx := 0.0
	for v in b:
		mx = maxf(mx, absf(v))
	var g := peak / maxf(mx, 0.0001)
	var data := PackedByteArray()
	data.resize(b.size() * 2)
	for i in b.size():
		data.encode_s16(i * 2, clampi(int(b[i] * g * 32767.0), -32768, 32767))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = SR
	w.stereo = false
	w.data = data
	if loop_len > 0:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_end = b.size()
	w.save_to_wav(ProjectSettings.globalize_path("res://audio/%s.wav" % file))
	print("  %s.wav  %.1f s" % [file, float(b.size()) / SR])

## Мелодия: [[midi, доли], ...]; 0 — пауза. Возвращает [[время, длительность, midi], ...]
func seq(notes: Array, beat: float, t0: float = 0.0) -> Array:
	var out: Array = []
	var t := t0
	for n in notes:
		if int(n[0]) > 0:
			out.append([t, float(n[1]) * beat, float(n[0])])
		t += float(n[1]) * beat
	return out

func fifth(root: int) -> int:
	return root + 7 if root < 43 else root - 5

# ================================================================ музыка

## День: скрипучий цирковой вальс ля минор → до мажор (3/4)
func _music_day() -> void:
	var beat := 60.0 / 138.0
	var bar := beat * 3.0
	var chords := ["Am", "Am", "E", "E", "Am", "Dm", "E", "Am", "Am", "Am", "E", "E", "Dm", "Am", "E", "Am",
		"C", "C", "G7", "G", "F", "C", "G", "G", "C", "C", "Dm", "Am", "Dm", "Am", "E7", "E"]
	var mel := [
		[76, 2], [72, 1], [69, 2], [71, 1], [72, 1], [71, 1], [68, 1], [64, 3],
		[76, 2], [77, 1], [76, 1], [74, 1], [72, 1], [74, 1], [72, 1], [71, 1], [69, 3],
		[76, 1], [77, 1], [76, 1], [72, 2], [69, 1], [71, 1], [72, 1], [74, 1], [71, 3],
		[74, 2], [77, 1], [76, 1], [72, 1], [69, 1], [71, 1], [68, 1], [71, 1], [69, 3],
		[79, 2], [76, 1], [72, 2], [76, 1], [74, 1], [76, 1], [77, 1], [74, 3],
		[77, 2], [81, 1], [79, 1], [76, 1], [72, 1], [74, 1], [71, 1], [67, 1], [74, 3],
		[79, 2], [76, 1], [72, 1], [74, 1], [76, 1], [77, 2], [74, 1], [72, 1], [71, 1], [69, 1],
		[77, 1], [76, 1], [74, 1], [72, 2], [71, 1], [68, 1], [71, 1], [74, 1], [76, 3],
	]
	var total := bar * chords.size()
	var b := buf(total + 3.0)
	for n in seq(mel, beat):
		tone(b, n[0], n[1] * 0.92, n[2], 0.30, "calliope", 0.02, 0.35, 0.7, 0.08, 0.006, 5.5)
	for i in chords.size():
		var c: Array = CHORDS[chords[i]]
		var t := i * bar
		var root: int = c[1]
		var bn := root if i % 2 == 0 else fifth(root)
		tone(b, t, beat * 0.8, bn, 0.30, "tuba", 0.015, 0.2, 0.5, 0.06)
		for k in [1, 2]:
			for nn in c[0]:
				tone(b, t + k * beat, beat * 0.45, nn, 0.055, "reed", 0.01, 0.12, 0.5, 0.05, 0.0, 5.5, 0.0, -0.003)
				tone(b, t + k * beat, beat * 0.45, nn, 0.045, "reed", 0.01, 0.12, 0.5, 0.05, 0.0, 5.5, 0.0, 0.003)
			hat(b, t + k * beat, 0.05)
		if i >= 16:
			# во второй половине — колокольчики на сильную долю
			bell(b, t, c[0][2] + 12, 0.06, 0.5)
	echo(b, 0.13, 0.18)
	lowpass(b, 0.6)
	save(b, "music_day", int(total * SR))

## Ночь: медленная музыкальная шкатулка ля минор
func _music_night() -> void:
	var beat := 60.0 / 84.0
	var bar := beat * 3.0
	var chords := ["Am", "F", "C", "E", "Am", "F", "Dm", "E", "Am", "F", "C", "E", "Am", "F", "E", "Am"]
	var mel := [
		[76, 3], [77, 2], [76, 1], [72, 3], [71, 2], [68, 1],
		[69, 3], [72, 2], [77, 1], [76, 2], [74, 1], [71, 3],
		[76, 2], [81, 1], [81, 2], [77, 1], [79, 2], [76, 1], [80, 2], [76, 1],
		[81, 3], [77, 2], [72, 1], [71, 2], [68, 1], [69, 3],
	]
	var total := bar * chords.size()
	var b := buf(total + 4.0)
	for n in seq(mel, beat):
		bell(b, n[0], n[2] + 12, 0.22, 1.4)
	for i in chords.size():
		var c: Array = CHORDS[chords[i]]
		var t := i * bar
		var cn: Array = c[0]
		var arp := [cn[0] + 12, cn[1] + 12, cn[2] + 12, cn[0] + 24, cn[2] + 12, cn[1] + 12]
		for k in 6:
			bell(b, t + k * beat * 0.5, arp[k], 0.08, 0.6)
		for nn in cn:
			tone(b, t, bar, nn - 12, 0.035, "sine", 0.6, 0.0, 1.0, 0.6)
		tone(b, t, bar * 0.9, int(c[1]), 0.12, "tuba", 0.08, 0.6, 0.4, 0.3)
	echo(b, 0.21, 0.35)
	lowpass(b, 0.5)
	save(b, "music_night", int(total * SR))

## Фургон: уютная колыбельная до мажор (4/4) — гитара и окарина
func _music_wagon() -> void:
	var beat := 60.0 / 96.0
	var bar := beat * 4.0
	var chords := ["C", "Am", "F", "G", "C", "Am", "Dm", "G", "F", "G", "Em", "Am", "F", "G", "C", "C"]
	var mel := [
		[76, 2], [79, 1], [76, 1], [72, 3], [69, 1], [72, 2], [74, 1], [72, 1], [71, 4],
		[76, 2], [79, 1], [81, 1], [79, 2], [76, 2], [77, 1], [76, 1], [74, 1], [72, 1], [74, 4],
		[77, 2], [76, 1], [74, 1], [74, 2], [71, 2], [76, 2], [79, 1], [76, 1], [72, 4],
		[72, 1], [74, 1], [77, 1], [76, 1], [74, 2], [79, 2], [76, 2], [74, 1], [72, 1], [72, 4],
	]
	var total := bar * chords.size()
	var b := buf(total + 3.0)
	for n in seq(mel, beat):
		tone(b, n[0], n[1] * 0.95, n[2], 0.26, "ocarina", 0.05, 0.4, 0.8, 0.1, 0.012, 5.0)
	for i in chords.size():
		var c: Array = CHORDS[chords[i]]
		var t := i * bar
		var cn: Array = c[0]
		var root: int = int(c[1]) + 12
		var pat := [root, cn[1], cn[2], cn[1], fifth(root), cn[1], cn[2], cn[0]]
		for k in 8:
			pluck(b, t + k * beat * 0.5, pat[k], 0.22 if k % 4 == 0 else 0.15, 1.3)
		hat(b, t + beat, 0.015)
		hat(b, t + beat * 3.0, 0.015)
	echo(b, 0.18, 0.25)
	lowpass(b, 0.55)
	save(b, "music_wagon", int(total * SR))

## Манеж: быстрый галоп соль мажор (2/4) для номеров
func _music_show() -> void:
	var beat := 60.0 / 176.0
	var bar := beat * 2.0
	var chords := ["G", "G", "D7", "D7", "G", "G", "D7", "G", "C", "C", "G", "G", "D7", "D7", "G", "G"]
	var e := 0.5
	var mel := [
		[74, e], [79, e], [78, e], [79, e], [83, e], [79, e], [74, e], [71, e],
		[72, e], [74, e], [76, e], [78, e], [81, 1], [78, 1],
		[79, e], [74, e], [71, e], [74, e], [79, e], [83, e], [86, 1],
		[84, e], [81, e], [78, e], [74, e], [79, 1], [67, 1],
		[76, e], [79, e], [84, e], [79, e], [76, e], [72, e], [76, 1],
		[74, e], [79, e], [83, e], [79, e], [74, e], [71, e], [74, 1],
		[72, e], [76, e], [78, e], [81, e], [84, e], [81, e], [78, e], [72, e],
		[71, e], [74, e], [79, e], [83, e], [79, 1], [0, 1],
	]
	var one := bar * chords.size()
	var total := one * 2.0
	var b := buf(total + 2.0)
	for rep in 2:
		var off := rep * one
		for n in seq(mel, beat, off):
			tone(b, n[0], n[1] * 0.85, n[2], 0.28, "calliope", 0.01, 0.15, 0.7, 0.05, 0.005, 6.0)
			if rep == 1:
				bell(b, n[0], n[2] + 12, 0.07, 0.25)
		for i in chords.size():
			var c: Array = CHORDS[chords[i]]
			var t := off + i * bar
			var root: int = c[1]
			tone(b, t, beat * 0.4, root, 0.3, "tuba", 0.01, 0.1, 0.4, 0.04)
			tone(b, t + beat, beat * 0.4, fifth(root), 0.3, "tuba", 0.01, 0.1, 0.4, 0.04)
			kick(b, t, 0.25)
			kick(b, t + beat, 0.18)
			for k in [0.5, 1.5]:
				for nn in c[0]:
					tone(b, t + k * beat, beat * 0.25, nn + 12, 0.045, "reed", 0.005, 0.05, 0.4, 0.03)
				snare(b, t + k * beat, 0.08 if rep == 0 else 0.12)
	echo(b, 0.1, 0.12)
	lowpass(b, 0.65)
	save(b, "music_show", int(total * SR))

# ================================================================ фоны

func _wind(b: PackedFloat32Array, vol: float, a: float, rate: float) -> void:
	var lp := 0.0
	var lp2 := 0.0
	for i in b.size():
		var t := float(i) / SR
		lp += a * (rng.randf_range(-1.0, 1.0) - lp)
		lp2 += a * (lp - lp2)
		var m := 0.6 + 0.4 * sin(TAU * rate * t) * sin(TAU * rate * 0.37 * t + 1.0)
		b[i] += lp2 * vol * m

func _amb_day() -> void:
	var loop_s := 12.0
	var b := buf(loop_s + 1.0)
	_wind(b, 1.2, 0.03, 1.0 / loop_s)
	for k in 7:
		var t := rng.randf_range(0.2, loop_s - 0.5)
		var base := rng.randf_range(98.0, 104.0)
		for j in rng.randi_range(2, 4):
			tone(b, t + j * 0.11, 0.07, base + rng.randf_range(-2, 3), 0.05, "sine", 0.005, 0.03, 0.2, 0.02, 0.0, 5.5, rng.randf_range(-40, 40))
	save(b, "amb_day", int(loop_s * SR), 0.5)

func _amb_night() -> void:
	var loop_s := 8.0
	var b := buf(loop_s + 1.0)
	_wind(b, 0.6, 0.015, 1.0 / loop_s)
	# два сверчка с разным ритмом
	for cr in [[108.5, 0.8, 0.0, 0.05], [107.0, 1.0, 0.33, 0.035]]:
		var t: float = cr[2]
		while t < loop_s - 0.2:
			for p in 3:
				tone(b, t + p * 0.035, 0.018, cr[0], cr[3], "sine", 0.003, 0.0, 1.0, 0.008)
			t += float(cr[1])
	# далёкая сова
	tone(b, 3.1, 0.25, 64.0, 0.05, "ocarina", 0.04, 0.2, 0.6, 0.15, 0.0, 5.5, -2.0)
	tone(b, 3.5, 0.45, 63.0, 0.05, "ocarina", 0.04, 0.3, 0.6, 0.2, 0.0, 5.5, -2.0)
	save(b, "amb_night", int(loop_s * SR), 0.45)

# ================================================================ эффекты

func _sfx() -> void:
	var b: PackedFloat32Array
	# шаги по траве
	for v in 2:
		b = buf(0.12)
		noise(b, 0.0, 0.1, 1.0, 0.12 + v * 0.05, false, 0.025, 0.004)
		tone(b, 0.0, 0.04, 40.0 + v * 3, 0.4, "sine", 0.002, 0.02, 0.0, 0.02)
		save(b, "step%d" % (v + 1), -1, 0.6)
	b = buf(0.5)
	bell(b, 0.0, 88, 0.5, 0.18)
	bell(b, 0.07, 95, 0.5, 0.25)
	save(b, "pickup")
	b = buf(0.7)
	for k in 3:
		bell(b, k * 0.065, [98, 101, 105][k], 0.45, 0.14)
	noise(b, 0.0, 0.2, 0.08, 0.6, true, 0.05)
	save(b, "coins")
	b = buf(0.05)
	noise(b, 0.0, 0.03, 0.6, 0.5, true, 0.006)
	tone(b, 0.0, 0.02, 84.0, 0.5, "sine", 0.001, 0.01, 0.0, 0.01)
	save(b, "click", -1, 0.5)
	b = buf(0.25)
	_swish(b, 0.22, 0.05, 0.45)
	save(b, "open", -1, 0.5)
	b = buf(0.2)
	_swish(b, 0.16, 0.4, 0.06)
	save(b, "close", -1, 0.4)
	b = buf(0.09)
	tone(b, 0.0, 0.045, 72.0, 0.6, "reed", 0.004, 0.03, 0.5, 0.025, 0.0, 5.5, 14.0)
	lowpass(b, 0.4)
	save(b, "blip", -1, 0.5)
	b = buf(1.4)
	for k in 4:
		tone(b, k * 0.09, 0.08, [72, 76, 79, 84][k], 0.35, "calliope", 0.005, 0.1, 0.6, 0.04)
	tone(b, 0.36, 0.55, 84.0, 0.35, "calliope", 0.01, 0.4, 0.6, 0.2, 0.01)
	tone(b, 0.36, 0.55, 79.0, 0.2, "calliope", 0.01, 0.4, 0.6, 0.2)
	tone(b, 0.36, 0.5, 48.0, 0.35, "tuba", 0.01, 0.3, 0.5, 0.15)
	bell(b, 0.36, 96, 0.15, 0.5)
	echo(b, 0.11, 0.2)
	save(b, "quest")
	b = buf(2.0)
	for k in 5:
		bell(b, k * 0.13, [84, 88, 91, 96, 91][k], 0.35, 0.9)
	echo(b, 0.17, 0.3)
	save(b, "day")
	b = buf(1.8)
	for k in 10:
		snare(b, k * 0.03, 0.04 + k * 0.012)
	for k in 4:
		var d := 0.5 if k == 3 else 0.12
		tone(b, 0.33 + k * 0.13, d, [67, 72, 76, 79][k], 0.3, "reed", 0.01, 0.2, 0.7, 0.1, 0.008)
		tone(b, 0.33 + k * 0.13, d, [67, 72, 76, 79][k], 0.2, "calliope", 0.01, 0.2, 0.7, 0.1)
	kick(b, 0.72, 0.4)
	echo(b, 0.12, 0.2)
	save(b, "arrive")
	b = buf(0.6)
	var lp := 0.0
	for i in b.size():
		var t := float(i) / SR
		lp += 0.45 * (rng.randf_range(-1.0, 1.0) - lp)
		b[i] = lp * absf(sin(TAU * 17.0 * t)) * exp(-t * 4.0) * minf(1.0, t * 40.0)
	save(b, "shake", -1, 0.6)
	b = buf(0.4)
	for k in 2:
		tone(b, k * 0.16, 0.05, 52.0, 0.7, "sine", 0.001, 0.04, 0.0, 0.03)
		noise(b, k * 0.16, 0.03, 0.4, 0.3, false, 0.012)
	save(b, "knock", -1, 0.7)
	b = buf(0.6)
	tone(b, 0.0, 0.35, 46.0, 0.35, "reed", 0.05, 0.0, 1.0, 0.08, 0.05, 23.0, 6.0)
	lowpass(b, 0.25)
	kick(b, 0.42, 0.5)
	noise(b, 0.42, 0.08, 0.2, 0.3, false, 0.02)
	save(b, "door", -1, 0.6)
	b = buf(0.5)
	kick(b, 0.0, 0.6)
	noise(b, 0.0, 0.06, 0.3, 0.3, false, 0.02)
	bell(b, 0.05, 91, 0.2, 0.15)
	save(b, "place", -1, 0.6)
	b = buf(0.45)
	tone(b, 0.0, 0.11, 47.0, 0.5, "reed", 0.005, 0.0, 1.0, 0.03)
	tone(b, 0.16, 0.17, 44.0, 0.5, "reed", 0.005, 0.0, 1.0, 0.05)
	lowpass(b, 0.35)
	save(b, "error", -1, 0.5)
	b = buf(0.2)
	tone(b, 0.0, 0.09, 79.0, 0.6, "sine", 0.002, 0.05, 0.0, 0.03, 0.0, 5.5, -36.0)
	noise(b, 0.0, 0.02, 0.2, 0.6, true, 0.005)
	save(b, "catch", -1, 0.6)
	b = buf(0.35)
	tone(b, 0.0, 0.18, 50.0, 0.6, "sine", 0.002, 0.06, 0.0, 0.04, 0.0, 5.5, -20.0)
	noise(b, 0.0, 0.1, 0.4, 0.25, false, 0.03)
	save(b, "thud", -1, 0.6)
	b = buf(2.0)
	var steps := [[58, 0.3], [57, 0.3], [56, 0.3], [55, 0.8]]
	var tt := 0.0
	for s in steps:
		tone(b, tt, float(s[1]), float(s[0]), 0.5, "reed", 0.03, 0.0, 1.0, 0.08, 0.03 if s[0] == 55 else 0.0, 6.0)
		tt += float(s[1]) + 0.03
	lowpass(b, 0.2)
	save(b, "fail", -1, 0.6)
	b = buf(2.6)
	for k in 420:
		var t := rng.randf_range(0.0, 2.2)
		var env := minf(1.0, t / 0.25) * (1.0 - t / 2.3)
		noise(b, t, 0.03, 0.25 * env * rng.randf_range(0.5, 1.0), rng.randf_range(0.4, 0.8), false, 0.008)
	var lp2 := 0.0
	for i in int(2.4 * SR):
		var t2 := float(i) / SR
		lp2 += 0.03 * (rng.randf_range(-1.0, 1.0) - lp2)
		b[i] += lp2 * 0.8 * minf(1.0, t2 / 0.3) * maxf(0.0, 1.0 - t2 / 2.4)
	save(b, "cheer", -1, 0.7)
	b = buf(1.2)
	for k in 3:
		bell(b, k * 0.08, [84, 88, 91][k], 0.35, 0.5)
	bell(b, 0.3, 96, 0.25, 0.6)
	echo(b, 0.13, 0.25)
	save(b, "gift")
	b = buf(0.8)
	_swish(b, 0.7, 0.02, 0.2)
	save(b, "whoosh", -1, 0.5)

## Шорох: шум с плавно меняющимся фильтром
func _swish(b: PackedFloat32Array, dur: float, a0: float, a1: float) -> void:
	var n := int(dur * SR)
	var lp := 0.0
	for i in mini(n, b.size()):
		var f := float(i) / n
		lp += lerpf(a0, a1, f) * (rng.randf_range(-1.0, 1.0) - lp)
		b[i] += lp * sin(PI * f)
