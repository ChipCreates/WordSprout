extends PanelContainer

## Reusable presentation card. The coordinator owns sequencing; this scene
## owns only the visual entrance, readable copy, and completion signal.
signal finished

const GLASS_BLUR := preload("res://scripts/glass_blur.gd")
const BADGE_TEXTURES := {
	"level-complete": "res://assets/achievements/badge-level-complete.png",
	"rank-promotion": "res://assets/achievements/badge-rank-promotion.png",
	"milestone": "res://assets/achievements/badge-milestone.png",
	"region-transition": "res://assets/powerups/bioluminescent_compass.png",
	"achievement": "res://assets/achievements/badge-achievement.png",
	"rare-word": "res://assets/achievements/badge-rare-word.png",
	"xp-award": "res://assets/achievements/badge-xp.png",
	"reward-summary": "res://assets/ui/seed.png",
}

@onready var title_label: Label = $CardBody/Body/Copy/Title
@onready var detail_label: Label = $CardBody/Body/Copy/Detail
@onready var badge_icon: TextureRect = $CardBody/Body/Badge

var _finished := false
var _particles: GPUParticles2D

func present(event: Dictionary, duration: float = 2.4, presentation: Dictionary = {}) -> void:
	_finished = false
	if bool(GameState.data.get("no_timers", false)):
		duration = 0.0
	var kind := str(event.get("kind", ""))
	var copy := _copy_for_event(event)
	title_label.text = copy["title"]
	detail_label.text = copy["detail"]
	# BADGE_TEXTURES has one entry per kind in PresentationQueue.KIND_ORDER;
	# fail loudly instead of silently rendering the generic achievement badge
	# for a typo'd/unregistered kind.
	assert(BADGE_TEXTURES.has(kind), "PresentationCelebration.present: \"%s\" is not a registered presentation kind" % kind)
	badge_icon.texture = load(str(BADGE_TEXTURES.get(kind, "res://assets/achievements/badge-achievement.png")))
	var accent := _accent_for_kind(kind)
	_apply_card_style(accent)
	_apply_presentation(presentation, kind)
	title_label.add_theme_font_size_override("font_size", 32 if bool(GameState.data.get("large_text", false)) else 26)
	detail_label.add_theme_font_size_override("font_size", 22 if bool(GameState.data.get("large_text", false)) else 16)
	if bool(GameState.data.get("reading_friendly_text", false)):
		title_label.add_theme_constant_override("line_spacing", 5)
		detail_label.add_theme_constant_override("line_spacing", 5)
	visible = true
	modulate = Color(1, 1, 1, 0)
	var tween := create_tween()
	tween.tween_property(self, "modulate", Color.WHITE, 0.18)
	if not bool(GameState.data.get("reduced_motion", false)):
		tween.parallel().tween_property(self, "scale", Vector2.ONE, 0.18).from(Vector2(0.96, 0.96))
	tween.tween_interval(duration)
	tween.tween_property(self, "modulate", Color(1, 1, 1, 0), 0.22)
	tween.tween_callback(_finish)

## Matches the coachmark bubble's rich glass-panel look (dark translucent
## fill, glowing border/shadow) instead of the plain default card style,
## tinted per event kind via the same accent used for particles.
func _apply_card_style(accent: Color) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.07, 0.16, 0.13, 0.96)
	# A thin, slightly-translucent border reads as a soft glow edge; a solid
	# full-opacity border next to the shadow created a hard ring artifact
	# where the two met.
	style.border_color = Color(accent, 0.75)
	style.set_border_width_all(1)
	style.set_corner_radius_all(20)
	style.shadow_color = Color(accent, 0.22)
	style.shadow_size = 36
	style.shadow_offset = Vector2(0, 10)
	style.anti_aliasing = true
	style.anti_aliasing_size = 1.5
	add_theme_stylebox_override("panel", style)
	GLASS_BLUR.apply(self)

