#define PVE_MEDIC_AURA_RANGE 3
#define PVE_MEDIC_AURA_HEAL 1.5
#define PVE_GUARDIAN_DAMAGE_MOD 0.7
#define PVE_SMARTGUNNER_PLAYERS_PER_SLOT 4
#define PVE_ORDER_RANGE 7
#define PVE_ORDER_DURATION (12 SECONDS)
#define PVE_ORDER_COOLDOWN (45 SECONDS)
#define PVE_ORDER_HOLD_MOD 0.75
#define PVE_ORDER_RALLY_HEAL 15
#define PVE_RALLY_POINT_COOLDOWN (20 SECONDS)
#define PVE_RALLY_MARKER_DURATION (90 SECONDS)

/datum/pve_class
	var/id
	var/title
	var/description
	var/obj/item/emblem
	var/list/kit = list()
	var/list/discounts = list()
	var/bounty_multiplier = 1
	var/max_slots = 0
	var/players_per_slot = 0

/datum/pve_class/proc/slots_for(player_count)
	if(players_per_slot)
		return max(1, round(player_count / players_per_slot))
	return max_slots

/datum/pve_class/proc/get_price_multiplier(category)
	return discounts[category] || 1

/datum/pve_class/proc/equip(mob/living/carbon/human/player)
	for(var/item_path in kit)
		for(var/i in 1 to (kit[item_path] || 1))
			var/obj/item/item = new item_path(get_turf(player))
			if(!player.equip_to_appropriate_slot(item) && !player.put_in_hands(item))
				player.equip_or_collect(item, ITEM_SLOT_BACK)
	apply_perks(player)

/datum/pve_class/proc/apply_perks(mob/living/carbon/human/player)
	return

/datum/pve_class/proc/class_process(mob/living/carbon/human/player, list/mob/living/carbon/human/allies)
	return

/datum/pve_class/proc/radial_choice()
	var/datum/radial_menu_choice/choice = new
	choice.image = image(initial(emblem.icon), initial(emblem.icon_state))
	choice.name = title
	choice.info = description
	return choice

/datum/pve_class/assault
	id = PVE_CLASS_ASSAULT
	title = "Штурмовик"
	description = "Передовая линия обороны. Пистолет, бронежилет и шлем с самого начала, скидка 25% на оружие, модули и патроны, доступ к карабину М-90 и пулемёту L6."
	emblem = /obj/item/gun/projectile/automatic/m90
	kit = list(
		/obj/item/clothing/suit/armor/vest = 1,
		/obj/item/clothing/head/helmet = 1,
		/obj/item/gun/projectile/automatic/pistol = 1,
		/obj/item/ammo_box/magazine/m10mm = 2,
		/obj/item/kitchen/knife/combat = 1,
	)
	discounts = list(
		PVE_CATEGORY_WEAPONS = 0.75,
		PVE_CATEGORY_ATTACHMENTS = 0.75,
		PVE_CATEGORY_AMMO = 0.75,
	)

/datum/pve_class/medic
	id = PVE_CLASS_MEDIC
	title = "Медик"
	description = "Держит команду на ногах. Рядом с медиком союзники постепенно лечатся, с собой компактный дефибриллятор и паразитоцид. За лечение союзников и каждого поднятого в бою — премия. Медикаменты на 40% дешевле, доступен медицинский лучемёт."
	emblem = /obj/item/storage/firstaid/regular
	kit = list(
		/obj/item/clothing/glasses/hud/health = 1,
		/obj/item/defibrillator/compact/loaded = 1,
		/obj/item/pve_parasiticide = 2,
		/obj/item/storage/firstaid/regular = 1,
		/obj/item/gun/energy/laser/retro = 1,
		/obj/item/stack/medical/bruise_pack/advanced = 1,
	)
	discounts = list(
		PVE_CATEGORY_MEDICINE = 0.6,
	)

