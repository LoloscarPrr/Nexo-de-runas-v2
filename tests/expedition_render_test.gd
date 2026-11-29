extends SceneTree

## Capture actual GL-composited expedition screens, not independent mockups.
const MainScene = preload("res://scenes/main.tscn")
const Repository = preload("res://scripts/infrastructure/persistence/json_save_repository.gd")
const Session = preload("res://scripts/application/campaign/canonical_expedition_session.gd")

var app
var failures := 0
var output_directory := "res://build/expedition"

func _initialize() -> void:
	root.size = Vector2i(864, 1536)
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--output="):
			output_directory = argument.trim_prefix("--output=")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output_directory))
	var repo = Repository.new("user://test_expedition_render_v1")
	repo.delete(Session.SAVE_SLOT)
	app = MainScene.instantiate()
	app.deck_repository = repo
	root.add_child(app)
	_run.call_deferred()

func check(condition: bool, message: String) -> void:
	if not condition:
		push_error(message)
		failures += 1

func _run() -> void:
	await _settle()
	app._open_expedition()
	await _capture("01_domain_selection.png")
	_check_frame()
	app._begin_expedition_run("forest")
	await _capture("02_first_routes.png")
	_check_frame()
	app._choose_expedition_route("ossuary")
	await _capture("03_canonical_battle.png")
	check(app.battle_screen.visible and app.battle_screen.current_snapshot().get("enemy_domain", "") == "crypt", "Forest expedition actually faces Crypt CPU")
	app.battle_screen._snapshot["result"] = "victory"
	app._on_battle_exit()
	await _capture("04_choose_reward.png")
	check(app.campaign_screen.visible and app.expedition_session.snapshot()["phase"] == Session.PHASE_REWARD, "Result enters actual reward screen")
	_check_frame()
	var choices = app.campaign_screen.find_child("ExpeditionContent", true, false)
	check(choices.get_child_count() >= 4, "Reward screen contains real choices")
	var repo = app.deck_repository
	repo.delete(Session.SAVE_SLOT)
	print("Expedition render checks: %d failures" % failures)
	quit(1 if failures else 0)

func _check_frame() -> void:
	var bounds := Rect2(Vector2.ZERO, Vector2(root.size)).grow(0.5)
	var safe = app.campaign_screen.find_child("ExpeditionSafeArea", true, false)
	var back = app.campaign_screen.find_child("ExpeditionExit", true, false)
	var scroll = app.campaign_screen.find_child("ExpeditionScroll", true, false)
	var content = app.campaign_screen.find_child("ExpeditionContent", true, false)
	print("EXPEDITION_LAYOUT size=", app.campaign_screen.size, " safe=", safe.size, " scroll=", scroll.size, " content=", content.size, " entries=", content.get_child_count())
	check(app.campaign_screen.size.x > 700 and app.campaign_screen.size.y > 1200, "Expedition panel expands to vertical Android viewport")
	check(scroll.size.y > 500 and scroll.size.x > 600, "Choices remain visible in a real scrolling panel")
	check(content.get_child_count() >= 4, "Screen has meaningful choices beyond title and exit")
	check(bounds.encloses(safe.get_global_rect()), "Expedition safe area stays inside portrait viewport")
	check(bounds.encloses(back.get_global_rect()), "Exit remains touch accessible")
	check(back.size.y >= 72, "Exit has phone-size touch target")

func _settle() -> void:
	for frame in range(4):
		await process_frame

func _capture(filename: String) -> void:
	await _settle()
	await RenderingServer.frame_post_draw
	var picture := root.get_texture().get_image()
	check(picture != null and not picture.is_empty(), "Real GL framebuffer exists")
	if picture != null and not picture.is_empty():
		check(picture.save_png(output_directory.path_join(filename)) == OK, "Captured %s" % filename)
