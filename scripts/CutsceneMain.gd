extends Node2D

# Godot 4.3 Movie Maker Cutscene (1080x1920 @ 30fps, 10s = 300 frames)
# Strictly typed GDScript (zero := warnings, zero hardcoded unverified paths)

const W: float = 1080.0
const H: float = 1920.0
const TOTAL_FRAMES: int = 300

var manifest: Dictionary = {}
var frame_idx: int = 0
var elapsed: float = 0.0

var cam: Camera2D
var world_mod: CanvasModulate
var world_root: Node2D
var hero_sprite: Sprite2D
var boss_sprite: Sprite2D
var ui_layer: CanvasLayer
var lbl_title: Label
var lbl_sub: Label
var bar_top: ColorRect
var bar_bot: ColorRect
var flash_rect: ColorRect
var bgm_player: AudioStreamPlayer

var petals: Array = []
var sparks: Array = []

func _ready() -> void:
	randomize()
	_load_manifest()
	_init_particles()
	_build_scene()
	_build_ui()
	_play_audio()

func _load_manifest() -> void:
	var p: String = "res://assets_manifest.json"
	if not FileAccess.file_exists(p):
		return
	var f: FileAccess = FileAccess.open(p, FileAccess.READ)
	if f == null:
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) == TYPE_DICTIONARY:
		manifest = parsed

func _init_particles() -> void:
	for i in range(28):
		petals.append({
			"x": randf() * W, "y": randf() * H,
			"vx": randf_range(28.0, 72.0), "vy": randf_range(50.0, 120.0),
			"p": randf_range(0.0, TAU), "r": randf_range(4.0, 9.0),
		})
	for i in range(22):
		sparks.append({
			"x": randf() * W, "y": randf_range(H * 0.35, H * 0.88),
			"vx": randf_range(-18.0, 18.0), "vy": randf_range(-42.0, -14.0),
			"p": randf_range(0.0, TAU), "r": randf_range(3.0, 6.5),
		})

func _load_tex(path: String) -> Texture2D:
	if path != "" and ResourceLoader.exists(path):
		return load(path) as Texture2D
	return null

func _build_scene() -> void:
	# 1. Backdrop sky gradient (via Texture2D-free _draw in world_root) + CanvasModulate
	world_mod = CanvasModulate.new()
	world_mod.color = Color("#FFE6CC")
	add_child(world_mod)

	world_root = Node2D.new()
	add_child(world_root)

	cam = Camera2D.new()
	cam.position = Vector2(W * 0.5, H * 0.5)
	cam.enabled = true
	add_child(cam)

	# 2. Tiled Ground / Tileset strip from NinjaAdventure (if discovered)
	var bg_list: Array = []
	if typeof(manifest.get("backgrounds")) == TYPE_ARRAY:
		bg_list = manifest["backgrounds"]
	if bg_list.size() > 0:
		var bg_tex: Texture2D = _load_tex(str(bg_list[0]))
		if bg_tex != null:
			var bg_sp: Sprite2D = Sprite2D.new()
			bg_sp.texture = bg_tex
			bg_sp.position = Vector2(W * 0.5, H * 0.5)
			var tw: float = maxf(1.0, float(bg_tex.get_width()))
			var th: float = maxf(1.0, float(bg_tex.get_height()))
			var sc: float = maxf(W / tw, H / th) * 1.15
			bg_sp.scale = Vector2(sc, sc)
			bg_sp.modulate = Color(0.82, 0.78, 0.92, 0.72)
			world_root.add_child(bg_sp)

	# 3. Real CC0 Hero Sprite (scaled crisp Nearest pixel art!)
	var hero_list: Array = []
	if typeof(manifest.get("characters")) == TYPE_ARRAY:
		hero_list = manifest["characters"]
	hero_sprite = Sprite2D.new()
	hero_sprite.position = Vector2(W * 0.34, H * 0.62)
	hero_sprite.scale = Vector2(9.0, 9.0)
	if hero_list.size() > 0:
		var ht: Texture2D = _load_tex(str(hero_list[0]))
		if ht != null:
			hero_sprite.texture = ht
			hero_sprite.region_enabled = true
			var cw: float = maxf(16.0, float(ht.get_width()) / 4.0)
			var ch: float = maxf(16.0, float(ht.get_height()) / 7.0)
			hero_sprite.region_rect = Rect2(0.0, 0.0, cw, ch)
	world_root.add_child(hero_sprite)

	# 4. Real CC0 Monster / Boss Sprite facing the hero
	var mon_list: Array = []
	if typeof(manifest.get("monsters")) == TYPE_ARRAY:
		mon_list = manifest["monsters"]
	boss_sprite = Sprite2D.new()
	boss_sprite.position = Vector2(W * 0.72, H * 0.60)
	boss_sprite.scale = Vector2(9.0, 9.0)
	boss_sprite.flip_h = true
	if mon_list.size() > 0:
		var mt: Texture2D = _load_tex(str(mon_list[0]))
		if mt != null:
			boss_sprite.texture = mt
			boss_sprite.region_enabled = true
			var mw: float = maxf(16.0, float(mt.get_width()) / 4.0)
			var mh: float = maxf(16.0, float(mt.get_height()) / 4.0)
			boss_sprite.region_rect = Rect2(0.0, 0.0, mw, mh)
	world_root.add_child(boss_sprite)

	# 5. Apply a verified GLSL 2D shockwave/glow shader ring overlay (inspired by gdquest-demos/godot-shaders)
	var shader_rect: ColorRect = ColorRect.new()
	shader_rect.size = Vector2(W, H)
	shader_rect.position = Vector2.ZERO
	shader_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh: Shader = Shader.new()
	sh.code = """shader_type canvas_item;
uniform float shock_progress = 0.0;
void fragment() {
	vec2 uv = UV - vec2(0.5, 0.58);
	uv.y *= 1.77;
	float d = length(uv);
	float ring = smoothstep(0.03, 0.0, abs(d - shock_progress * 0.85)) * (1.0 - shock_progress);
	vec3 col = mix(vec3(1.0, 0.82, 0.36), vec3(0.0, 0.96, 0.83), clamp(uv.x + 0.5, 0.0, 1.0));
	COLOR = vec4(col, clamp(ring * 1.1, 0.0, 0.92));
}
"""
	var smat: ShaderMaterial = ShaderMaterial.new()
	smat.shader = sh
	shader_rect.material = smat
	shader_rect.name = "ShockOverlay"
	add_child(shader_rect)

