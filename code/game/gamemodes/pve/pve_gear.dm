#define PVE_MOTION_RANGE 7
#define PVE_MOTION_SCAN_INTERVAL (2 SECONDS)
#define PVE_CAS_DELAY (5 SECONDS)
#define PVE_CAS_LENGTH 7
#define PVE_CAS_DAMAGE 100
#define PVE_CAS_FRIENDLY_DAMAGE 35
#define PVE_HEAVY_ORDNANCE_BOSS_FACTOR 0.35
#define PVE_MORTAR_DAMAGE 60
#define PVE_MORTAR_FRIENDLY_DAMAGE 30
#define PVE_ORDNANCE_WEED_DAMAGE 60
#define PVE_PARASITICIDE_TIME (4 SECONDS)
#define PVE_GRENADE_DAMAGE 50
#define PVE_GRENADE_FRIENDLY_DAMAGE 20
#define PVE_PARASITICIDE_TOXIN 15

/obj/projectile/bullet/pve_iff
	damage = 20

/obj/projectile/bullet/pve_iff/prehit(atom/target)
	. = ..()
	nodamage = isliving(target) && !IS_PVE_ENEMY(target)
	forcedodge = nodamage

/obj/projectile/bullet/pve_iff/on_hit(atom/target, blocked = 0, hit_zone)
	if(isliving(target) && !IS_PVE_ENEMY(target))
		return -1
	return ..()

/obj/projectile/bullet/pve_iff/heavy
	damage = 35
	icon_state = "red_laser"

/obj/projectile/bullet/pve_iff/smartgun
	damage = 25

/obj/item/ammo_casing/a762x51/pve_smartgun
	projectile_type = /obj/projectile/bullet/pve_iff/smartgun

/obj/item/ammo_box/magazine/l6saw/pve_smartgun
	gun_name = "смартгана"
	ammo_type = /obj/item/ammo_casing/a762x51/pve_smartgun

/obj/item/gun/projectile/automatic/l6_saw/pve_smartgun
	name = "IFF smartgun"
	desc = "Тяжёлый пулемёт с системой «свой-чужой». Пули проходят сквозь союзников, поэтому стрелять можно прямо через строй. Принимает только ленты смартгана."
	color = "#c8d8b0"
	mag_type = /obj/item/ammo_box/magazine/l6saw/pve_smartgun

/obj/item/gun/projectile/automatic/l6_saw/pve_smartgun/get_ru_names()
	return alist(
		NOMINATIVE = "смартган",
		GENITIVE = "смартгана",
		DATIVE = "смартгану",
		ACCUSATIVE = "смартган",
		INSTRUMENTAL = "смартганом",
		PREPOSITIONAL = "смартгане",
	)

/obj/item/pve_motion_detector
	name = "motion detector"
	desc = "Портативный детектор движения. Включённый, раз в пару секунд отмечает тварей, которые двигаются в семи шагах от вас. Замерших на месте не видит. Работает в руке, на поясе или в кармане."
	icon = 'icons/obj/device.dmi'
	icon_state = "motion0"
	w_class = WEIGHT_CLASS_SMALL
	slot_flags = ITEM_SLOT_BELT
	var/active = FALSE
	COOLDOWN_DECLARE(scan_cooldown)

/obj/item/pve_motion_detector/get_ru_names()
	return alist(
		NOMINATIVE = "детектор движения",
		GENITIVE = "детектора движения",
		DATIVE = "детектору движения",
		ACCUSATIVE = "детектор движения",
		INSTRUMENTAL = "детектором движения",
		PREPOSITIONAL = "детекторе движения",
	)

/obj/item/pve_motion_detector/Destroy()
	STOP_PROCESSING(SSobj, src)
	return ..()

/obj/item/pve_motion_detector/attack_self(mob/user)
	active = !active
	if(active)
		START_PROCESSING(SSobj, src)
	else
		STOP_PROCESSING(SSobj, src)
	update_icon(UPDATE_ICON_STATE)
	playsound(src, 'sound/machines/twobeep.ogg', 30, TRUE)
	balloon_alert(user, active ? "детектор включён" : "детектор выключен")

/obj/item/pve_motion_detector/update_icon_state()
	icon_state = active ? "motion3" : "motion0"

/obj/item/pve_motion_detector/process(seconds_per_tick)
	if(!COOLDOWN_FINISHED(src, scan_cooldown))
		return
	COOLDOWN_START(src, scan_cooldown, PVE_MOTION_SCAN_INTERVAL)
	var/mob/living/holder = loc
	if(!istype(holder) || holder.stat != CONSCIOUS || !holder.client)
		return
	var/contacts = 0
	for(var/mob/living/creature in range(PVE_MOTION_RANGE, holder))
		if(!IS_PVE_ENEMY(creature) || creature.stat == DEAD || world.time - creature.l_move_time > PVE_MOTION_SCAN_INTERVAL)
			continue
		new /obj/effect/temp_visual/sonar_ping/pve_motion(holder.loc, holder, creature)
		contacts++
	if(contacts)
		playsound(holder, 'sound/effects/ping_hit.ogg', min(20 + contacts * 5, 60), FALSE, SHORT_RANGE_SOUND_EXTRARANGE)