func _apply_presentation(presentation: Dictionary, kind: String) -> void:
	if _particles != null:
		_particles.queue_free()
		_particles = null
	var particle_amount := int(presentation.get("particle_amount", 0))
	if particle_amount <= 0 or not bool(GameState.data.get("particles_enabled", true)):
		return
	_particles = GPUParticles2D.new()
	_particles.name = "RewardParticles"
	_particles.position = size * 0.5
	_particles.amount = particle_amount
	_particles.lifetime = 0.7
	_particles.one_shot = true
	_particles.explosiveness = 0.9
	var particle_material := ParticleProcessMaterial.new()
	particle_material.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	particle_material.emission_sphere_radius = 8.0
	particle_material.direction = Vector3(0, -1, 0)
	particle_material.spread = 180.0
	particle_material.initial_velocity_min = 18.0
	particle_material.initial_velocity_max = 42.0
	particle_material.gravity = Vector3(0, 36, 0)
	particle_material.scale_min = 0.45
	particle_material.scale_max = 1.0
	particle_material.color = _accent_for_kind(kind)
	_particles.process_material = particle_material
	add_child(_particles)
	_particles.restart()

func _accent_for_kind(kind: String) -> Color:
	match kind:
		"rank-promotion", "achievement": return Color("#f4c95d")
		"region-transition", "milestone": return Color("#56b4e9")
		"rare-word": return Color("#e06fc9")
		"xp-award": return Color("#8ecae6")
		"reward-summary": return Color("#e69f00")
	# PresentationQueue.KIND_ORDER is the single source of truth for valid
	# presentation event kinds; fail loudly instead of silently defaulting a
	# typo'd/unregistered kind (including "level-complete", styled via the
	# scene's own theme rather than this accent) to the generic accent.
	assert(kind == "level-complete" or not PresentationQueue.KIND_ORDER.has(kind), "PresentationCelebration._accent_for_kind: \"%s\" is a registered kind with no accent mapped here" % kind)
	return Color("#74c365")

func _copy_for_event(event: Dictionary) -> Dictionary:
	match str(event.get("kind", "")):
		"level-complete":
			if not bool(event.get("stage_complete", true)):
				return {"title": "Game %d of %d complete" % [int(event.get("game_index", 0)) + 1, int(event.get("game_count", 3))], "detail": "Level %d continues" % int(event.get("level", 0))}
			return {"title": "Level %d complete" % int(event.get("level", 0)), "detail": "+%d Seeds" % int(event.get("seeds_earned", 0))}
		"rank-promotion":
			var promotion: Dictionary = event.get("promotion", {})
			var rank: Dictionary = promotion.get("to", {})
			return {"title": "New botanist rank", "detail": "Promoted to %s" % str(rank.get("title", "a new rank"))}
		"milestone":
			var content: Variant = Milestones.get_milestone_content(int(event.get("level", 0)))
			return {"title": "Milestone reached", "detail": str(content.get("title", "A new field milestone")) if content != null else "A new field milestone"}
		"region-transition":
			var region: Dictionary = Regions.get_region_by_id(str(event.get("region_id", "")))
			var transition := "completed" if str(event.get("transition", "")) == "completion" else "entered"
			return {"title": "%s region %s" % [region.get("name", "New"), transition], "detail": "+%d Seeds" % int(event.get("reward_seeds", 0))}
		"achievement":
			var achievement: Dictionary = event.get("achievement", {})
			return {"title": "Achievement unlocked", "detail": str(achievement.get("name", "New discovery"))}
		"rare-word":
			return {"title": "Rare word discovered", "detail": "%s · Bonus sprout" % str(event.get("word", "New word"))}
		"xp-award":
			return {"title": "+%d XP" % int(event.get("xp_earned", 0)), "detail": "%d XP total" % int(event.get("total_xp", 0))}
		"reward-summary":
			var bonus_words := int(event.get("bonus_words", 0))
			var detail := "+%d Seeds" % int(event.get("seeds_earned", 0))
			if bonus_words > 0:
				detail += " · %d bonus word%s" % [bonus_words, "" if bonus_words == 1 else "s"]
			return {"title": "Rewards gathered", "detail": detail}
	# Every kind in PresentationQueue.KIND_ORDER is handled explicitly above;
	# reaching here means a typo'd/unregistered kind, so fail loudly instead
	# of silently rendering generic copy.
	assert(not PresentationQueue.KIND_ORDER.has(str(event.get("kind", ""))), "PresentationCelebration._copy_for_event: \"%s\" is a registered kind with no copy mapped here" % str(event.get("kind", "")))
	return {"title": "WordSprout", "detail": "A new discovery"}

func _finish() -> void:
	if _finished:
		return
	_finished = true
	visible = false
	finished.emit()