func _build_ui() -> void:
	ui_layer = CanvasLayer.new()
	ui_layer.layer = 10
	add_child(ui_layer)

	# Cinematic Letterbox Bars
	bar_top = ColorRect.new()
	bar_top.color = Color("#080912")
	bar_top.position = Vector2(0.0, 0.0)
	bar_top.size = Vector2(W, 130.0)
	ui_layer.add_child(bar_top)

	bar_bot = ColorRect.new()
	bar_bot.color = Color("#080912")
	bar_bot.position = Vector2(0.0, H - 130.0)
	bar_bot.size = Vector2(W, 130.0)
	ui_layer.add_child(bar_bot)

	lbl_title = Label.new()
	lbl_title.text = "NINJA ADVENTURE"
	lbl_title.position = Vector2(60.0, 220.0)
	lbl_title.size = Vector2(W - 120.0, 120.0)
	lbl_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_title.add_theme_font_size_override("font_size", 76)
	lbl_title.add_theme_color_override("font_color", Color("#FFD166"))
	lbl_title.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.92))
	lbl_title.add_theme_constant_override("shadow_offset_y", 6)
	ui_layer.add_child(lbl_title)

	lbl_sub = Label.new()
	lbl_sub.text = "Godot 4.3 Movie Maker • CC0 + Shaders"
	lbl_sub.position = Vector2(60.0, H - 290.0)
	lbl_sub.size = Vector2(W - 120.0, 80.0)
	lbl_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_sub.add_theme_font_size_override("font_size", 38)
	lbl_sub.add_theme_color_override("font_color", Color("#FFFDF7"))
	lbl_sub.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.9))
	lbl_sub.add_theme_constant_override("shadow_offset_y", 4)
	ui_layer.add_child(lbl_sub)

	flash_rect = ColorRect.new()
	flash_rect.color = Color(1.0, 0.98, 0.92, 0.0)
	flash_rect.size = Vector2(W, H)
	ui_layer.add_child(flash_rect)

func _play_audio() -> void:
	var mus_list: Array = []
	if typeof(manifest.get("music")) == TYPE_ARRAY:
		mus_list = manifest["music"]
	if mus_list.size() == 0:
		return
	var ap: String = str(mus_list[0])
	if ResourceLoader.exists(ap):
		bgm_player = AudioStreamPlayer.new()
		bgm_player.stream = load(ap) as AudioStream
		bgm_player.volume_db = -6.0
		add_child(bgm_player)
		bgm_player.play()

