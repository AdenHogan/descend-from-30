extends "res://scripts/enemy_zombie_standard.gd"

# THE ROT SERVANT (round 63; owner: "work on the rot floors and rot variants"): a Servant that has gone off, on the floors that have (scripts/enemy_variants.gd: 20-13). Its numbers are its row in
# data/enemy_kinds.json (docs/ENEMY_AI_TABLE.md section 4); what it does differently:
#
#   SMELLS BLOOD   it does not need to see you. Hurt twice or worse (INJURED and below) and it comes to where you are from SMELL_RANGE away, through the dark and past any hiding place, and looks about there; the
#                  worse you are hurt the further it carries. It is walking to the smell, not chasing: it still has to see you, or find you, before it strikes - but there is no waiting it out. Treating the
#                  wound is what stops it.
#   CALLS          its cry when it does find you rouses the others from twice as far (`herd` in its row, read by EnemyMind.spotted).
#   SLOW, HARD     slower than a Servant, tougher, and its blow is 2.
#   GOES UP        what it has turned into burns: a stage of its health a second, half as fast again as a Servant.

const SMELL_RANGE := [0.0, 0.0, 200.0, 280.0, 350.0, 350.0]      # by the player's health stage: Healthy, Hurt, Injured, Wounded, Severely Wounded, Dying
const SNIFF_EVERY := 2.5                                         # how often it takes the scent again: where it walks to is never more than this out of date
const BURN_EVERY := 1.0
const HP_SCALE := 1.3
const SMELL_LINES := ["It can't see me... it can smell the blood.", "It's the blood. I need to cover this up."]

static var _told_run: String = ""                                # the player works it out once a run

var _sniff_t: float = 0.0


func _ready() -> void:
	super()
	SPEED = 32.0
	ATTACK_DAMAGE = 2
	ATTACK_WIND = 0.9
	BLOW_REST = 0.8
	max_hp = int(ceil(max_hp * HP_SCALE))
	current_hp = max_hp
	corpse_kind = "rotten"
	add_to_group("rotten")
	_sniff_t = fposmod(float(hash(spawn_key)) * 0.001, SNIFF_EVERY)        # (a floor of them does not sniff in step)


func _physics_process(delta: float) -> void:
	super(delta)
	_sniff_t -= delta
	if _sniff_t <= 0.0:
		_sniff_t = SNIFF_EVERY
		_sniff()


## Is there blood on the air, from here?
func smells_player() -> bool:
	if not is_instance_valid(player) or player.get("is_dead") == true or player.get("is_dying") == true:
		return false
	var stage: int = clampi(int(player.get("health_state")), 0, SMELL_RANGE.size() - 1)
	return absf(player.global_position.x - global_position.x) <= float(SMELL_RANGE[stage]) and absf(player.global_position.y - global_position.y) < 90.0


func _sniff() -> void:
	if is_dead or stair_mode or tutorial_scripted or state != "idle" or fire_mode != "" or on_fire or not EnemyMind.can_think(self):
		return
	if mind == "leave" or get("is_distracted") == true or not smells_player():
		return
	if mind == "search" and absf(player.global_position.x - mind_x) < 40.0:
		return                                                    # it is there already: let it look (Stealth: a searcher that lingers finds you)
	if mind == "":
		EnemyMind.tell(self, "search")
		EnemyVoice.say(self, "sniff")
		_player_works_it_out()
	EnemyMind.investigate(self, player.global_position.x)


func _player_works_it_out() -> void:
	var key := "%d/%d" % [WorldState.master_seed, WorldState.current_run]
	if _told_run == key or absf(player.global_position.x - global_position.x) > 300.0:
		return
	_told_run = key
	HUD.show_feedback(SMELL_LINES[posmod(hash(spawn_key), SMELL_LINES.size())])


func burn_tick(delta: float) -> void:
	if is_dead:
		return
	_burn_acc += delta
	if _burn_acc >= BURN_EVERY:
		_burn_acc = 0.0
		current_hp -= 1
		if current_hp <= 0:
			_die()
