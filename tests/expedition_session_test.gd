extends SceneTree

const Session = preload("res://scripts/application/campaign/canonical_expedition_session.gd")
const Repository = preload("res://scripts/infrastructure/persistence/json_save_repository.gd")
const Catalog = preload("res://scripts/domain/canonical_card_catalog.gd")

var failures := 0

func check(condition: bool, message: String) -> void:
	if not condition:
		push_error(message)
		failures += 1

func _initialize() -> void:
	var repo = Repository.new("user://test_expedition_session_v1")
	repo.delete(Session.SAVE_SLOT)
	var expedition = Session.new(repo)
	check(not expedition.has_run(), "Fresh expedition has no run")
	check(not expedition.new_run("invalid")["ok"], "Reject unknown domains")
	var started: Dictionary = expedition.new_run("forest")
	check(started["ok"], "Valid Forest expedition starts")
	check(expedition.routes().size() == 2, "Two meaningful first-route choices")
	check(not expedition.begin_battle("invalid")["ok"], "Reject unlisted route")
	check(expedition.begin_battle("ossuary")["ok"], "Valid route prepares real battle")
	var state: Dictionary = expedition.snapshot()
	check(state["enemy_domain"] == "crypt", "Route selects enemy domain for battle")
	check(not expedition.begin_battle("ossuary")["ok"], "Cannot enter the same node twice")
	check(not expedition.finish_battle("ongoing")["ok"], "Cannot grant reward for unfinished battle")
	var restored = Session.new(repo)
	check(restored.snapshot()["phase"] == Session.PHASE_BATTLE and restored.snapshot()["route_id"] == "ossuary", "Pending encounter survives process restart")
	check(restored.resume_pending_battle()["ok"], "Interrupted encounter may restart without reward")
	check(restored.finish_battle("victory")["ok"], "First victory advances into reward phase")
	check(not restored.finish_battle("victory")["ok"], "Repeated result cannot duplicate rewards")
	state = restored.snapshot()
	check(state["phase"] == Session.PHASE_REWARD, "Pending reward remains visible")
	check(Array(state["reward_ids"]).size() == 2, "Two real reward choices are offered")
	check(not restored.claim_reward("missing")["ok"], "Reject unoffered reward")
	var prior_deck: Array[String] = restored.battle_deck()
	var reward_id := str(state["reward_ids"][0])
	var replaced := str(state["replacement_id"])
	check(restored.claim_reward(reward_id)["ok"], "Chosen reward is applied")
	var after_deck: Array[String] = restored.battle_deck()
	check(after_deck.size() == 20 and Catalog.validate_deck(after_deck, "forest").is_empty(), "Reward maintains canonical 20-card legal deck")
	check(after_deck.count(reward_id) == prior_deck.count(reward_id) + 1 and after_deck.count(replaced) == prior_deck.count(replaced) - 1, "Reward swaps one real card")
	check(not restored.claim_reward(reward_id)["ok"], "Cannot receive the same reward twice")
	check(restored.snapshot()["stage"] == 1 and restored.routes().size() == 2, "Claim unlocks second map choice")
	var after_restart = Session.new(repo)
	check(after_restart.battle_deck() == after_deck, "Modified deck persists after restart")
	check(after_restart.begin_battle("forge")["ok"], "Next route starts a Forge opponent")
	check(after_restart.snapshot()["enemy_domain"] == "forge", "Second route changes opposing domain")
	check(after_restart.finish_battle("victory")["ok"], "Second victory completes expedition")
	check(after_restart.snapshot()["phase"] == Session.PHASE_COMPLETE and after_restart.snapshot()["victories"] == 2, "Two wins close progression")
	check(not after_restart.finish_battle("victory")["ok"], "Final victory cannot duplicate progression")
	check(Session.new(repo).snapshot()["phase"] == Session.PHASE_COMPLETE, "Completion is persistent")
	check(after_restart.new_run("forest")["ok"], "An explicit new run resets progression")
	check(after_restart.snapshot()["stage"] == 0 and after_restart.snapshot()["victories"] == 0, "New run clears stage and wins")

	for domain in ["forest", "crypt", "tower", "forge"]:
		check(after_restart.new_run(domain)["ok"], "Domain can start expedition: %s" % domain)
		var options := after_restart.routes()
		check(options.size() == 2, "Two routes on first map: %s" % domain)
		check(after_restart.begin_battle(str(options[0]["id"]))["ok"], "Valid route starts for domain: %s" % domain)
		check(after_restart.snapshot()["domain"] == domain and after_restart.battle_deck().size() == 20, "Canonical deck remains assigned to domain: %s" % domain)
		check(after_restart.finish_battle("victory")["ok"], "Victory creates rewards for domain: %s" % domain)
		check(Array(after_restart.snapshot()["reward_ids"]).size() == 2, "Two valid rewards exist for domain: %s" % domain)

	repo.delete(Session.SAVE_SLOT)
	print("Expedition session checks: %d failures" % failures)
	quit(1 if failures else 0)