func _process(delta: float) -> void:
	frame_idx += 1
	elapsed += delta
	var u: float = clampf(float(frame_idx) / float(TOTAL_FRAMES), 0.0, 1.0)

	# 3-Beat Cutscene Choreography:
	# 0.0–0.45: Slow dramatic establish + dusk lighting
	# 0.45–0.65: Hero dash forward + clash anticipation
	# 0.65–1.00: Shockwave impact flash + camera pull-out reveal
	if u < 0.45:
		var t: float = u / 0.45
		world_mod.color = Color("#FFDFC4").lerp(Color("#C997B8"), t)
		cam.zoom = Vector2(1.02 + t * 0.14, 1.02 + t * 0.14)
		cam.position = Vector2(W * 0.5, H * (0.52 - t * 0.03))
		lbl_sub.text = "Senja turun di desa..."
	elif u < 0.65:
		var t: float = (u - 0.45) / 0.20
		hero_sprite.position.x = lerpf(W * 0.34, W * 0.48, t)
		boss_sprite.position.x = lerpf(W * 0.72, W * 0.62, t)
		cam.zoom = Vector2(1.16 + t * 0.12, 1.16 + t * 0.12)
		lbl_sub.text = "Pertarungan dimulai!"
	else:
		var t: float = (u - 0.65) / 0.35
		world_mod.color = Color("#9EAAD8").lerp(Color("#FFE8C2"), t * 0.7)
		var shake: float = maxf(0.0, (1.0 - t * 2.4)) * 22.0
		cam.position = Vector2(W * 0.5 + randf_range(-shake, shake), H * 0.50 + randf_range(-shake, shake))
		cam.zoom = Vector2(lerpf(1.28, 1.06, t), lerpf(1.28, 1.06, t))
		flash_rect.color.a = maxf(0.0, 0.65 * (1.0 - t * 5.0))
		var shock: ColorRect = get_node_or_null("ShockOverlay") as ColorRect
		if shock != null:
			var sm: ShaderMaterial = shock.material as ShaderMaterial
			if sm != null:
				sm.set_shader_parameter("shock_progress", t)
		lbl_sub.text = "CAHAYA BANGKIT!"

	# Subtle idle bob on hero & boss
	hero_sprite.position.y = H * 0.62 + sin(elapsed * 5.2) * 14.0
	boss_sprite.position.y = H * 0.60 + cos(elapsed * 4.4) * 18.0
	lbl_title.modulate.a = clampf(u * 4.0, 0.0, 1.0)

	for p in petals:
		var pd: Dictionary = p
		pd["p"] = float(pd["p"]) + delta * 2.4
		pd["x"] = fposmod(float(pd["x"]) + float(pd["vx"]) * delta + sin(float(pd["p"])) * 20.0 * delta, W)
		pd["y"] = fposmod(float(pd["y"]) + float(pd["vy"]) * delta, H)
	for s in sparks:
		var sd: Dictionary = s
		sd["p"] = float(sd["p"]) + delta * 3.1
		sd["x"] = fposmod(float(sd["x"]) + float(sd["vx"]) * delta, W)
		sd["y"] = fposmod(float(sd["y"]) + float(sd["vy"]) * delta, H)

	queue_redraw()

func _draw() -> void:
	# Rich twilight gradient sky behind everything
	var bands: int = 24
	for i in range(bands):
		var t: float = float(i) / float(bands)
		var col: Color = Color("#161B38").lerp(Color("#7C3F6D"), t * 1.4) if t < 0.55 else Color("#7C3F6D").lerp(Color("#FF9E5E"), (t - 0.55) / 0.45)
		draw_rect(Rect2(0.0, H * t, W, H / float(bands) + 2.0), col)
	# Warm glowing horizon sun
	draw_circle(Vector2(W * 0.5, H * 0.52), 260.0, Color(1.0, 0.85, 0.48, 0.14))
	draw_circle(Vector2(W * 0.5, H * 0.52), 140.0, Color(1.0, 0.90, 0.62, 0.25))
	# Ground silhouette
	draw_rect(Rect2(0.0, H * 0.66, W, H * 0.34), Color("#152030"))
	draw_rect(Rect2(0.0, H * 0.655, W, 12.0), Color("#2A3F54"))

	for p in petals:
		var pd: Dictionary = p
		draw_circle(Vector2(float(pd["x"]), float(pd["y"])), float(pd["r"]), Color("#FFB8D0", 0.78))
	for s in sparks:
		var sd: Dictionary = s
		var a: float = 0.28 + 0.68 * (0.5 + 0.5 * sin(float(sd["p"]) * 2.2))
		draw_circle(Vector2(float(sd["x"]), float(sd["y"])), float(sd["r"]) * 2.4, Color("#FFE066", a * 0.25))
		draw_circle(Vector2(float(sd["x"]), float(sd["y"])), float(sd["r"]), Color("#FFF8C8", a))