/datum/pve_class/medic/class_process(mob/living/carbon/human/player, list/mob/living/carbon/human/allies)
	var/datum/game_mode/pve/mode = get_pve_mode()
	for(var/mob/living/carbon/human/ally as anything in allies)
		if(ally == player || ally.stat == DEAD || get_dist(ally, player) > PVE_MEDIC_AURA_RANGE)
			continue
		var/damage_before = ally.getBruteLoss() + ally.getFireLoss()
		if(!damage_before)
			continue
		ally.heal_overall_damage(PVE_MEDIC_AURA_HEAL, PVE_MEDIC_AURA_HEAL)
		mode?.reward_heal(player, ally, damage_before - ally.getBruteLoss() - ally.getFireLoss())
		if(prob(25))
			new /obj/effect/temp_visual/heal(get_turf(ally), "#80F5FF")

/datum/pve_class/engineer
	id = PVE_CLASS_ENGINEER
	title = "Инженер"
	description = "Строит оборону. Сооружения на 35% дешевле и разворачиваются мгновенно, только инженер покупает турели и миномёт. Сваркой быстро чинит Маяк и турели."
	emblem = /obj/item/storage/toolbox/mechanical
	kit = list(
		/obj/item/storage/belt/utility/full = 1,
		/obj/item/clothing/glasses/welding = 1,
		/obj/item/gun/projectile/shotgun/riot/buckshot = 1,
		/obj/item/pve_deployable/barricade = 2,
		/obj/item/stack/sheet/metal/fifty = 1,
	)
	discounts = list(
		PVE_CATEGORY_STRUCTURES = 0.65,
	)

/datum/pve_class/marksman
	id = PVE_CLASS_MARKSMAN
	title = "Стрелок"
	description = "Убивает издалека. Винтовка Мосина с обоймами, на 30% больше кредитов за убийства, модули оружия на 30% дешевле, доступ к снайперской винтовке и тепловизору."
	emblem = /obj/item/gun/projectile/automatic/sniper_rifle
	kit = list(
		/obj/item/gun/projectile/shotgun/boltaction = 1,
		/obj/item/ammo_box/speedloader/a762 = 3,
		/obj/item/flashlight/seclite = 1,
	)
	discounts = list(
		PVE_CATEGORY_ATTACHMENTS = 0.7,
		PVE_CATEGORY_AMMO = 0.8,
	)
	bounty_multiplier = 1.3

/datum/pve_class/guardian
	id = PVE_CLASS_GUARDIAN
	title = "Защитник"
	description = "Держит проход в рукопашной. Антибунтовая броня, щит и клеймор, получает на 30% меньше урона, броня дешевле на 30%, доступ к огнемёту."
	emblem = /obj/item/shield/riot
	kit = list(
		/obj/item/clothing/suit/armor/riot = 1,
		/obj/item/clothing/head/helmet/riot = 1,
		/obj/item/shield/riot = 1,
		/obj/item/melee/claymore = 1,
	)
	discounts = list(
		PVE_CATEGORY_ARMOR = 0.7,
	)

/datum/pve_class/guardian/apply_perks(mob/living/carbon/human/player)
	player.physiology.brute_mod *= PVE_GUARDIAN_DAMAGE_MOD
	player.physiology.burn_mod *= PVE_GUARDIAN_DAMAGE_MOD

/datum/pve_class/smartgunner
	id = PVE_CLASS_SMARTGUNNER
	title = "Смартганнер"
	description = "Огневая опора отряда. Смартган с системой «свой-чужой»: пули проходят сквозь союзников, можно стрелять через строй. Один на каждых четырёх бойцов, ленты на 20% дешевле."
	emblem = /obj/item/gun/projectile/automatic/l6_saw
	kit = list(
		/obj/item/clothing/suit/armor/vest = 1,
		/obj/item/clothing/head/helmet = 1,
		/obj/item/gun/projectile/automatic/l6_saw/pve_smartgun = 1,
	)
	discounts = list(
		PVE_CATEGORY_AMMO = 0.8,
	)
	players_per_slot = PVE_SMARTGUNNER_PLAYERS_PER_SLOT

