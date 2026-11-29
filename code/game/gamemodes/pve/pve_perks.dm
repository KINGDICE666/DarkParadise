#define PVE_PERK_OPTIONS 3
#define PVE_PERK_VOTE_TIME (25 SECONDS)
#define PVE_PERK_HEALTH 20
#define PVE_PERK_DAMAGE_MOD 0.9
#define PVE_PERK_CORE_INTEGRITY 600
#define PVE_PERK_REINFORCEMENT_DELAY (60 SECONDS)

/datum/pve_perk
	abstract_type = /datum/pve_perk
	var/title
	var/description
	var/atom/emblem

/datum/pve_perk/proc/on_gain(datum/game_mode/pve/mode)
	for(var/account_key in mode.player_accounts)
		var/datum/pve_account/account = mode.player_accounts[account_key]
		var/mob/living/carbon/human/body = account.get_body()
		if(ishuman(body))
			apply_to_body(body)

/datum/pve_perk/proc/apply_to_body(mob/living/carbon/human/body)
	return

/datum/pve_perk/proc/radial_choice()
	var/datum/radial_menu_choice/choice = new
	choice.image = image(initial(emblem.icon), initial(emblem.icon_state))
	choice.name = title
	choice.info = description
	return choice

/datum/pve_perk/rations
	title = "Усиленные пайки"
	description = "+20 к максимальному здоровью всей команды."
	emblem = /obj/structure/closet/crate/freezer/pve_rations

/datum/pve_perk/rations/apply_to_body(mob/living/carbon/human/body)
	body.adjust_max_health(PVE_PERK_HEALTH)

/datum/pve_perk/plating
	title = "Бронепластины"
	description = "Вся команда получает на 10% меньше урона."
	emblem = /obj/item/clothing/suit/armor/vest

/datum/pve_perk/plating/apply_to_body(mob/living/carbon/human/body)
	body.physiology.brute_mod *= PVE_PERK_DAMAGE_MOD
	body.physiology.burn_mod *= PVE_PERK_DAMAGE_MOD

/datum/pve_perk/bounty
	title = "Охотничья выучка"
	description = "+15% кредитов за каждое убийство."
	emblem = /obj/item/pve_credit_chip

/datum/pve_perk/fortified_beacon
	title = "Укреплённый Маяк"
	description = "Маяк навсегда получает 600 прочности."
	emblem = /obj/structure/pve_core

/datum/pve_perk/fortified_beacon/on_gain(datum/game_mode/pve/mode)
	if(!mode.core)
		return
	mode.core.modify_max_integrity(mode.core.max_integrity + PVE_PERK_CORE_INTEGRITY)
	mode.core.repair_damage(PVE_PERK_CORE_INTEGRITY)

/datum/pve_perk/squadron
	title = "Звено штурмовиков"
	description = "В начале каждой волны команда бесплатно получает заход штурмовика."
	emblem = /obj/item/binoculars/range/pve_designator

/datum/pve_perk/generous_supply
	title = "Щедрое снабжение"
	description = "Капсулы снабжения падают на поле вдвое чаще."
	emblem = /obj/structure/closet/crate/pve_ammo

/datum/pve_perk/field_hospital
	title = "Полевые госпитали"
	description = "Между волнами раны затягиваются где угодно, а не только в зоне отдыха и медбее."
	emblem = /obj/item/storage/firstaid/regular

/datum/pve_perk/reinforcements
	title = "Быстрое подкрепление"
	description = "Павшие возвращаются в строй через минуту, не дожидаясь конца волны."
	emblem = /obj/item/card/id

/datum/game_mode/pve/proc/has_perk(perk_type)
	return !!perks[perk_type]

/datum/game_mode/pve/proc/start_perk_vote()
	var/list/available = valid_subtypesof(/datum/pve_perk) - perks
	if(!length(available))
		return
	perk_options = list()
	for(var/i in 1 to min(PVE_PERK_OPTIONS, length(available)))
		perk_options += pick_n_take(available)
	perk_votes = list()
	var/list/choices = list()
	for(var/perk_type in perk_options)
		var/datum/pve_perk/perk = new perk_type
		choices["[perk_type]"] = perk.radial_choice()
		qdel(perk)
	broadcast(span_boldannounceic("Штаб предлагает командную награду! Голосуйте в появившемся меню, у вас [PVE_PERK_VOTE_TIME / (1 SECONDS)] секунд."), 'sound/misc/notice2.ogg')
	for(var/mob/living/carbon/human/player as anything in living_players())
		var/datum/pve_account/account = get_account(player)
		if(account && player.client)
			INVOKE_ASYNC(src, PROC_REF(ask_perk_vote), account, player, choices)
	perk_vote_timer = addtimer(CALLBACK(src, PROC_REF(resolve_perk_vote)), PVE_PERK_VOTE_TIME, TIMER_STOPPABLE)

/datum/game_mode/pve/proc/ask_perk_vote(datum/pve_account/account, mob/living/carbon/human/player, list/choices)
	var/picked = show_radial_menu(player, player, choices, require_near = FALSE)
	var/perk_type = text2path(picked)
	if(perk_type && (perk_type in perk_options))
		perk_votes[account] = perk_type

/datum/game_mode/pve/proc/resolve_perk_vote()
	perk_vote_timer = null
	if(!length(perk_options) || finished)
		return
	var/list/tally = list()
	for(var/datum/pve_account/account as anything in perk_votes)
		tally[perk_votes[account]]++
	var/best_score = 0
	var/list/leaders = list()
	for(var/perk_type in perk_options)
		var/score = tally[perk_type] || 0
		if(score > best_score)
			best_score = score
			leaders = list(perk_type)
		else if(score == best_score)
			leaders += perk_type
	perk_options = null
	perk_votes = null
	grant_perk(pick(leaders))

/datum/game_mode/pve/proc/grant_perk(perk_type)
	var/datum/pve_perk/perk = new perk_type
	perks[perk_type] = perk
	perk.on_gain(src)
	banner(uppertext(perk.title), "#80d0ff")
	broadcast(span_boldnotice("Командная награда — «[perk.title]»: [perk.description]"))

/datum/game_mode/pve/proc/apply_perks(mob/living/carbon/human/body)
	for(var/perk_type in perks)
		var/datum/pve_perk/perk = perks[perk_type]
		perk.apply_to_body(body)

/datum/game_mode/pve/proc/schedule_reinforcement(datum/pve_account/account)
	addtimer(CALLBACK(src, PROC_REF(reinforce), account), PVE_PERK_REINFORCEMENT_DELAY)

/datum/game_mode/pve/proc/reinforce(datum/pve_account/account)
	if(finished || QDELETED(account) || !wave_active)
		return
	var/mob/living/body = account.get_body()
	if(istype(body) && body.stat != DEAD && body.z == arena_z)
		return
	if(respawn_player(account))
		broadcast(span_notice("[account.player_name] возвращается в строй с подкреплением."))

#undef PVE_PERK_OPTIONS
#undef PVE_PERK_VOTE_TIME
#undef PVE_PERK_HEALTH
#undef PVE_PERK_DAMAGE_MOD
#undef PVE_PERK_CORE_INTEGRITY
#undef PVE_PERK_REINFORCEMENT_DELAY
