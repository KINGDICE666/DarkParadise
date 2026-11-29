#define PVE_MISSION_MIN_WAVE 3
#define PVE_MISSION_CHANCE 45
#define PVE_MISSION_REWARD_BASE 40
#define PVE_MISSION_REWARD_PER_WAVE 8
#define PVE_MISSION_FUND_REWARD 100
#define PVE_RELAY_ACTIVATION_TIME (8 SECONDS)
#define PVE_SCOUT_BRUTE_MOD 0.5

/datum/pve_mission
	abstract_type = /datum/pve_mission
	var/title
	var/description
	var/min_wave = PVE_MISSION_MIN_WAVE
	var/list/atom/movable/mission_atoms = list()

/datum/pve_mission/Destroy(force)
	for(var/atom/movable/thing as anything in mission_atoms)
		UnregisterSignal(thing, list(COMSIG_QDELETING, COMSIG_MOVABLE_MOVED, COMSIG_LIVING_DEATH))
		cleanup_atom(thing)
	mission_atoms = null
	return ..()

/datum/pve_mission/proc/start(datum/game_mode/pve/mode, turf/spot)
	return FALSE

/datum/pve_mission/proc/status_text()
	return title

/datum/pve_mission/proc/track(atom/movable/thing)
	mission_atoms += thing
	RegisterSignal(thing, COMSIG_QDELETING, PROC_REF(on_atom_deleted))

/datum/pve_mission/proc/on_atom_deleted(atom/movable/source)
	SIGNAL_HANDLER
	mission_atoms -= source

/datum/pve_mission/proc/cleanup_atom(atom/movable/thing)
	qdel(thing)

/datum/pve_mission/proc/release_atoms()
	for(var/atom/movable/thing as anything in mission_atoms)
		UnregisterSignal(thing, list(COMSIG_QDELETING, COMSIG_MOVABLE_MOVED, COMSIG_LIVING_DEATH))
	mission_atoms.Cut()

/datum/pve_mission/proc/succeed(datum/game_mode/pve/mode)
	release_atoms()
	mode.finish_mission(TRUE)

/datum/pve_mission/proc/fail(datum/game_mode/pve/mode)
	mode.finish_mission(FALSE)

/datum/pve_mission/cargo
	title = "Груз в поле"
	description = "в дальней части поля упал контейнер с оружием. Дотащите его в лагерь."

/datum/pve_mission/cargo/start(datum/game_mode/pve/mode, turf/spot)
	var/obj/structure/closet/crate/pve_cargo/crate = new(spot)
	track(crate)
	RegisterSignal(crate, COMSIG_MOVABLE_MOVED, PROC_REF(on_crate_moved))
	new /obj/effect/temp_visual/small_smoke/halfsecond(spot)
	playsound(spot, 'sound/effects/explosion_distant.ogg', 60, TRUE)
	return TRUE

/datum/pve_mission/cargo/proc/on_crate_moved(atom/movable/source)
	SIGNAL_HANDLER
	if(istype(get_area(source), /area/pve/base))
		succeed(get_pve_mode())

/datum/pve_mission/relay
	title = "Ретранслятор"
	description = "в поле развернули ретранслятор связи. Доберитесь до него и включите — штаб пришлёт заход штурмовика."

/datum/pve_mission/relay/start(datum/game_mode/pve/mode, turf/spot)
	var/obj/structure/pve_relay/relay = new(spot)
	relay.mission = src
	track(relay)
	return TRUE

/datum/pve_mission/relay/succeed(datum/game_mode/pve/mode)
	mode.cas_charges++
	mode.broadcast(span_boldnotice("Связь со штабом восстановлена: команде выделен заход штурмовика."))
	return ..()

/datum/pve_mission/scout
	title = "Раненый разведчик"
	description = "в поле лежит раненый разведчик. Донесите его до медбея, пока твари его не добили."

/datum/pve_mission/scout/start(datum/game_mode/pve/mode, turf/spot)
	var/mob/living/carbon/human/scout = new(spot)
	var/datum/outfit/pve/outfit = new
	outfit.equip(scout)
	scout.physiology.brute_mod *= PVE_SCOUT_BRUTE_MOD
	ADD_TRAIT(scout, TRAIT_KNOCKEDOUT, UID())
	scout.update_stat()
	track(scout)
	RegisterSignal(scout, COMSIG_MOVABLE_MOVED, PROC_REF(on_scout_moved))
	RegisterSignal(scout, COMSIG_LIVING_DEATH, PROC_REF(on_scout_death))
	return TRUE

/datum/pve_mission/scout/proc/on_scout_moved(mob/living/carbon/human/source)
	SIGNAL_HANDLER
	if(!istype(get_area(source), /area/pve/base/medbay))
		return
	REMOVE_TRAIT(source, TRAIT_KNOCKEDOUT, UID())
	source.update_stat()
	source.visible_message(span_notice("[source.declent_ru(NOMINATIVE)] приходит в себя и докладывает о передвижениях тварей."))
	QDEL_IN(source, 5 SECONDS)
	succeed(get_pve_mode())

/datum/pve_mission/scout/proc/on_scout_death(mob/living/carbon/human/source, gibbed)
	SIGNAL_HANDLER
	var/datum/game_mode/pve/mode = get_pve_mode()
	release_atoms()
	QDEL_IN(source, 10 SECONDS)
	mode?.broadcast(span_warning("Разведчик погиб."))
	fail(mode)