/obj/effect/temp_visual/sonar_ping/pve_motion
	duration = 1.5 SECONDS

/obj/effect/temp_visual/sonar_ping/pve_motion/Initialize(mapload, mob/living/looker, mob/living/creature)
	. = ..()
	if(. == INITIALIZE_HINT_QDEL)
		return
	animate(modsuit_image, alpha = 0, time = duration)

/obj/item/binoculars/range/pve_designator
	name = "laser designator"
	desc = "Бинокль с лазерным целеуказателем. В режиме целеуказания наводит заход штурмовика на отмеченную точку — заходы покупаются в штабе. В режиме измерения даёт координаты для миномёта."
	cooldown_duration = 15 SECONDS
	calculate_delay = 3 SECONDS

/obj/item/binoculars/range/pve_designator/get_ru_names()
	return alist(
		NOMINATIVE = "лазерный целеуказатель",
		GENITIVE = "лазерного целеуказателя",
		DATIVE = "лазерному целеуказателю",
		ACCUSATIVE = "лазерный целеуказатель",
		INSTRUMENTAL = "лазерным целеуказателем",
		PREPOSITIONAL = "лазерном целеуказателе",
	)

/obj/item/binoculars/range/pve_designator/Initialize(mapload)
	. = ..()
	select_mode()

/obj/item/binoculars/range/pve_designator/on_target_selected(turf/location, mob/user)
	. = ..()
	var/datum/game_mode/pve/mode = get_pve_mode()
	mode?.call_air_strike(location, user)

/obj/effect/overlay/temp/blinking_laser/pve_air_strike
	effect_duration = PVE_CAS_DELAY

/datum/game_mode/pve/proc/call_air_strike(turf/target, mob/user)
	if(target.z != arena_z || !wave_active)
		user.balloon_alert(user, "штурмовик ждёт волны")
		return FALSE
	if(!cas_charges)
		user.balloon_alert(user, "нет заходов — закажите в штабе")
		return FALSE
	cas_charges--
	new /obj/effect/overlay/temp/blinking_laser/pve_air_strike(target)
	broadcast(span_boldannounceic("[user.real_name] наводит штурмовик! Всем отойти от красной метки!"), 'sound/effects/alert.ogg')
	addtimer(CALLBACK(src, PROC_REF(air_strike_run), target, WEAKREF(user.mind), pick(NORTH, EAST)), PVE_CAS_DELAY)
	return TRUE

/datum/game_mode/pve/proc/air_strike_run(turf/center, datum/weakref/caller_mind, strafe_dir)
	if(finished)
		return
	playsound(center, 'sound/effects/explosion_distant.ogg', 100, TRUE, 15)
	var/turf/start = center
	for(var/i in 1 to round(PVE_CAS_LENGTH / 2))
		start = get_step(start, REVERSE_DIR(strafe_dir)) || start
	var/turf/impact = start
	for(var/i in 1 to PVE_CAS_LENGTH)
		addtimer(CALLBACK(GLOBAL_PROC, GLOBAL_PROC_REF(pve_heavy_impact), impact, caller_mind, PVE_CAS_DAMAGE, PVE_CAS_FRIENDLY_DAMAGE, 1), i)
		impact = get_step(impact, strafe_dir) || impact

/proc/pve_heavy_impact(turf/impact, datum/weakref/caller_mind, damage, friendly_damage, radius)
	new /obj/effect/temp_visual/explosion(impact, 1, null, TRUE)
	playsound(impact, 'sound/effects/explosion1.ogg', 50, TRUE)
	for(var/obj/structure/alien/weeds/weed in range(radius, impact))
		weed.take_damage(PVE_ORDNANCE_WEED_DAMAGE, BRUTE, BOMB)
	for(var/mob/living/victim in range(radius, impact))
		if(victim.stat == DEAD)
			continue
		if(!IS_PVE_ENEMY(victim))
			victim.apply_damage(friendly_damage, BRUTE, spread_damage = TRUE)
			continue
		var/mob/living/simple_animal/hostile/pve/enemy = victim
		if(caller_mind)
			enemy.last_hitter = caller_mind
		var/dealt = damage
		if(istype(enemy, /mob/living/simple_animal/hostile/pve/boss))
			dealt *= PVE_HEAVY_ORDNANCE_BOSS_FACTOR
		enemy.apply_damage(dealt, BRUTE)

