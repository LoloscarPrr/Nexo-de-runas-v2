extends SceneTree

const Main = preload("res://scripts/main.gd")
const Repository = preload("res://scripts/infrastructure/persistence/json_save_repository.gd")
const Session = preload("res://scripts/application/campaign/canonical_expedition_session.gd")

var failures := 0
var app

func check(condition: bool, message: String) -> void:
	if not condition:
		push_error(message)
		failures += 1

func _initialize() -> void:
	var repo = Repository.new("user://test_expedition_navigation_v1")
	repo.delete(Session.SAVE_SLOT)
	app = Main.new()
	app.deck_repository = repo
	root.add_child(app)
	_run.call_deferred()

func _run() -> void:
	await process_frame
	await process_frame
	var menu: Control = app.find_child("MainMenuPortrait", true, false)
	var expedition_button: Button = app.find_child("MainExpeditionButton", true, false)
	check(expedition_button != null, "Main menu includes expedition entry")
	expedition_button.pressed.emit()
	await process_frame
	check(app.campaign_screen.visible and not menu.visible, "Expedition opens portrait screen")
	check(app.campaign_screen.find_child("ExpeditionContent", true, false) != null, "Expedition is an actual interactive UI")
	app.campaign_screen.begin_run_requested.emit("forest")
	check(app.expedition_session.snapshot()["phase"] == Session.PHASE_MAP, "Forest expedition opens map")
	app.campaign_screen.route_selected.emit("ossuary")
	await process_frame
	check(app.battle_screen.visible and not app.campaign_screen.visible, "Choosing a route opens the real battle UI")
	var battle: Dictionary = app.battle_screen.current_snapshot()
	check(battle["player_domain"] == "forest" and battle["enemy_domain"] == "crypt", "Canonical battle receives both chosen domains")
	check(Array(battle["player_lanes"]).size() == 5, "Expedition retains five tactical lanes")
	check(app.battle_screen.result_screen.find_child("ResultRematch", true, false).visible == false, "Expedition disables rematch reward farming")
	# Deterministic navigation fixture: simulate the terminal snapshot only.
	app.battle_screen._snapshot["result"] = "victory"
	app._on_battle_exit()
	await process_frame
	check(app.campaign_screen.visible, "Victory returns to expedition")
	check(app.expedition_session.snapshot()["phase"] == Session.PHASE_REWARD, "Victory unlocks a real reward")
	var choice := str(app.expedition_session.snapshot()["reward_ids"][0])
	app.campaign_screen.reward_selected.emit(choice)
	check(app.expedition_session.snapshot()["stage"] == 1, "Reward progresses the map")
	app.campaign_screen.route_selected.emit("forge")
	var second: Dictionary = app.battle_screen.current_snapshot()
	check(second["enemy_domain"] == "forge", "Second route starts cross-domain encounter")
	app.battle_screen._snapshot["result"] = "defeat"
	app._on_battle_exit()
	check(app.expedition_session.snapshot()["phase"] == Session.PHASE_DEFEAT, "Defeat is recorded without reward")
	app._return_to_menu()
	check(menu.visible, "Expedition exit returns to existing menu")
	app._start_canonical_battle()
	check(app.battle_screen.current_snapshot()["player_domain"] == "forest", "Normal JUGAR remains independent")
	check(app.battle_screen.result_screen.find_child("ResultRematch", true, false).visible, "Normal battles retain rematch")
	app.queue_free()
	await process_frame
	var repo: Object = Repository.new("user://test_expedition_navigation_v1")
	repo.delete(Session.SAVE_SLOT)
	print("Expedition navigation checks: %d failures" % failures)
	quit(1 if failures else 0)