/datum/game_mode/pve/proc/roll_mission()
	if(wave < PVE_MISSION_MIN_WAVE || is_boss_wave(wave) || !prob(PVE_MISSION_CHANCE))
		return
	var/middle_x = round((base_edge_x + nest_edge_x) / 2)
	var/list/turf/spots = list()
	for(var/turf/tile as anything in drop_turfs)
		if(tile.x >= middle_x && !tile.is_blocked_turf())
			spots += tile
	if(!length(spots))
		return
	var/list/options = list()
	for(var/datum/pve_mission/mission_type as anything in valid_subtypesof(/datum/pve_mission))
		if(initial(mission_type.min_wave) <= wave)
			options += mission_type
	var/mission_type = pick(options)
	var/datum/pve_mission/new_mission = new mission_type
	if(!new_mission.start(src, pick(spots)))
		qdel(new_mission)
		return
	mission = new_mission
	broadcast(span_boldnotice("Задание «[mission.title]»: [mission.description] Награда — каждому и в фонд команды."), 'sound/misc/notice3.ogg')

/datum/game_mode/pve/proc/finish_mission(success)
	if(!mission)
		return
	var/datum/pve_mission/old_mission = mission
	mission = null
	if(success && !finished)
		var/reward = PVE_MISSION_REWARD_BASE + wave * PVE_MISSION_REWARD_PER_WAVE
		for(var/account_key in player_accounts)
			var/datum/pve_account/account = player_accounts[account_key]
			account.add_credits(reward)
		team_fund += PVE_MISSION_FUND_REWARD
		broadcast(span_boldnotice("Задание «[old_mission.title]» выполнено! Каждый получает [reward] кредитов, в фонд команды — [PVE_MISSION_FUND_REWARD]."), 'sound/misc/notice2.ogg')
	else if(!finished)
		broadcast(span_warning("Задание «[old_mission.title]» провалено."))
	qdel(old_mission)

/obj/structure/closet/crate/pve_cargo
	name = "weapon cargo"
	desc = "Тяжёлый контейнер с оружием, сброшенный штабом. Дотащите его в лагерь."
	icon_state = "weaponcrate"

/obj/structure/closet/crate/pve_cargo/get_ru_names()
	return alist(
		NOMINATIVE = "контейнер с оружием",
		GENITIVE = "контейнера с оружием",
		DATIVE = "контейнеру с оружием",
		ACCUSATIVE = "контейнер с оружием",
		INSTRUMENTAL = "контейнером с оружием",
		PREPOSITIONAL = "контейнере с оружием",
	)

/obj/structure/closet/crate/pve_cargo/populate_contents()
	var/static/list/cargo_loot = list(
		/obj/item/gun/projectile/automatic/ak814 = 2,
		/obj/item/gun/projectile/shotgun/automatic/combat = 2,
		/obj/item/gun/energy/laser = 3,
		/obj/item/gun/projectile/automatic/smg/wt550 = 3,
		/obj/item/gun_module/under/gun/grenade_launcher = 1,
		/obj/item/gun_module/rail/scope/x4 = 2,
		/obj/item/grenade/frag = 3,
		/obj/item/pve_deployable/mine = 3,
		/obj/item/ammo_box/a40mm/pve = 2,
	)
	for(var/i in 1 to 3)
		var/loot_type = pickweight(cargo_loot)
		new loot_type(src)

/obj/structure/pve_relay
	name = "field relay"
	desc = "Ретранслятор связи со штабом. Если его включить, штаб выделит заход штурмовика. Включение занимает несколько секунд."
	icon = 'icons/obj/hand_of_god_structures.dmi'
	icon_state = "conduit-blue"
	anchored = TRUE
	density = TRUE
	max_integrity = 200
	light_range = 2
	light_color = "#7fd4ff"
	var/datum/pve_mission/relay/mission
	var/activating = FALSE

/obj/structure/pve_relay/get_ru_names()
	return alist(
		NOMINATIVE = "полевой ретранслятор",
		GENITIVE = "полевого ретранслятора",
		DATIVE = "полевому ретранслятору",
		ACCUSATIVE = "полевой ретранслятор",
		INSTRUMENTAL = "полевым ретранслятором",
		PREPOSITIONAL = "полевом ретрансляторе",
	)

/obj/structure/pve_relay/Destroy()
	mission = null
	return ..()

/obj/structure/pve_relay/attack_hand(mob/living/user)
	if(..())
		return TRUE
	if(!mission || activating || IS_PVE_ENEMY(user))
		return TRUE
	activating = TRUE
	balloon_alert(user, "включение...")
	var/success = do_after(user, PVE_RELAY_ACTIVATION_TIME, src)
	activating = FALSE
	if(!success || !mission)
		return TRUE
	playsound(src, 'sound/machines/twobeep_high.ogg', 60, TRUE)
	var/datum/pve_mission/relay/relay_mission = mission
	mission = null
	relay_mission.succeed(get_pve_mode())
	QDEL_IN(src, 3 SECONDS)
	return TRUE

#undef PVE_MISSION_MIN_WAVE
#undef PVE_MISSION_CHANCE
#undef PVE_MISSION_REWARD_BASE
#undef PVE_MISSION_REWARD_PER_WAVE
#undef PVE_MISSION_FUND_REWARD
#undef PVE_RELAY_ACTIVATION_TIME
#undef PVE_SCOUT_BRUTE_MOD