/obj/projectile/bullet/pve_grenade
	name = "40mm field grenade"
	icon_state = "bolter"
	damage = 20
	ricochets_max = 0

/obj/projectile/bullet/pve_grenade/on_hit(atom/target, blocked = 0, hit_zone)
	. = ..()
	var/mob/shooter = firer
	pve_heavy_impact(get_turf(target), ismob(shooter) && shooter.mind ? WEAKREF(shooter.mind) : null, PVE_GRENADE_DAMAGE, PVE_GRENADE_FRIENDLY_DAMAGE, 1)

/obj/item/ammo_casing/a40mm/pve
	ammo_marking = "40 мм ОФ полевой"
	extra_info = "Рвёт тварей вокруг точки попадания, не разрушая укреплений. Своих тоже задевает."
	projectile_type = /obj/projectile/bullet/pve_grenade

/obj/item/ammo_box/a40mm/pve
	ammo_type = /obj/item/ammo_casing/a40mm/pve

/obj/item/pve_parasiticide
	name = "parasiticide injector"
	desc = "Одноразовый инъектор, убивающий эмбрион улья прямо в теле носителя. Укол занимает несколько секунд и бьёт по печени."
	icon = 'icons/obj/hypo.dmi'
	icon_state = "autoinjector"
	color = "#9cff7a"
	w_class = WEIGHT_CLASS_TINY

/obj/item/pve_parasiticide/get_ru_names()
	return alist(
		NOMINATIVE = "инъектор паразитоцида",
		GENITIVE = "инъектора паразитоцида",
		DATIVE = "инъектору паразитоцида",
		ACCUSATIVE = "инъектор паразитоцида",
		INSTRUMENTAL = "инъектором паразитоцида",
		PREPOSITIONAL = "инъекторе паразитоцида",
	)

/obj/item/pve_parasiticide/interact_with_atom(atom/interacting_with, mob/living/user, list/modifiers)
	if(!ishuman(interacting_with))
		return NONE
	var/mob/living/carbon/human/patient = interacting_with
	var/obj/item/organ/internal/body_egg/pve_embryo/embryo = patient.get_int_organ(/obj/item/organ/internal/body_egg/pve_embryo)
	if(!embryo)
		balloon_alert(user, "эмбриона нет")
		return ITEM_INTERACT_BLOCKING
	if(!do_after(user, PVE_PARASITICIDE_TIME, patient) || QDELETED(embryo) || embryo.owner != patient)
		return ITEM_INTERACT_BLOCKING
	embryo.remove(patient)
	qdel(embryo)
	patient.apply_damage(PVE_PARASITICIDE_TOXIN, TOX)
	playsound(patient, 'sound/goonstation/items/hypo.ogg', 80, TRUE)
	patient.visible_message(span_notice("[user.declent_ru(NOMINATIVE)] вкалывает [patient.declent_ru(DATIVE)] паразитоцид, и эмбрион затихает."))
	qdel(src)
	return ITEM_INTERACT_SUCCESS

/obj/item/mortar_shell/pve
	name = "80mm field mortar shell"
	desc = "Облегчённый 80-мм снаряд для полевого миномёта. Рвёт тварей в радиусе двух шагов, не разрушая укреплений. Своих тоже задевает."
	icon_state = "mortar_ammo_he"
	item_state = "mortar_ammo_he"

/obj/item/mortar_shell/pve/get_ru_names()
	return alist(
		NOMINATIVE = "полевой миномётный снаряд",
		GENITIVE = "полевого миномётного снаряда",
		DATIVE = "полевому миномётному снаряду",
		ACCUSATIVE = "полевой миномётный снаряд",
		INSTRUMENTAL = "полевым миномётным снарядом",
		PREPOSITIONAL = "полевом миномётном снаряде",
	)

/obj/item/mortar_shell/pve/detonate(turf/detonate_turf, explosion_detonate = FALSE)
	. = ..()
	pve_heavy_impact(detonate_turf, null, PVE_MORTAR_DAMAGE, PVE_MORTAR_FRIENDLY_DAMAGE, 2)

#undef PVE_MOTION_RANGE
#undef PVE_MOTION_SCAN_INTERVAL
#undef PVE_CAS_DELAY
#undef PVE_CAS_LENGTH
#undef PVE_CAS_DAMAGE
#undef PVE_CAS_FRIENDLY_DAMAGE
#undef PVE_HEAVY_ORDNANCE_BOSS_FACTOR
#undef PVE_MORTAR_DAMAGE
#undef PVE_MORTAR_FRIENDLY_DAMAGE
#undef PVE_ORDNANCE_WEED_DAMAGE
#undef PVE_PARASITICIDE_TIME
#undef PVE_GRENADE_DAMAGE
#undef PVE_GRENADE_FRIENDLY_DAMAGE
#undef PVE_PARASITICIDE_TOXIN