/datum/pve_class/leader
	id = PVE_CLASS_LEADER
	title = "Командир отряда"
	description = "Один на команду. Отдаёт приказы всем бойцам рядом: «Держать позицию», «Вперёд», «Сомкнуть ряды», ставит точку сбора и распоряжается фондом команды. Носит детектор движения и лазерный целеуказатель для авиаудара, поддержка штаба на 20% дешевле."
	emblem = /obj/item/binoculars
	kit = list(
		/obj/item/clothing/suit/armor/vest = 1,
		/obj/item/clothing/head/helmet = 1,
		/obj/item/gun/projectile/automatic/pistol = 1,
		/obj/item/ammo_box/magazine/m10mm = 2,
		/obj/item/pve_motion_detector = 1,
		/obj/item/binoculars/range/pve_designator = 1,
	)
	discounts = list(
		PVE_CATEGORY_SUPPORT = 0.8,
	)
	max_slots = 1

/datum/pve_class/leader/apply_perks(mob/living/carbon/human/player)
	for(var/order_type in subtypesof(/datum/action/cooldown/pve_order))
		var/datum/action/cooldown/pve_order/order = new order_type(player)
		order.Grant(player)
	var/datum/action/cooldown/pve_rally_point/rally_point = new(player)
	rally_point.Grant(player)

/datum/action/cooldown/pve_rally_point
	name = "Точка сбора"
	desc = "Отмечает ваше место жёлтым огнём, который видят все бойцы, и сообщает о нём команде."
	button_icon = /obj/item/flashlight/flare::icon
	button_icon_state = /obj/item/flashlight/flare::icon_state
	cooldown_time = PVE_RALLY_POINT_COOLDOWN

/datum/action/cooldown/pve_rally_point/Activate(atom/target)
	var/datum/game_mode/pve/mode = get_pve_mode()
	var/mob/living/leader = owner
	if(!mode || !istype(leader) || leader.stat != CONSCIOUS || leader.z != mode.arena_z)
		return FALSE
	mode.set_rally_marker(get_turf(leader), leader)
	StartCooldown()
	return TRUE

/obj/effect/pve_rally_marker
	name = "rally point"
	desc = "Точка сбора, отмеченная командиром отряда."
	icon = 'icons/obj/weapons/guns/projectiles.dmi'
	icon_state = "laser_target3"
	color = "#ffd040"
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT
	layer = ABOVE_MOB_LAYER
	light_range = 4
	light_power = 2
	light_color = "#ffd040"

/obj/effect/pve_rally_marker/Initialize(mapload)
	. = ..()
	QDEL_IN(src, PVE_RALLY_MARKER_DURATION)

/datum/action/cooldown/pve_order
	abstract_type = /datum/action/cooldown/pve_order
	cooldown_time = PVE_ORDER_COOLDOWN
	shared_cooldown = MOB_SHARED_COOLDOWN_1
	var/shout

/datum/action/cooldown/pve_order/Activate(atom/target)
	var/datum/game_mode/pve/mode = get_pve_mode()
	var/mob/living/carbon/human/leader = owner
	if(!mode || !istype(leader) || leader.stat != CONSCIOUS)
		return FALSE
	leader.say(shout, forced = "pve order")
	for(var/mob/living/carbon/human/ally as anything in mode.living_players())
		if(get_dist(ally, leader) <= PVE_ORDER_RANGE)
			apply_order(ally)
	StartCooldown()
	return TRUE

/datum/action/cooldown/pve_order/proc/apply_order(mob/living/carbon/human/ally)
	return

/datum/action/cooldown/pve_order/hold
	name = "Приказ: держать позицию"
	desc = "Бойцы рядом с вами получают на четверть меньше урона в течение 12 секунд."
	button_icon = /obj/item/shield/riot::icon
	button_icon_state = /obj/item/shield/riot::icon_state
	shout = "Держать позицию!"

/datum/action/cooldown/pve_order/hold/apply_order(mob/living/carbon/human/ally)
	ally.apply_status_effect(/datum/status_effect/pve_order/hold)

/datum/action/cooldown/pve_order/move
	name = "Приказ: вперёд"
	desc = "Бойцы рядом с вами бегают быстрее в течение 12 секунд."
	button_icon = /obj/item/clothing/shoes/jackboots::icon
	button_icon_state = /obj/item/clothing/shoes/jackboots::icon_state
	shout = "Вперёд, вперёд!"

/datum/action/cooldown/pve_order/move/apply_order(mob/living/carbon/human/ally)
	ally.apply_status_effect(/datum/status_effect/pve_order/move)

/datum/action/cooldown/pve_order/rally
	name = "Приказ: сомкнуть ряды"
	desc = "Бойцы рядом с вами поднимаются на ноги и немного залечивают раны."
	button_icon = /obj/item/storage/firstaid/regular::icon
	button_icon_state = /obj/item/storage/firstaid/regular::icon_state
	shout = "Сомкнуть ряды! Подъём!"

/datum/action/cooldown/pve_order/rally/apply_order(mob/living/carbon/human/ally)
	ally.heal_overall_damage(PVE_ORDER_RALLY_HEAL, PVE_ORDER_RALLY_HEAL)
	ally.SetStunned(0)
	ally.SetWeakened(0)
	ally.SetKnockdown(0)
	new /obj/effect/temp_visual/heal(get_turf(ally), "#ffd040")

/datum/status_effect/pve_order
	abstract_type = /datum/status_effect/pve_order
	duration = PVE_ORDER_DURATION
	status_type = STATUS_EFFECT_REFRESH
	alert_type = null

/datum/status_effect/pve_order/hold
	id = "pve_order_hold"

/datum/status_effect/pve_order/hold/on_apply()
	var/mob/living/carbon/human/ally = owner
	if(!istype(ally))
		return FALSE
	ally.physiology.brute_mod *= PVE_ORDER_HOLD_MOD
	ally.physiology.burn_mod *= PVE_ORDER_HOLD_MOD
	ally.add_filter("pve_order_hold", 2, outline_filter(1, "#7fd4ff"))
	return TRUE

/datum/status_effect/pve_order/hold/on_remove()
	var/mob/living/carbon/human/ally = owner
	ally.physiology.brute_mod /= PVE_ORDER_HOLD_MOD
	ally.physiology.burn_mod /= PVE_ORDER_HOLD_MOD
	ally.remove_filter("pve_order_hold")

/datum/status_effect/pve_order/move
	id = "pve_order_move"

/datum/status_effect/pve_order/move/on_apply()
	owner.add_movespeed_modifier(/datum/movespeed_modifier/pve_order_move)
	return TRUE

/datum/status_effect/pve_order/move/on_remove()
	owner.remove_movespeed_modifier(/datum/movespeed_modifier/pve_order_move)

/datum/movespeed_modifier/pve_order_move
	multiplicative_slowdown = -0.35

#undef PVE_MEDIC_AURA_RANGE
#undef PVE_MEDIC_AURA_HEAL
#undef PVE_GUARDIAN_DAMAGE_MOD
#undef PVE_SMARTGUNNER_PLAYERS_PER_SLOT
#undef PVE_ORDER_RANGE
#undef PVE_ORDER_DURATION
#undef PVE_ORDER_COOLDOWN
#undef PVE_ORDER_HOLD_MOD
#undef PVE_ORDER_RALLY_HEAL
#undef PVE_RALLY_POINT_COOLDOWN
#undef PVE_RALLY_MARKER_DURATION

/datum/outfit/pve
	name = "PvE Defender"
	uniform = /obj/item/clothing/under/solgov/forest
	shoes = /obj/item/clothing/shoes/jackboots
	back = /obj/item/storage/backpack
	id = /obj/item/card/id
	l_pocket = /obj/item/flashlight
	backpack_contents = list(/obj/item/stack/medical/bruise_pack = 1)

/datum/outfit/pve/pre_equip(mob/living/carbon/human/human, visualsOnly = FALSE)
	. = ..()
	human.dna.species.before_equip_job(SSjobs.GetJob(JOB_TITLE_CIVILIAN), human, visualsOnly)

/datum/outfit/pve/post_equip(mob/living/carbon/human/human, visualsOnly = FALSE)
	. = ..()
	if(visualsOnly)
		return
	human.dna.species.after_equip_job(SSjobs.GetJob(JOB_TITLE_CIVILIAN), human, visualsOnly)
	var/obj/item/card/id/card = human.wear_id
	if(istype(card))
		card.registered_name = human.real_name
		card.assignment = "Защитник Маяка"
		card.update_label()
	var/datum/game_mode/pve/mode = get_pve_mode()
	if(!mode)
		return
	if(human.z != mode.arena_z)
		human.forceMove(pick(mode.player_spawns))
	mode.register_player(human)
