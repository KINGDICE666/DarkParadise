#define PVE_ENEMY_SMASH_COOLDOWN (1 SECONDS)
#define PVE_ENEMY_STUCK_TIME (40 SECONDS)
#define PVE_ELITE_HEALTH_MULT 2.2
#define PVE_ELITE_DAMAGE_MULT 1.4
#define PVE_ELITE_BOUNTY_MULT 3
#define PVE_BOMBER_DAMAGE 30
#define PVE_BOMBER_OBJ_DAMAGE 90
#define PVE_SHAMAN_HEAL 15
#define PVE_SHAMAN_RANGE 5
#define PVE_CHARGE_DAMAGE 30
#define PVE_CHARGE_RANGE 8
#define PVE_TREASURE_ESCAPE_TIME (45 SECONDS)
#define PVE_CARRIER_BROOD 3
#define PVE_STALKER_REVEAL_RANGE 2
#define PVE_STALKER_HIDDEN_ALPHA 35
#define PVE_STALKER_REVEAL_TIME (3 SECONDS)
#define PVE_HOWLER_RANGE 5
#define PVE_HOWLER_COOLDOWN (7 SECONDS)
#define PVE_RALLY_DURATION (6 SECONDS)
#define PVE_RALLY_DAMAGE_MULT 1.4
#define PVE_ACID_BLOOD_CHANCE 40
#define PVE_ACID_BLOOD_DAMAGE 8
#define PVE_POUNCE_RANGE 4
#define PVE_POUNCE_COOLDOWN (6 SECONDS)
#define PVE_POUNCE_DAMAGE 15
#define PVE_BOILER_DELAY (2 SECONDS)
#define PVE_BOILER_DAMAGE 22
#define PVE_BOILER_OBJ_DAMAGE 45
#define PVE_CRUSHER_CHARGE_RANGE 6
#define PVE_SCREECH_RANGE 7
#define PVE_DARK_REGEN_FRACTION 0.025
#define PVE_DARK_LIGHTING_ALPHA 128
#define PVE_DARK_LUMCOUNT 0.3
#define PVE_GRAB_CHANCE 25
#define PVE_SLOW_DURATION (2 SECONDS)
#define PVE_PACK_RANGE 3
#define PVE_PACK_BONUS 2
#define PVE_PACK_MAX_MATES 3
#define PVE_FOG_CLOUD_DURATION (6 SECONDS)
#define PVE_FOG_CLOUD_TOXIN 4
#define PVE_VEIL_DURATION (5 SECONDS)
#define PVE_VEIL_DAMAGE_MOD 0.5
#define PVE_GOLEM_SHARDS 2
#define PVE_WRAITH_BLINK_RANGE 3
#define PVE_WRAITH_BLINK_COOLDOWN (6 SECONDS)
#define PVE_BRUTE_ENRAGE_FRACTION 0.5
#define PVE_LASHER_PULL 3
#define PVE_WEED_REGEN_FRACTION 0.02
#define PVE_HUGGER_HELMET_BLOCK_CHANCE 50
#define PVE_EMBRYO_GESTATION (150 SECONDS)
#define PVE_EMBRYO_BURST_DAMAGE 60
#define PVE_LARVA_GROW_TIME (30 SECONDS)
#define PVE_HIVE_CARRIER_HUGGERS 3
#define PVE_HIVE_CARRIER_THROW_RANGE 5
#define PVE_HIVE_CARRIER_COOLDOWN (10 SECONDS)
#define PVE_CAPTURE_CHANCE 35
#define PVE_CAPTURE_DRAG_DELAY 7
#define PVE_CAPTURE_TIMEOUT (90 SECONDS)
#define PVE_EVOLVE_RETRY (10 SECONDS)

/mob/living/simple_animal/hostile/pve
	abstract_type = /mob/living/simple_animal/hostile/pve
	name = "fog spawn"
	desc = "Тварь, выползшая из красного тумана."
	faction = list(PVE_FACTION_ENEMY)
	maxHealth = 40
	health = 40
	melee_damage_lower = 8
	melee_damage_upper = 8
	obj_damage = 20
	move_to_delay = 4
	speed = 0
	AI_delay_max = 0 SECONDS
	vision_range = 8
	aggro_vision_range = 10
	robust_searching = TRUE
	stat_attack = UNCONSCIOUS
	wander = FALSE
	dodging = FALSE
	environment_smash = ENVIRONMENT_SMASH_STRUCTURES | ENVIRONMENT_SMASH_WALLS
	lose_patience_timeout = 15 SECONDS
	atmos_requirements = list("min_oxy" = 0, "max_oxy" = 0, "min_tox" = 0, "max_tox" = 0, "min_co2" = 0, "max_co2" = 0, "min_n2" = 0, "max_n2" = 0)
	unsuitable_atmos_damage = 0
	sentience_type = SENTIENCE_BOSS
	wanted_objects = list(/obj/structure/pve_core)
	attacktext = "рвёт"
	attack_sound = 'sound/weapons/bite.ogg'
	speak_emote = list("рычит")
	var/bounty = 5
	var/spawn_cost = 1
	var/unlock_wave = 1
	var/spawn_weight = 0
	var/group_size = 1
	var/brood = PVE_BROOD_FOG
	var/acid_blood = FALSE
	var/charging = FALSE
	var/charge_damage = PVE_CHARGE_DAMAGE
	var/charge_knockback = 3
	var/elite = FALSE
	var/list/evolve_into
	var/evolve_time = 0
	var/evolve_timer
	var/last_hit_melee = FALSE
	var/datum/weakref/last_hitter
	var/turf/last_turf
	var/last_activity = 0
	COOLDOWN_DECLARE(smash_cooldown)

/mob/living/simple_animal/hostile/pve/Initialize(mapload)
	. = ..()
	last_activity = world.time

/mob/living/simple_animal/hostile/pve/Destroy()
	deltimer(evolve_timer)
	last_hitter = null
	last_turf = null
	return ..()

/mob/living/simple_animal/hostile/pve/examine(mob/user)
	. = ..()
	if(elite)
		. += span_warning("Элитная особь: крепче, сильнее и ценнее обычных.")

/mob/living/simple_animal/hostile/pve/proc/get_mode()
	var/datum/game_mode/pve/mode = SSticker.mode
	return istype(mode) ? mode : null

/mob/living/simple_animal/hostile/pve/proc/apply_scaling(health_multiplier, damage_multiplier, speed_multiplier)
	maxHealth = round(maxHealth * health_multiplier)
	health = maxHealth
	melee_damage_lower = round(melee_damage_lower * damage_multiplier)
	melee_damage_upper = round(melee_damage_upper * damage_multiplier)
	move_to_delay = max(1, move_to_delay * speed_multiplier)

/mob/living/simple_animal/hostile/pve/proc/schedule_evolution(delay = evolve_time)
	if(length(evolve_into) && delay)
		evolve_timer = addtimer(CALLBACK(src, PROC_REF(evolve)), delay, TIMER_STOPPABLE)

/mob/living/simple_animal/hostile/pve/proc/can_evolve()
	return stat != DEAD && !charging

/mob/living/simple_animal/hostile/pve/proc/evolve()
	evolve_timer = null
	var/datum/game_mode/pve/mode = get_mode()
	if(stat == DEAD || !mode || mode.finished || !mode.wave_active)
		return
	if(!can_evolve())
		schedule_evolution(PVE_EVOLVE_RETRY)
		return
	var/list/options = list()
	for(var/mob/living/simple_animal/hostile/pve/form as anything in evolve_into)
		if(initial(form.unlock_wave) <= mode.wave)
			options += form
	if(!length(options))
		return
	var/health_fraction = health / maxHealth
	var/mob/living/simple_animal/hostile/pve/evolved = mode.spawn_enemy(pick(options), get_turf(src))
	evolved.adjustHealth(evolved.maxHealth * (1 - health_fraction))
	evolved.visible_message(span_danger("[DECLENT_RU_CAP(src, NOMINATIVE)] корчится и перерождается в [evolved.declent_ru(ACCUSATIVE)]!"))
	playsound(evolved, 'sound/effects/blobattack.ogg', 70, TRUE)
	qdel(src)

/mob/living/simple_animal/hostile/pve/proc/make_elite()
	elite = TRUE
	apply_scaling(PVE_ELITE_HEALTH_MULT, PVE_ELITE_DAMAGE_MULT, 1)
	bounty *= PVE_ELITE_BOUNTY_MULT
	transform = transform.Scale(1.15)
	add_filter("pve_elite", 2, outline_filter(1, "#ffcc33"))

/mob/living/simple_animal/hostile/pve/ListTargets()
	. = ..()
	var/datum/game_mode/pve/mode = get_mode()
	if(mode?.core && mode.core.z == z)
		. += mode.core

/mob/living/simple_animal/hostile/pve/handle_automated_action()
	. = ..()
	if(!. || stat)
		return
	if(loc != last_turf || (target && targets_from.Adjacent(target)))
		last_turf = loc
		last_activity = world.time
	else if(world.time > last_activity + PVE_ENEMY_STUCK_TIME)
		unstuck()
		return
	if(!ismob(target))
		FindTarget()
	if(health < maxHealth && (locate(/obj/structure/alien/weeds) in loc))
		adjustHealth(-maxHealth * PVE_WEED_REGEN_FRACTION)
	if(brood == PVE_BROOD_FOG && health < maxHealth && in_darkness())
		adjustHealth(-maxHealth * PVE_DARK_REGEN_FRACTION)
		if(prob(30))
			new /obj/effect/temp_visual/heal(get_turf(src), "#6a1030")

/mob/living/simple_animal/hostile/pve/proc/in_darkness()
	var/turf/current_turf = get_turf(src)
	var/area/current_area = get_area(src)
	if(!current_turf || current_area.base_lighting_alpha >= PVE_DARK_LIGHTING_ALPHA)
		return FALSE
	return current_turf.get_lumcount() < PVE_DARK_LUMCOUNT

/mob/living/simple_animal/hostile/pve/proc/unstuck()
	last_activity = world.time
	var/datum/game_mode/pve/mode = get_mode()
	if(!length(mode?.enemy_spawns))
		return
	lose_target()
	forceMove(pick(mode.enemy_spawns))

/mob/living/simple_animal/hostile/pve/Goto(target, delay, minimum_distance, timeout)
	var/datum/game_mode/pve/mode = get_mode()
	if(!mode?.flow_field)
		return ..()
	approaching_target = (target == src.target)
	var/glide_flag = delay > END_GLIDE_SPEED ? MOVEMENT_LOOP_IGNORE_GLIDE : NONE
	return GLOB.move_manager.add_to_loop(src, SSmovement, /datum/move_loop/has_target/dist_bound/move_to/pve_flow, MOVEMENT_DEFAULT_PRIORITY, glide_flag, mode.flow_field, delay, timeout, target, minimum_distance)

/mob/living/simple_animal/hostile/pve/Bump(atom/bumped)
	. = ..()
	if(stat || client || !COOLDOWN_FINISHED(src, smash_cooldown))
		return
	if(isobj(bumped))
		var/obj/obstacle = bumped
		if(!obstacle.density || (obstacle.resistance_flags & INDESTRUCTIBLE))
			return
	else if(!iswallturf(bumped) || istype(bumped, /turf/simulated/wall/indestructible))
		return
	COOLDOWN_START(src, smash_cooldown, PVE_ENEMY_SMASH_COOLDOWN)
	last_activity = world.time
	face_atom(bumped)
	bumped.attack_animal(src)

/mob/living/simple_animal/hostile/pve/CanAttack(atom/the_target)
	if(isliving(the_target))
		var/mob/living/victim = the_target
		if(IS_PVE_ENEMY(victim.pulledby) || istype(victim.buckled, /obj/structure/bed/nest))
			return FALSE
	return ..()

/mob/living/simple_animal/hostile/pve/projectile_allow_through(obj/projectile/projectile, border_dir)
	if(stat == DEAD)
		return ..()
	return IS_PVE_ENEMY(projectile.firer)

/mob/living/simple_animal/hostile/pve/bullet_act(obj/projectile/proj)
	note_attacker(proj.firer || proj.firer_source_atom)
	return ..()

/mob/living/simple_animal/hostile/pve/proceed_attack_results(obj/item/I, mob/living/user, params, def_zone)
	note_attacker(user, melee = TRUE)
	. = ..()
	if(acid_blood && stat != DEAD)
		splash_acid(user)

/mob/living/simple_animal/hostile/pve/proc/splash_acid(mob/living/victim)
	if(!prob(PVE_ACID_BLOOD_CHANCE) || !isliving(victim) || IS_PVE_ENEMY(victim) || !Adjacent(victim))
		return
	victim.apply_damage(PVE_ACID_BLOOD_DAMAGE, BURN, blocked = victim.run_armor_check(null, ACID))
	playsound(victim, 'sound/weapons/sear.ogg', 50, TRUE)
	victim.visible_message(
		span_danger("Кислотная кровь [declent_ru(GENITIVE)] брызжет на [victim.declent_ru(ACCUSATIVE)]!"),
		span_userdanger("Кислотная кровь [declent_ru(GENITIVE)] обжигает вас!"),
	)

/mob/living/simple_animal/hostile/pve/proc/start_charge(turf/destination)
	visible_message(span_danger("[DECLENT_RU_CAP(src, NOMINATIVE)] пригибается, готовясь к рывку!"))
	animate(src, color = "#ff4040", time = 0.4 SECONDS)
	addtimer(CALLBACK(src, PROC_REF(launch_charge), destination), 0.8 SECONDS)

/mob/living/simple_animal/hostile/pve/proc/launch_charge(turf/destination, range = PVE_CHARGE_RANGE)
	animate(src, color = initial(color), time = 0.2 SECONDS)
	if(stat)
		return
	GLOB.move_manager.stop_looping(src)
	charging = TRUE
	throw_at(destination, range, 3, src, spin = FALSE, callback = CALLBACK(src, PROC_REF(end_charge)))

/mob/living/simple_animal/hostile/pve/proc/end_charge()
	charging = FALSE

/mob/living/simple_animal/hostile/pve/throw_impact(atom/hit_atom, datum/thrownthing/throwingdatum)
	. = ..()
	if(!charging)
		return
	if(isliving(hit_atom) && !IS_PVE_ENEMY(hit_atom))
		var/mob/living/victim = hit_atom
		victim.apply_damage(charge_damage, BRUTE)
		victim.Weaken(1.5 SECONDS)
		if(charge_knockback)
			victim.throw_at(get_edge_target_turf(victim, get_dir(src, victim)), charge_knockback, 2, src)
		playsound(victim, 'sound/effects/meteorimpact.ogg', 80, TRUE)
	else if(isobj(hit_atom))
		var/obj/obstacle = hit_atom
		if(!(obstacle.resistance_flags & INDESTRUCTIBLE))
			obstacle.take_damage(obj_damage * 2, BRUTE, MELEE)

/mob/living/simple_animal/hostile/pve/proc/note_attacker(atom/attacker, melee = FALSE)
	last_hit_melee = melee
	if(istype(attacker, /obj/machinery/porta_turret/syndicate/pve))
		var/obj/machinery/porta_turret/syndicate/pve/turret = attacker
		if(turret.owner_mind)
			last_hitter = turret.owner_mind
		return
	if(!ismob(attacker))
		return
	var/mob/attacker_mob = attacker
	if(attacker_mob.mind && !IS_PVE_ENEMY(attacker_mob))
		last_hitter = WEAKREF(attacker_mob.mind)

/mob/living/simple_animal/hostile/pve/grunt
	name = "faceless"
	desc = "Сгорбленная фигура без лица. Медленно, но неумолимо бредёт к живым и вцепляется в жертву, не давая убежать."
	icon_state = "faithless"
	icon_living = "faithless"
	icon_dead = "faithless_dead"
	maxHealth = 45
	health = 45
	bounty = 8
	attacktext = "душит"
	attack_sound = 'sound/hallucinations/growl1.ogg'
	spawn_weight = 10
	evolve_time = 70 SECONDS
	evolve_into = list(/mob/living/simple_animal/hostile/pve/brute, /mob/living/simple_animal/hostile/pve/wraith, /mob/living/simple_animal/hostile/pve/shaman)

/mob/living/simple_animal/hostile/pve/grunt/AttackingTarget()
	. = ..()
	if(!. || !ishuman(target) || !prob(PVE_GRAB_CHANCE))
		return
	var/mob/living/carbon/human/victim = target
	victim.apply_status_effect(/datum/status_effect/pve_slowed)
	to_chat(victim, span_warning("[DECLENT_RU_CAP(src, NOMINATIVE)] вцепляется в вас и тянет вниз!"))

/mob/living/simple_animal/hostile/pve/grunt/get_ru_names()
	return alist(
		NOMINATIVE = "безликий",
		GENITIVE = "безликого",
		DATIVE = "безликому",
		ACCUSATIVE = "безликого",
		INSTRUMENTAL = "безликим",
		PREPOSITIONAL = "безликом",
	)

/mob/living/simple_animal/hostile/pve/runner
	name = "fog hound"
	desc = "Тощая гончая с горящими глазами. Быстрая и хрупкая, но чем больше гончих рядом, тем больнее кусает каждая."
	icon_state = "hellhound"
	icon_living = "hellhound"
	icon_dead = "hellhound_dead"
	maxHealth = 30
	health = 30
	melee_damage_lower = 6
	melee_damage_upper = 6
	move_to_delay = 2
	rapid_melee = 2
	dodging = TRUE
	bounty = 6
	attacktext = "кусает"
	unlock_wave = 2
	spawn_weight = 7
	evolve_time = 60 SECONDS
	evolve_into = list(/mob/living/simple_animal/hostile/pve/howler)

/mob/living/simple_animal/hostile/pve/runner/AttackingTarget()
	. = ..()
	if(!. || !isliving(target))
		return
	var/packmates = 0
	for(var/mob/living/simple_animal/hostile/pve/runner/mate in range(PVE_PACK_RANGE, src))
		if(mate != src && mate.stat != DEAD)
			packmates++
	if(!packmates)
		return
	var/mob/living/victim = target
	victim.apply_damage(PVE_PACK_BONUS * min(packmates, PVE_PACK_MAX_MATES), BRUTE)

/mob/living/simple_animal/hostile/pve/runner/get_ru_names()
	return alist(
		NOMINATIVE = "туманная гончая",
		GENITIVE = "туманной гончей",
		DATIVE = "туманной гончей",
		ACCUSATIVE = "туманную гончую",
		INSTRUMENTAL = "туманной гончей",
		PREPOSITIONAL = "туманной гончей",
	)

/mob/living/simple_animal/hostile/pve/bomber
	name = "bloater"
	desc = "Раздутый мешок плоти. Взрывается рядом с жертвой или после смерти, задевая и своих, и оставляет ядовитое облако — спасает противогаз."
	icon_state = "otherthing-pink"
	icon_living = "otherthing-pink"
	icon_dead = "otherthing-pink-dead"
	maxHealth = 35
	health = 35
	melee_damage_lower = 0
	melee_damage_upper = 0
	move_to_delay = 3
	bounty = 10
	del_on_death = TRUE
	var/exploded = FALSE
	spawn_cost = 2
	unlock_wave = 4
	spawn_weight = 4

/mob/living/simple_animal/hostile/pve/bomber/get_ru_names()
	return alist(
		NOMINATIVE = "пузырь",
		GENITIVE = "пузыря",
		DATIVE = "пузырю",
		ACCUSATIVE = "пузыря",
		INSTRUMENTAL = "пузырём",
		PREPOSITIONAL = "пузыре",
	)

/mob/living/simple_animal/hostile/pve/bomber/AttackingTarget()
	death()
	return TRUE

/mob/living/simple_animal/hostile/pve/bomber/death(gibbed)
	if(!exploded && stat != DEAD)
		detonate()
	return ..()

/mob/living/simple_animal/hostile/pve/bomber/proc/detonate()
	exploded = TRUE
	var/turf/center = get_turf(src)
	new /obj/effect/temp_visual/explosion(center, 1, "#c03050", TRUE)
	playsound(center, 'sound/effects/splat.ogg', 100, TRUE)
	for(var/mob/living/victim in range(1, center))
		if(victim == src || victim.stat == DEAD)
			continue
		if(IS_PVE_ENEMY(victim))
			var/mob/living/simple_animal/hostile/pve/neighbour = victim
			neighbour.last_hitter ||= last_hitter
		victim.apply_damage(PVE_BOMBER_DAMAGE, BRUTE)
	for(var/obj/structure/thing in range(1, center))
		if(!(thing.resistance_flags & INDESTRUCTIBLE))
			thing.take_damage(PVE_BOMBER_OBJ_DAMAGE, BRUTE, MELEE)
	for(var/obj/machinery/thing in range(1, center))
		if(!(thing.resistance_flags & INDESTRUCTIBLE))
			thing.take_damage(PVE_BOMBER_OBJ_DAMAGE, BRUTE, MELEE)
	new /obj/effect/pve_fog_cloud(center)

/obj/effect/pve_fog_cloud
	name = "toxic fog"
	desc = "Ядовитое облако тумана. Без противогаза в нём лучше не стоять."
	icon_state = "smoke"
	color = "#b04070"
	alpha = 180
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT
	layer = FLY_LAYER

/obj/effect/pve_fog_cloud/Initialize(mapload)
	. = ..()
	transform = transform.Scale(3)
	START_PROCESSING(SSobj, src)
	QDEL_IN(src, PVE_FOG_CLOUD_DURATION)

/obj/effect/pve_fog_cloud/Destroy()
	STOP_PROCESSING(SSobj, src)
	return ..()

/obj/effect/pve_fog_cloud/process(seconds_per_tick)
	for(var/mob/living/carbon/human/victim in range(1, src))
		if(victim.stat == DEAD || istype(victim.wear_mask, /obj/item/clothing/mask/gas))
			continue
		victim.apply_damage(PVE_FOG_CLOUD_TOXIN * seconds_per_tick, TOX)

/mob/living/simple_animal/hostile/pve/shaman
	name = "fog shaman"
	desc = "Многорукое существо, сплетающее туман. То подлечивает сородичей, то укрывает их завесой, вдвое гасящей урон. Убивайте первым."
	icon_state = "mi-go"
	icon_living = "mi-go"
	icon_dead = "mi-go-dead"
	maxHealth = 70
	health = 70
	melee_damage_lower = 5
	melee_damage_upper = 5
	bounty = 25
	retreat_distance = 4
	minimum_distance = 5
	var/veil_next = FALSE
	COOLDOWN_DECLARE(heal_cooldown)
	spawn_cost = 4
	unlock_wave = 8
	spawn_weight = 2

/mob/living/simple_animal/hostile/pve/shaman/get_ru_names()
	return alist(
		NOMINATIVE = "шаман тумана",
		GENITIVE = "шамана тумана",
		DATIVE = "шаману тумана",
		ACCUSATIVE = "шамана тумана",
		INSTRUMENTAL = "шаманом тумана",
		PREPOSITIONAL = "шамане тумана",
	)

/mob/living/simple_animal/hostile/pve/shaman/handle_automated_action()
	. = ..()
	if(!. || stat || !COOLDOWN_FINISHED(src, heal_cooldown))
		return
	COOLDOWN_START(src, heal_cooldown, 5 SECONDS)
	veil_next = !veil_next
	if(veil_next)
		cast_veil()
		return
	var/healed = FALSE
	for(var/mob/living/simple_animal/hostile/pve/kin in range(PVE_SHAMAN_RANGE, src))
		if(kin == src || kin.stat == DEAD || kin.health >= kin.maxHealth)
			continue
		kin.adjustHealth(-PVE_SHAMAN_HEAL)
		new /obj/effect/temp_visual/heal(get_turf(kin), "#ff4060")
		healed = TRUE
	if(healed)
		playsound(src, 'sound/magic/staff_healing.ogg', 40, TRUE)

/mob/living/simple_animal/hostile/pve/shaman/proc/cast_veil()
	var/veiled = FALSE
	for(var/mob/living/simple_animal/hostile/pve/kin in range(PVE_SHAMAN_RANGE, src))
		if(kin == src || kin.stat == DEAD || istype(kin, /mob/living/simple_animal/hostile/pve/boss))
			continue
		kin.apply_status_effect(/datum/status_effect/pve_veiled)
		veiled = TRUE
	if(veiled)
		visible_message(span_danger("[DECLENT_RU_CAP(src, NOMINATIVE)] окутывает сородичей завесой тумана!"))
		playsound(src, 'sound/magic/charge.ogg', 40, TRUE)

/datum/status_effect/pve_veiled
	id = "pve_veiled"
	duration = PVE_VEIL_DURATION
	status_type = STATUS_EFFECT_REFRESH
	alert_type = null
	var/list/saved_coeff

/datum/status_effect/pve_veiled/on_apply()
	var/mob/living/simple_animal/hostile/pve/enemy = owner
	if(!istype(enemy))
		return FALSE
	saved_coeff = enemy.damage_coeff
	enemy.damage_coeff = saved_coeff.Copy()
	enemy.damage_coeff[BRUTE] *= PVE_VEIL_DAMAGE_MOD
	enemy.damage_coeff[BURN] *= PVE_VEIL_DAMAGE_MOD
	enemy.add_filter("pve_veiled", 3, outline_filter(1, "#c080ff"))
	return TRUE

/datum/status_effect/pve_veiled/on_remove()
	var/mob/living/simple_animal/hostile/pve/enemy = owner
	enemy.damage_coeff = saved_coeff
	saved_coeff = null
	enemy.remove_filter("pve_veiled")

/mob/living/simple_animal/hostile/pve/armored
	name = "stone golem"
	desc = "Глыба камня, скреплённая туманом. Пули и клинки почти не берут её, а вот лазеры плавят. Разбитая, распадается на осколки."
	icon = 'icons/mob/mob.dmi'
	icon_state = "behemoth"
	icon_living = "behemoth"
	maxHealth = 140
	health = 140
	melee_damage_lower = 12
	melee_damage_upper = 12
	obj_damage = 35
	move_to_delay = 5
	bounty = 20
	del_on_death = TRUE
	deathmessage = "рассыпается грудой камней."
	attacktext = "бьёт"
	attack_sound = 'sound/weapons/punch3.ogg'
	damage_coeff = list(BRUTE = 0.35, BURN = 1.3, TOX = 1, CLONE = 1, STAMINA = 0, OXY = 0)
	spawn_cost = 3
	unlock_wave = 7
	spawn_weight = 4
	var/shards = PVE_GOLEM_SHARDS

/mob/living/simple_animal/hostile/pve/armored/get_ru_names()
	return alist(
		NOMINATIVE = "каменный голем",
		GENITIVE = "каменного голема",
		DATIVE = "каменному голему",
		ACCUSATIVE = "каменного голема",
		INSTRUMENTAL = "каменным големом",
		PREPOSITIONAL = "каменном големе",
	)

/mob/living/simple_animal/hostile/pve/armored/death(gibbed)
	var/turf/death_turf = get_turf(src)
	. = ..()
	if(!. || !death_turf || !shards)
		return
	var/datum/game_mode/pve/mode = get_mode()
	if(!mode || mode.finished)
		return
	for(var/i in 1 to shards)
		mode.add_enemy(new /mob/living/simple_animal/hostile/pve/armored/shard(death_turf))

/mob/living/simple_animal/hostile/pve/armored/shard
	name = "golem shard"
	desc = "Осколок разбитого голема, который всё ещё ползёт к живым. Пули по-прежнему вязнут в камне."
	maxHealth = 40
	health = 40
	melee_damage_lower = 6
	melee_damage_upper = 6
	obj_damage = 15
	move_to_delay = 3
	bounty = 5
	spawn_cost = 1
	spawn_weight = 0
	shards = 0

/mob/living/simple_animal/hostile/pve/armored/shard/Initialize(mapload)
	. = ..()
	transform = transform.Scale(0.6)

/mob/living/simple_animal/hostile/pve/armored/shard/get_ru_names()
	return alist(
		NOMINATIVE = "осколок голема",
		GENITIVE = "осколка голема",
		DATIVE = "осколку голема",
		ACCUSATIVE = "осколок голема",
		INSTRUMENTAL = "осколком голема",
		PREPOSITIONAL = "осколке голема",
	)

/mob/living/simple_animal/hostile/pve/wraith
	name = "wraith"
	desc = "Полупрозрачный силуэт. Энергия проходит сквозь него, но картечь и сталь рвут на клочья. Время от времени проскальзывает сквозь баррикады."
	icon = 'icons/mob/mob.dmi'
	icon_state = "floating"
	icon_living = "floating"
	alpha = 200
	maxHealth = 60
	health = 60
	melee_damage_lower = 10
	melee_damage_upper = 10
	move_to_delay = 3
	bounty = 15
	del_on_death = TRUE
	deathmessage = "растворяется в тумане."
	attacktext = "полосует"
	attack_sound = 'sound/weapons/bladeslice.ogg'
	damage_coeff = list(BRUTE = 1.3, BURN = 0.35, TOX = 1, CLONE = 1, STAMINA = 0, OXY = 0)
	spawn_cost = 2
	unlock_wave = 6
	spawn_weight = 5
	COOLDOWN_DECLARE(blink_cooldown)

/mob/living/simple_animal/hostile/pve/wraith/get_ru_names()
	return alist(
		NOMINATIVE = "призрак",
		GENITIVE = "призрака",
		DATIVE = "призраку",
		ACCUSATIVE = "призрака",
		INSTRUMENTAL = "призраком",
		PREPOSITIONAL = "призраке",
	)

/mob/living/simple_animal/hostile/pve/wraith/handle_automated_action()
	. = ..()
	if(!. || stat || !target || get_dist(src, target) <= 2 || !COOLDOWN_FINISHED(src, blink_cooldown))
		return
	var/turf/start = get_turf(src)
	var/turf/destination = start
	for(var/i in 1 to PVE_WRAITH_BLINK_RANGE)
		var/turf/next = get_step_towards(destination, target)
		if(!next || next.density || next == get_turf(target))
			break
		destination = next
	if(destination == start)
		return
	COOLDOWN_START(src, blink_cooldown, PVE_WRAITH_BLINK_COOLDOWN)
	new /obj/effect/temp_visual/guardian/phase/out(start)
	forceMove(destination)
	new /obj/effect/temp_visual/guardian/phase(destination)
	playsound(destination, 'sound/magic/blink.ogg', 40, TRUE)

/mob/living/simple_animal/hostile/pve/brute
	name = "brute"
	desc = "Огромная бронированная туша. Сносит баррикады и стены, отбрасывает ударом, а раненая впадает в ярость."
	icon = 'icons/mob/lavaland/lavaland_monsters.dmi'
	icon_state = "goliath"
	icon_living = "goliath"
	icon_dead = "goliath_dead"
	maxHealth = 180
	health = 180
	melee_damage_lower = 18
	melee_damage_upper = 18
	obj_damage = 70
	move_to_delay = 6
	bounty = 24
	move_resist = MOVE_FORCE_VERY_STRONG
	environment_smash = ENVIRONMENT_SMASH_STRUCTURES | ENVIRONMENT_SMASH_RWALLS
	attacktext = "таранит"
	attack_sound = 'sound/weapons/punch4.ogg'
	spawn_cost = 4
	unlock_wave = 6
	spawn_weight = 3
	var/enraged = FALSE

/mob/living/simple_animal/hostile/pve/brute/get_ru_names()
	return alist(
		NOMINATIVE = "громила",
		GENITIVE = "громилы",
		DATIVE = "громиле",
		ACCUSATIVE = "громилу",
		INSTRUMENTAL = "громилой",
		PREPOSITIONAL = "громиле",
	)

/mob/living/simple_animal/hostile/pve/brute/AttackingTarget()
	. = ..()
	if(!. || !isliving(target) || !prob(35))
		return
	var/mob/living/victim = target
	victim.throw_at(get_edge_target_turf(victim, get_dir(src, victim)), 2, 2, src)

/mob/living/simple_animal/hostile/pve/brute/adjustHealth(amount = 0, updating_health = TRUE, blocked = 0, damage_type = BRUTE, forced = FALSE)
	. = ..()
	if(enraged || stat || health > maxHealth * PVE_BRUTE_ENRAGE_FRACTION)
		return
	enraged = TRUE
	move_to_delay = max(2, move_to_delay - 2)
	melee_damage_lower = round(melee_damage_lower * 1.3)
	melee_damage_upper = round(melee_damage_upper * 1.3)
	add_atom_colour("#ff9090", FIXED_COLOUR_PRIORITY)
	visible_message(span_danger("[DECLENT_RU_CAP(src, NOMINATIVE)] ревёт от боли и впадает в ярость!"))
	playsound(src, 'sound/hallucinations/growl1.ogg', 80, TRUE)

/mob/living/simple_animal/hostile/pve/swarm
	name = "fog bat"
	desc = "Мелкая летучая тварь. Поодиночке безобидна, но их всегда много, а укусами они залечивают собственные раны."
	icon = 'icons/mob/bats.dmi'
	icon_state = "bat"
	icon_living = "bat"
	icon_dead = "bat_dead"
	maxHealth = 12
	health = 12
	melee_damage_lower = 3
	melee_damage_upper = 3
	obj_damage = 5
	move_to_delay = 2
	bounty = 2
	density = FALSE
	pass_flags = PASSTABLE
	mob_size = MOB_SIZE_TINY
	attacktext = "кусает"
	spawn_cost = 2
	unlock_wave = 3
	spawn_weight = 4
	group_size = 4

/mob/living/simple_animal/hostile/pve/swarm/get_ru_names()
	return alist(
		NOMINATIVE = "туманная мышь",
		GENITIVE = "туманной мыши",
		DATIVE = "туманной мыши",
		ACCUSATIVE = "туманную мышь",
		INSTRUMENTAL = "туманной мышью",
		PREPOSITIONAL = "туманной мыши",
	)

/mob/living/simple_animal/hostile/pve/swarm/AttackingTarget()
	. = ..()
	if(. && isliving(target))
		adjustHealth(-melee_damage_upper)

/mob/living/simple_animal/hostile/pve/carrier
	name = "fog carrier"
	desc = "Раздутый улей на ножках. Если его разорвать, наружу вылетит стайка туманных мышей."
	icon = 'icons/mob/lavaland/lavaland_monsters.dmi'
	icon_state = "Hivelord"
	icon_living = "Hivelord"
	icon_dead = "Hivelord_dead"
	maxHealth = 90
	health = 90
	melee_damage_lower = 7
	melee_damage_upper = 7
	move_to_delay = 5
	bounty = 14
	attacktext = "хлещет"
	spawn_cost = 3
	unlock_wave = 5
	spawn_weight = 3

/mob/living/simple_animal/hostile/pve/carrier/get_ru_names()
	return alist(
		NOMINATIVE = "носитель",
		GENITIVE = "носителя",
		DATIVE = "носителю",
		ACCUSATIVE = "носителя",
		INSTRUMENTAL = "носителем",
		PREPOSITIONAL = "носителе",
	)

/mob/living/simple_animal/hostile/pve/carrier/death(gibbed)
	. = ..()
	if(!.)
		return
	var/datum/game_mode/pve/mode = get_mode()
	if(!mode || mode.finished)
		return
	visible_message(span_danger("[DECLENT_RU_CAP(src, NOMINATIVE)] лопается, выпуская рой!"))
	for(var/i in 1 to PVE_CARRIER_BROOD)
		mode.add_enemy(new /mob/living/simple_animal/hostile/pve/swarm(get_turf(src)))

/mob/living/simple_animal/hostile/pve/stalker
	name = "stalker"
	desc = "Почти невидимая тень. Проявляется, лишь подобравшись вплотную, и первый удар из тени наносит вдвойне."
	icon = 'icons/mob/mob.dmi'
	icon_state = "shadow"
	icon_living = "shadow"
	alpha = PVE_STALKER_HIDDEN_ALPHA
	maxHealth = 55
	health = 55
	melee_damage_lower = 20
	melee_damage_upper = 20
	move_to_delay = 3
	bounty = 18
	del_on_death = TRUE
	deathmessage = "рассеивается клочьями тьмы."
	attacktext = "вспарывает"
	attack_sound = 'sound/weapons/bladeslice.ogg'
	spawn_cost = 3
	unlock_wave = 9
	spawn_weight = 3
	var/revealed = FALSE
	var/reveal_until = 0
	var/ambush_ready = TRUE

/mob/living/simple_animal/hostile/pve/stalker/get_ru_names()
	return alist(
		NOMINATIVE = "скрытень",
		GENITIVE = "скрытня",
		DATIVE = "скрытню",
		ACCUSATIVE = "скрытня",
		INSTRUMENTAL = "скрытнем",
		PREPOSITIONAL = "скрытне",
	)

/mob/living/simple_animal/hostile/pve/stalker/handle_automated_action()
	. = ..()
	if(stat)
		return
	var/near_target = target && get_dist(src, target) <= PVE_STALKER_REVEAL_RANGE
	set_revealed(near_target || world.time < reveal_until)

/mob/living/simple_animal/hostile/pve/stalker/adjustHealth(amount = 0, updating_health = TRUE, blocked = 0, damage_type = BRUTE, forced = FALSE)
	. = ..()
	if(amount > 0 && stat != DEAD)
		reveal_until = world.time + PVE_STALKER_REVEAL_TIME
		set_revealed(TRUE)

/mob/living/simple_animal/hostile/pve/stalker/proc/set_revealed(new_revealed)
	if(revealed == new_revealed)
		return
	revealed = new_revealed
	if(!revealed)
		ambush_ready = TRUE
	animate(src, alpha = revealed ? 255 : PVE_STALKER_HIDDEN_ALPHA, time = 0.5 SECONDS)

/mob/living/simple_animal/hostile/pve/stalker/AttackingTarget()
	var/ambush = ambush_ready
	. = ..()
	if(!. || !ambush || !isliving(target))
		return
	ambush_ready = FALSE
	var/mob/living/victim = target
	victim.apply_damage(melee_damage_upper, BRUTE)
	victim.visible_message(span_danger("[DECLENT_RU_CAP(src, NOMINATIVE)] бьёт [victim.declent_ru(ACCUSATIVE)] из тени!"))

/mob/living/simple_animal/hostile/pve/howler
	name = "howler"
	desc = "Вожак стаи. Его вой приводит сородичей в бешенство — бейте его первым."
	icon_state = "hellhoundgreater"
	icon_living = "hellhoundgreater"
	maxHealth = 110
	health = 110
	melee_damage_lower = 12
	melee_damage_upper = 12
	bounty = 22
	del_on_death = TRUE
	deathmessage = "издаёт последний вой и обращается в пепел."
	spawn_cost = 4
	unlock_wave = 11
	spawn_weight = 2
	COOLDOWN_DECLARE(howl_cooldown)

/mob/living/simple_animal/hostile/pve/howler/get_ru_names()
	return alist(
		NOMINATIVE = "вожак",
		GENITIVE = "вожака",
		DATIVE = "вожаку",
		ACCUSATIVE = "вожака",
		INSTRUMENTAL = "вожаком",
		PREPOSITIONAL = "вожаке",
	)

/mob/living/simple_animal/hostile/pve/howler/handle_automated_action()
	. = ..()
	if(!. || stat || !target || !COOLDOWN_FINISHED(src, howl_cooldown))
		return
	COOLDOWN_START(src, howl_cooldown, PVE_HOWLER_COOLDOWN)
	visible_message(span_danger("[DECLENT_RU_CAP(src, NOMINATIVE)] протяжно воет!"))
	playsound(src, 'sound/hallucinations/growl1.ogg', 80, TRUE)
	for(var/mob/living/simple_animal/hostile/pve/kin in range(PVE_HOWLER_RANGE, src))
		if(kin.stat != DEAD && !istype(kin, /mob/living/simple_animal/hostile/pve/boss))
			kin.apply_status_effect(/datum/status_effect/pve_rallied)

/datum/status_effect/pve_slowed
	id = "pve_slowed"
	duration = PVE_SLOW_DURATION
	status_type = STATUS_EFFECT_REFRESH
	alert_type = null

/datum/status_effect/pve_slowed/on_apply()
	owner.add_movespeed_modifier(/datum/movespeed_modifier/pve_slowed)
	return TRUE

/datum/status_effect/pve_slowed/on_remove()
	owner.remove_movespeed_modifier(/datum/movespeed_modifier/pve_slowed)

/datum/movespeed_modifier/pve_slowed
	multiplicative_slowdown = 1.5

/mob/living/simple_animal/hostile/pve/lasher
	name = "lasher"
	desc = "Тварь с длинными теневыми щупальцами. Хватает защитника издалека и выдёргивает из-за укрытия прямо к себе."
	icon = 'icons/mob/mob.dmi'
	icon_state = "summoner"
	icon_living = "summoner"
	maxHealth = 60
	health = 60
	melee_damage_lower = 6
	melee_damage_upper = 6
	bounty = 16
	ranged = TRUE
	projectiletype = /obj/projectile/pve_enemy/tendril
	projectilesound = 'sound/weapons/whip.ogg'
	ranged_message = "выбрасывает щупальце"
	ranged_cooldown_time = 7 SECONDS
	ranged_distance = 6
	retreat_distance = 3
	minimum_distance = 4
	check_friendly_fire = TRUE
	del_on_death = TRUE
	deathmessage = "распадается клочьями тени."
	attacktext = "хлещет"
	attack_sound = 'sound/weapons/whip.ogg'
	spawn_cost = 3
	unlock_wave = 5
	spawn_weight = 4

/mob/living/simple_animal/hostile/pve/lasher/get_ru_names()
	return alist(
		NOMINATIVE = "хлыстун",
		GENITIVE = "хлыстуна",
		DATIVE = "хлыстуну",
		ACCUSATIVE = "хлыстуна",
		INSTRUMENTAL = "хлыстуном",
		PREPOSITIONAL = "хлыстуне",
	)

/datum/status_effect/pve_rallied
	id = "pve_rallied"
	duration = PVE_RALLY_DURATION
	status_type = STATUS_EFFECT_REFRESH
	alert_type = null
	var/bonus_lower = 0
	var/bonus_upper = 0

/datum/status_effect/pve_rallied/on_apply()
	var/mob/living/simple_animal/hostile/pve/enemy = owner
	if(!istype(enemy))
		return FALSE
	bonus_lower = round(enemy.melee_damage_lower * (PVE_RALLY_DAMAGE_MULT - 1))
	bonus_upper = round(enemy.melee_damage_upper * (PVE_RALLY_DAMAGE_MULT - 1))
	enemy.melee_damage_lower += bonus_lower
	enemy.melee_damage_upper += bonus_upper
	enemy.add_filter("pve_rallied", 3, outline_filter(1, "#ff3030"))
	return TRUE

/datum/status_effect/pve_rallied/on_remove()
	var/mob/living/simple_animal/hostile/pve/enemy = owner
	enemy.melee_damage_lower -= bonus_lower
	enemy.melee_damage_upper -= bonus_upper
	enemy.remove_filter("pve_rallied")

/mob/living/simple_animal/hostile/pve/hive
	abstract_type = /mob/living/simple_animal/hostile/pve/hive
	name = "xenomorph"
	desc = "Хитиновая тварь из улья. Кровь у неё — едкая кислота."
	icon = 'icons/mob/alien.dmi'
	brood = PVE_BROOD_HIVE
	acid_blood = TRUE
	attacktext = "полосует"
	attack_sound = 'sound/weapons/bladeslice.ogg'
	speak_emote = list("шипит")
	deathmessage = "издаёт предсмертный визг."
	death_sound = 'sound/voice/hiss6.ogg'

/mob/living/simple_animal/hostile/pve/hive/drone
	name = "drone"
	desc = "Рабочая особь улья. Поодиночке слаба, но улей не жалеет трутней. Упавших защитников утаскивает в гнездо. Кровь — кислота, рукопашной лучше избегать."
	icon_state = "aliend_running"
	icon_living = "aliend_running"
	icon_dead = "aliend_dead"
	bounty = 8
	spawn_weight = 10
	evolve_time = 60 SECONDS
	evolve_into = list(/mob/living/simple_animal/hostile/pve/hive/spitter, /mob/living/simple_animal/hostile/pve/stalker/lurker, /mob/living/simple_animal/hostile/pve/hive/crusher)
	var/mob/living/carbon/human/captive
	var/capture_until = 0

/mob/living/simple_animal/hostile/pve/hive/drone/get_ru_names()
	return alist(
		NOMINATIVE = "трутень",
		GENITIVE = "трутня",
		DATIVE = "трутню",
		ACCUSATIVE = "трутня",
		INSTRUMENTAL = "трутнем",
		PREPOSITIONAL = "трутне",
	)

/mob/living/simple_animal/hostile/pve/hive/drone/Destroy()
	release_captive()
	return ..()

/mob/living/simple_animal/hostile/pve/hive/drone/death(gibbed)
	release_captive()
	return ..()

/mob/living/simple_animal/hostile/pve/hive/drone/AttackingTarget()
	if(!captive && ishuman(target))
		var/mob/living/carbon/human/victim = target
		if(victim.stat == UNCONSCIOUS && !victim.buckled && !victim.pulledby && prob(PVE_CAPTURE_CHANCE) && start_capture(victim))
			return TRUE
	return ..()

/mob/living/simple_animal/hostile/pve/hive/drone/can_evolve()
	return !captive && ..()

/mob/living/simple_animal/hostile/pve/hive/drone/handle_automated_action()
	if(!captive)
		return ..()
	if(stat || pulling != captive || world.time > capture_until)
		release_captive()
		return ..()
	if(istype(get_area(src), /area/pve/nest))
		cocoon_captive()
	return TRUE

/mob/living/simple_animal/hostile/pve/hive/drone/proc/start_capture(mob/living/carbon/human/victim)
	var/datum/game_mode/pve/mode = get_mode()
	if(!mode?.nest_flow || !start_pulling(victim, supress_message = TRUE))
		return FALSE
	captive = victim
	capture_until = world.time + PVE_CAPTURE_TIMEOUT
	RegisterSignal(victim, COMSIG_QDELETING, PROC_REF(on_captive_deleted))
	lose_target()
	visible_message(span_danger("[DECLENT_RU_CAP(src, NOMINATIVE)] хватает [victim.declent_ru(ACCUSATIVE)] и тащит к гнезду!"))
	mode.broadcast(span_userdanger("Трутень утаскивает [victim.real_name] в гнездо! Отбейте, пока не поздно!"), 'sound/voice/hiss5.ogg')
	GLOB.move_manager.add_to_loop(src, SSmovement, /datum/move_loop/has_target/dist_bound/move_to/pve_flow, MOVEMENT_DEFAULT_PRIORITY, NONE, mode.nest_flow, PVE_CAPTURE_DRAG_DELAY, PVE_CAPTURE_TIMEOUT, pick(mode.enemy_spawns), 0)
	return TRUE

/mob/living/simple_animal/hostile/pve/hive/drone/proc/on_captive_deleted(datum/source)
	SIGNAL_HANDLER
	release_captive()

/mob/living/simple_animal/hostile/pve/hive/drone/proc/release_captive()
	if(!captive)
		return
	UnregisterSignal(captive, COMSIG_QDELETING)
	if(pulling == captive)
		stop_pulling()
	captive = null
	GLOB.move_manager.stop_looping(src)

/mob/living/simple_animal/hostile/pve/hive/drone/proc/cocoon_captive()
	var/mob/living/carbon/human/victim = captive
	var/turf/cocoon_turf = get_turf(victim)
	release_captive()
	var/obj/structure/bed/nest/cocoon = new(cocoon_turf)
	if(!cocoon.buckle_mob(victim, force = TRUE))
		qdel(cocoon)
		return
	if(!victim.get_int_organ(/obj/item/organ/internal/body_egg/pve_embryo))
		var/obj/item/organ/internal/body_egg/pve_embryo/embryo = new
		embryo.insert(victim)
	playsound(cocoon_turf, 'sound/creatures/alien/xeno_resin_build2.ogg', 80, TRUE)
	var/datum/game_mode/pve/mode = get_mode()
	mode?.broadcast(span_userdanger("[victim.real_name] замурован в гнезде, и в него уже подсадили эмбрион! Прорвитесь и вытащите его из смолы."))

/mob/living/simple_animal/hostile/pve/hive/runner
	name = "runner"
	desc = "Мелкая и очень быстрая особь. Налетает стаей и рвёт в клочья."
	icon_state = "aliend_running"
	icon_living = "aliend_running"
	icon_dead = "aliend_dead"
	color = "#ffb59e"
	maxHealth = 28
	health = 28
	melee_damage_lower = 5
	melee_damage_upper = 5
	move_to_delay = 2
	rapid_melee = 2
	dodging = TRUE
	bounty = 6
	unlock_wave = 2
	spawn_weight = 7
	evolve_time = 60 SECONDS
	evolve_into = list(/mob/living/simple_animal/hostile/pve/stalker/lurker)

/mob/living/simple_animal/hostile/pve/hive/runner/Initialize(mapload)
	. = ..()
	transform = transform.Scale(0.8)

/mob/living/simple_animal/hostile/pve/hive/runner/get_ru_names()
	return alist(
		NOMINATIVE = "бегун",
		GENITIVE = "бегуна",
		DATIVE = "бегуну",
		ACCUSATIVE = "бегуна",
		INSTRUMENTAL = "бегуном",
		PREPOSITIONAL = "бегуне",
	)

/mob/living/simple_animal/hostile/pve/hive/spitter
	name = "spitter"
	desc = "Вытянутая особь с раздутым зобом. Держится на расстоянии и плюётся кислотой."
	icon_state = "aliens_running"
	icon_living = "aliens_running"
	icon_dead = "aliens_dead"
	melee_damage_lower = 5
	melee_damage_upper = 5
	bounty = 12
	ranged = TRUE
	projectiletype = /obj/projectile/pve_enemy/spit
	projectilesound = 'sound/effects/splat.ogg'
	ranged_message = "плюётся кислотой"
	ranged_cooldown_time = 2.5 SECONDS
	ranged_distance = 7
	retreat_distance = 2
	minimum_distance = 4
	check_friendly_fire = TRUE
	spawn_cost = 2
	unlock_wave = 3
	spawn_weight = 5

/mob/living/simple_animal/hostile/pve/hive/spitter/get_ru_names()
	return alist(
		NOMINATIVE = "плевун",
		GENITIVE = "плевуна",
		DATIVE = "плевуну",
		ACCUSATIVE = "плевуна",
		INSTRUMENTAL = "плевуном",
		PREPOSITIONAL = "плевуне",
	)

/mob/living/simple_animal/hostile/pve/hive/boiler
	name = "boiler"
	desc = "Раздутая особь-артиллерия. Издалека накрывает укрепления сгустками кислоты — следите за метками на земле."
	icon_state = "aliens_running"
	icon_living = "aliens_running"
	icon_dead = "aliens_dead"
	color = "#d4ff7a"
	maxHealth = 80
	health = 80
	melee_damage_lower = 4
	melee_damage_upper = 4
	move_to_delay = 5
	bounty = 22
	ranged = TRUE
	ranged_message = "выплёвывает сгусток кислоты"
	ranged_cooldown_time = 8 SECONDS
	ranged_distance = 10
	retreat_distance = 5
	minimum_distance = 7
	light_range = 2
	light_color = "#a0ff40"
	spawn_cost = 4
	unlock_wave = 9
	spawn_weight = 3

/mob/living/simple_animal/hostile/pve/hive/boiler/Initialize(mapload)
	. = ..()
	transform = transform.Scale(1.2)

/mob/living/simple_animal/hostile/pve/hive/boiler/get_ru_names()
	return alist(
		NOMINATIVE = "бойлер",
		GENITIVE = "бойлера",
		DATIVE = "бойлеру",
		ACCUSATIVE = "бойлера",
		INSTRUMENTAL = "бойлером",
		PREPOSITIONAL = "бойлере",
	)

/mob/living/simple_animal/hostile/pve/hive/boiler/Shoot(atom/targeted_atom, params, proj_spread)
	var/turf/impact = get_turf(targeted_atom)
	if(!impact)
		return
	playsound(src, 'sound/effects/splat.ogg', 80, TRUE)
	new /obj/effect/temp_visual/telegraphing/pve_acid(impact)
	addtimer(CALLBACK(GLOBAL_PROC, GLOBAL_PROC_REF(pve_acid_splash), impact, PVE_BOILER_DAMAGE, PVE_BOILER_OBJ_DAMAGE), PVE_BOILER_DELAY)

/proc/pve_acid_splash(turf/impact, damage, obj_damage)
	playsound(impact, 'sound/items/welder.ogg', 80, TRUE)
	for(var/turf/splashed in range(1, impact))
		new /obj/effect/temp_visual/small_smoke/halfsecond(splashed)
	for(var/mob/living/victim in range(1, impact))
		if(victim.stat != DEAD && !IS_PVE_ENEMY(victim))
			victim.apply_damage(damage, BURN, blocked = victim.run_armor_check(null, ACID))
	for(var/obj/thing in range(1, impact))
		if((isstructure(thing) || ismachinery(thing)) && !(thing.resistance_flags & INDESTRUCTIBLE))
			thing.take_damage(obj_damage, BURN, ACID)

/obj/effect/temp_visual/telegraphing/pve_acid
	icon = 'icons/mob/telegraphing/telegraph.dmi'
	icon_state = "target_circle"
	color = "#a0ff40"

/mob/living/simple_animal/hostile/pve/hive/crusher
	name = "crusher"
	desc = "Бронированный таран улья. Пули вязнут в панцире, а разгон сносит баррикады и людей."
	icon_state = "alienq_running"
	icon_living = "alienq_running"
	icon_dead = "alienq_dead"
	color = "#a9a9c9"
	maxHealth = 200
	health = 200
	melee_damage_lower = 16
	melee_damage_upper = 16
	obj_damage = 80
	move_to_delay = 5
	bounty = 28
	move_resist = MOVE_FORCE_VERY_STRONG
	environment_smash = ENVIRONMENT_SMASH_STRUCTURES | ENVIRONMENT_SMASH_RWALLS
	damage_coeff = list(BRUTE = 0.6, BURN = 1, TOX = 1, CLONE = 1, STAMINA = 0, OXY = 0)
	attacktext = "таранит"
	attack_sound = 'sound/weapons/punch4.ogg'
	spawn_cost = 5
	unlock_wave = 10
	spawn_weight = 2
	COOLDOWN_DECLARE(charge_cooldown)

/mob/living/simple_animal/hostile/pve/hive/crusher/Initialize(mapload)
	. = ..()
	transform = transform.Scale(1.15)

/mob/living/simple_animal/hostile/pve/hive/crusher/get_ru_names()
	return alist(
		NOMINATIVE = "крушитель",
		GENITIVE = "крушителя",
		DATIVE = "крушителю",
		ACCUSATIVE = "крушителя",
		INSTRUMENTAL = "крушителем",
		PREPOSITIONAL = "крушителе",
	)

/mob/living/simple_animal/hostile/pve/hive/crusher/handle_automated_action()
	. = ..()
	if(!. || stat || charging || !isliving(target) || !COOLDOWN_FINISHED(src, charge_cooldown))
		return
	var/distance = get_dist(src, target)
	if(distance < 2 || distance > PVE_CRUSHER_CHARGE_RANGE)
		return
	COOLDOWN_START(src, charge_cooldown, 10 SECONDS)
	start_charge(get_turf(target))

/mob/living/simple_animal/hostile/pve/hive/facehugger
	name = "facehugger"
	desc = "Паукообразная тварь, которая прыгает на лицо и откладывает в жертву эмбрион. Шлем даёт неплохой шанс её стряхнуть."
	icon_state = "facehugger"
	icon_living = "facehugger"
	icon_dead = "facehugger_inactive"
	maxHealth = 12
	health = 12
	melee_damage_lower = 2
	melee_damage_upper = 2
	move_to_delay = 2
	obj_damage = 0
	environment_smash = ENVIRONMENT_SMASH_NONE
	density = FALSE
	pass_flags = PASSTABLE
	mob_size = MOB_SIZE_TINY
	acid_blood = FALSE
	bounty = 6
	wanted_objects = list()
	attacktext = "царапает"

/mob/living/simple_animal/hostile/pve/hive/facehugger/get_ru_names()
	return alist(
		NOMINATIVE = "лицехват",
		GENITIVE = "лицехвата",
		DATIVE = "лицехвату",
		ACCUSATIVE = "лицехвата",
		INSTRUMENTAL = "лицехватом",
		PREPOSITIONAL = "лицехвате",
	)

/mob/living/simple_animal/hostile/pve/hive/facehugger/ListTargets()
	. = ..()
	var/datum/game_mode/pve/mode = get_mode()
	. -= mode?.core

/mob/living/simple_animal/hostile/pve/hive/facehugger/make_elite()
	return

/mob/living/simple_animal/hostile/pve/hive/facehugger/AttackingTarget()
	if(!ishuman(target))
		return ..()
	var/mob/living/carbon/human/victim = target
	if(victim.get_int_organ(/obj/item/organ/internal/body_egg/pve_embryo))
		return ..()
	if(victim.head?.armor?.getRating(MELEE) && prob(PVE_HUGGER_HELMET_BLOCK_CHANCE))
		victim.visible_message(span_warning("[DECLENT_RU_CAP(src, NOMINATIVE)] соскальзывает со шлема [victim.declent_ru(GENITIVE)]!"))
		return ..()
	var/obj/item/organ/internal/body_egg/pve_embryo/embryo = new
	embryo.insert(victim)
	victim.Weaken(3 SECONDS)
	playsound(victim, 'sound/voice/hiss5.ogg', 60, TRUE)
	victim.visible_message(span_danger("[DECLENT_RU_CAP(src, NOMINATIVE)] впивается в лицо [victim.declent_ru(GENITIVE)]!"))
	to_chat(victim, span_userdanger("Лицехват впивается вам в лицо... внутри что-то шевелится! Бегите в медбей: операция на груди или паразитоцид, у вас около двух с половиной минут."))
	var/datum/game_mode/pve/mode = get_mode()
	mode?.broadcast(span_danger("[victim.real_name] заражён эмбрионом! Медики, у вас около двух с половиной минут."))
	qdel(src)
	return TRUE

/mob/living/simple_animal/hostile/pve/hive/carrier
	name = "carrier"
	desc = "Носительница лицехватов. Швыряет их в защитников, а умирая, выпускает всех, кого несла."
	icon_state = "aliend_running"
	icon_living = "aliend_running"
	icon_dead = "aliend_dead"
	color = "#c8a8e0"
	maxHealth = 85
	health = 85
	melee_damage_lower = 6
	melee_damage_upper = 6
	bounty = 16
	spawn_cost = 3
	unlock_wave = 6
	spawn_weight = 3
	var/huggers = PVE_HIVE_CARRIER_HUGGERS
	COOLDOWN_DECLARE(throw_cooldown)

/mob/living/simple_animal/hostile/pve/hive/carrier/Initialize(mapload)
	. = ..()
	transform = transform.Scale(1.2)

/mob/living/simple_animal/hostile/pve/hive/carrier/get_ru_names()
	return alist(
		NOMINATIVE = "носительница",
		GENITIVE = "носительницы",
		DATIVE = "носительнице",
		ACCUSATIVE = "носительницу",
		INSTRUMENTAL = "носительницей",
		PREPOSITIONAL = "носительнице",
	)

/mob/living/simple_animal/hostile/pve/hive/carrier/handle_automated_action()
	. = ..()
	if(!. || stat || !huggers || !ishuman(target) || !COOLDOWN_FINISHED(src, throw_cooldown))
		return
	if(get_dist(src, target) > PVE_HIVE_CARRIER_THROW_RANGE)
		return
	COOLDOWN_START(src, throw_cooldown, PVE_HIVE_CARRIER_COOLDOWN)
	var/mob/living/simple_animal/hostile/pve/hive/facehugger/hugger = release_hugger()
	if(!hugger)
		return
	visible_message(span_danger("[DECLENT_RU_CAP(src, NOMINATIVE)] швыряет лицехвата!"))
	hugger.throw_at(target, PVE_HIVE_CARRIER_THROW_RANGE, 1, src)

/mob/living/simple_animal/hostile/pve/hive/carrier/proc/release_hugger()
	var/datum/game_mode/pve/mode = get_mode()
	if(!mode || mode.finished || !huggers)
		return null
	huggers--
	var/mob/living/simple_animal/hostile/pve/hive/facehugger/hugger = new(get_turf(src))
	mode.add_enemy(hugger)
	return hugger

/mob/living/simple_animal/hostile/pve/hive/carrier/death(gibbed)
	. = ..()
	if(!.)
		return
	for(var/i in 1 to huggers)
		release_hugger()

/mob/living/simple_animal/hostile/pve/hive/larva
	name = "chestburster"
	desc = "Только что вылупившийся грудолом. Если его не прибить, через полминуты он вырастет в трутня."
	icon_state = "larva0"
	icon_living = "larva0"
	icon_dead = "larva0_dead"
	maxHealth = 25
	health = 25
	melee_damage_lower = 4
	melee_damage_upper = 4
	move_to_delay = 2
	density = FALSE
	mob_size = MOB_SIZE_TINY
	bounty = 10
	var/grow_timer

/mob/living/simple_animal/hostile/pve/hive/larva/get_ru_names()
	return alist(
		NOMINATIVE = "грудолом",
		GENITIVE = "грудолома",
		DATIVE = "грудолому",
		ACCUSATIVE = "грудолома",
		INSTRUMENTAL = "грудоломом",
		PREPOSITIONAL = "грудоломе",
	)

/mob/living/simple_animal/hostile/pve/hive/larva/Initialize(mapload)
	. = ..()
	grow_timer = addtimer(CALLBACK(src, PROC_REF(grow)), PVE_LARVA_GROW_TIME, TIMER_STOPPABLE)

/mob/living/simple_animal/hostile/pve/hive/larva/Destroy()
	deltimer(grow_timer)
	return ..()

/mob/living/simple_animal/hostile/pve/hive/larva/make_elite()
	return

/mob/living/simple_animal/hostile/pve/hive/larva/proc/grow()
	var/datum/game_mode/pve/mode = get_mode()
	if(stat == DEAD || !mode || mode.finished)
		return
	visible_message(span_danger("[DECLENT_RU_CAP(src, NOMINATIVE)] сбрасывает шкуру и вырастает в трутня!"))
	mode.add_enemy(new /mob/living/simple_animal/hostile/pve/hive/drone(get_turf(src)))
	qdel(src)

/obj/item/organ/internal/body_egg/pve_embryo
	name = "hive embryo"
	desc = "Извивающийся эмбрион улья. Лучше бы ему не дозревать."
	icon = 'icons/mob/alien.dmi'
	icon_state = "larva0_dead"
	var/burst_at = 0
	var/warned = FALSE

/obj/item/organ/internal/body_egg/pve_embryo/get_ru_names()
	return alist(
		NOMINATIVE = "эмбрион улья",
		GENITIVE = "эмбриона улья",
		DATIVE = "эмбриону улья",
		ACCUSATIVE = "эмбрион улья",
		INSTRUMENTAL = "эмбрионом улья",
		PREPOSITIONAL = "эмбрионе улья",
	)

/obj/item/organ/internal/body_egg/pve_embryo/insert(mob/living/carbon/target, special = ORGAN_MANIPULATION_DEFAULT)
	. = ..()
	burst_at = world.time + PVE_EMBRYO_GESTATION

/obj/item/organ/internal/body_egg/pve_embryo/egg_process()
	if(!warned && world.time >= burst_at - PVE_EMBRYO_GESTATION / 3)
		warned = TRUE
		to_chat(owner, span_userdanger("Что-то ворочается у вас в груди и рвётся наружу! Скорее к медику!"))
		owner.emote("cough")
	if(world.time < burst_at)
		return
	var/mob/living/carbon/host = owner
	var/turf/burst_turf = get_turf(host)
	remove(host)
	qdel(src)
	host.apply_damage(PVE_EMBRYO_BURST_DAMAGE, BRUTE, BODY_ZONE_CHEST)
	host.emote("scream")
	host.visible_message(span_userdanger("Из груди [host.declent_ru(GENITIVE)] вырывается грудолом!"))
	playsound(burst_turf, 'sound/voice/hiss5.ogg', 100, TRUE)
	var/datum/game_mode/pve/mode = get_pve_mode()
	if(mode && !mode.finished)
		mode.add_enemy(new /mob/living/simple_animal/hostile/pve/hive/larva(burst_turf))

/mob/living/simple_animal/hostile/pve/stalker/lurker
	name = "lurker"
	desc = "Охотник улья. Подкрадывается почти невидимым и прыгает на жертву, сбивая с ног."
	icon = 'icons/mob/alien.dmi'
	icon_state = "alienh_running"
	icon_living = "alienh_running"
	brood = PVE_BROOD_HIVE
	acid_blood = TRUE
	maxHealth = 50
	health = 50
	melee_damage_lower = 16
	melee_damage_upper = 16
	deathmessage = "издаёт предсмертный визг."
	death_sound = 'sound/voice/hiss6.ogg'
	charge_damage = PVE_POUNCE_DAMAGE
	charge_knockback = 0
	unlock_wave = 8
	COOLDOWN_DECLARE(pounce_cooldown)

/mob/living/simple_animal/hostile/pve/stalker/lurker/get_ru_names()
	return alist(
		NOMINATIVE = "охотник",
		GENITIVE = "охотника",
		DATIVE = "охотнику",
		ACCUSATIVE = "охотника",
		INSTRUMENTAL = "охотником",
		PREPOSITIONAL = "охотнике",
	)

/mob/living/simple_animal/hostile/pve/stalker/lurker/handle_automated_action()
	. = ..()
	if(stat || charging || !isliving(target) || !COOLDOWN_FINISHED(src, pounce_cooldown))
		return
	var/distance = get_dist(src, target)
	if(distance < 2 || distance > PVE_POUNCE_RANGE)
		return
	COOLDOWN_START(src, pounce_cooldown, PVE_POUNCE_COOLDOWN)
	reveal_until = world.time + PVE_STALKER_REVEAL_TIME
	set_revealed(TRUE)
	playsound(src, 'sound/voice/hiss5.ogg', 60, TRUE)
	launch_charge(get_turf(target), PVE_POUNCE_RANGE)

/mob/living/simple_animal/hostile/pve/treasure
	name = "fog wisp"
	desc = "Сгусток золотого света, который туман гонит перед собой. Пугливый и юркий, но за него щедро платят."
	icon_state = "lightgeist"
	icon_living = "lightgeist"
	maxHealth = 70
	health = 70
	melee_damage_lower = 0
	melee_damage_upper = 0
	obj_damage = 0
	move_to_delay = 2
	retreat_distance = 8
	minimum_distance = 8
	environment_smash = ENVIRONMENT_SMASH_NONE
	wanted_objects = list()
	bounty = 120
	del_on_death = TRUE
	deathmessage = "рассыпается золотыми искрами."
	light_range = 3
	light_power = 2
	light_color = "#ffd040"
	var/escape_timer

/mob/living/simple_animal/hostile/pve/treasure/get_ru_names()
	return alist(
		NOMINATIVE = "светоч тумана",
		GENITIVE = "светоча тумана",
		DATIVE = "светочу тумана",
		ACCUSATIVE = "светоч тумана",
		INSTRUMENTAL = "светочем тумана",
		PREPOSITIONAL = "светоче тумана",
	)

/mob/living/simple_animal/hostile/pve/treasure/Initialize(mapload)
	. = ..()
	add_filter("pve_treasure", 2, outline_filter(1, "#ffd040"))
	escape_timer = addtimer(CALLBACK(src, PROC_REF(escape)), PVE_TREASURE_ESCAPE_TIME, TIMER_STOPPABLE)

/mob/living/simple_animal/hostile/pve/treasure/Destroy()
	deltimer(escape_timer)
	return ..()

/mob/living/simple_animal/hostile/pve/treasure/ListTargets()
	. = ..()
	var/datum/game_mode/pve/mode = get_mode()
	. -= mode?.core

/mob/living/simple_animal/hostile/pve/treasure/AttackingTarget()
	return FALSE

/mob/living/simple_animal/hostile/pve/treasure/make_elite()
	return

/mob/living/simple_animal/hostile/pve/treasure/unstuck()
	last_activity = world.time

/mob/living/simple_animal/hostile/pve/treasure/proc/escape()
	if(stat == DEAD)
		return
	visible_message(span_warning("[DECLENT_RU_CAP(src, NOMINATIVE)] ускользает в туман."))
	var/datum/game_mode/pve/mode = get_mode()
	mode?.broadcast(span_warning("Светоч тумана ускользнул."))
	qdel(src)

/mob/living/simple_animal/hostile/pve/boss
	abstract_type = /mob/living/simple_animal/hostile/pve/boss
	maxHealth = 900
	health = 900
	obj_damage = 100
	bounty = 300
	del_on_death = TRUE
	move_resist = MOVE_FORCE_OVERPOWERING
	environment_smash = ENVIRONMENT_SMASH_STRUCTURES | ENVIRONMENT_SMASH_RWALLS
	vision_range = 10
	aggro_vision_range = 12
	lose_patience_timeout = 0
	var/ability_cooldown_time = 8 SECONDS
	COOLDOWN_DECLARE(ability_cooldown)

/mob/living/simple_animal/hostile/pve/boss/Initialize(mapload)
	. = ..()
	COOLDOWN_START(src, ability_cooldown, ability_cooldown_time)

/mob/living/simple_animal/hostile/pve/boss/unstuck()
	last_activity = world.time

/mob/living/simple_animal/hostile/pve/boss/handle_automated_action()
	. = ..()
	if(!. || stat || !target || !COOLDOWN_FINISHED(src, ability_cooldown))
		return
	COOLDOWN_START(src, ability_cooldown, ability_cooldown_time)
	use_ability()

/mob/living/simple_animal/hostile/pve/boss/proc/use_ability()
	return

/mob/living/simple_animal/hostile/pve/boss/death(gibbed)
	var/turf/center = get_turf(src)
	. = ..()
	if(!.)
		return
	new /obj/effect/temp_visual/explosion(center, 2, "#aa2030", FALSE, TRUE)
	playsound(center, 'sound/effects/explosion_distant.ogg', 100, TRUE)

/mob/living/simple_animal/hostile/pve/boss/proc/summon_minions(minion_type, amount)
	var/datum/game_mode/pve/mode = get_mode()
	if(!mode)
		return
	var/list/turf/free_turfs = list()
	for(var/turf/nearby in orange(1, src))
		if(!nearby.is_blocked_turf(exclude_mobs = TRUE))
			free_turfs += nearby
	if(!length(free_turfs))
		return
	for(var/i in 1 to amount)
		mode.add_enemy(new minion_type(pick(free_turfs)))

/mob/living/simple_animal/hostile/pve/boss/proc/radial_volley(projectile_type, count)
	var/turf/start = get_turf(src)
	playsound(start, 'sound/magic/fireball.ogg', 80, TRUE)
	for(var/i in 0 to count - 1)
		var/obj/projectile/bolt = new projectile_type(start)
		bolt.firer = src
		bolt.firer_source_atom = src
		bolt.fire(i * (360 / count))

/mob/living/simple_animal/hostile/pve/boss/broodmother
	name = "brood mother"
	desc = "Раздувшаяся матка тумана. Из её брюха непрерывно лезут летучие твари."
	icon = 'icons/mob/pve/brood_mother.dmi'
	icon_state = "brood_mother"
	icon_living = "brood_mother"
	pixel_x = -16
	base_pixel_x = -16
	melee_damage_lower = 20
	melee_damage_upper = 20
	move_to_delay = 5
	bounty = 400
	attacktext = "пронзает"
	attack_sound = 'sound/weapons/bladeslice.ogg'

/mob/living/simple_animal/hostile/pve/boss/broodmother/get_ru_names()
	return alist(
		NOMINATIVE = "матка тумана",
		GENITIVE = "матки тумана",
		DATIVE = "матке тумана",
		ACCUSATIVE = "матку тумана",
		INSTRUMENTAL = "маткой тумана",
		PREPOSITIONAL = "матке тумана",
	)

/mob/living/simple_animal/hostile/pve/boss/broodmother/use_ability()
	visible_message(span_danger("Из брюха [declent_ru(GENITIVE)] вырывается рой!"))
	playsound(src, 'sound/creatures/bats_spawn.ogg', 80, TRUE)
	summon_minions(/mob/living/simple_animal/hostile/pve/swarm, 3)

/mob/living/simple_animal/hostile/pve/boss/legionnaire
	name = "legionnaire"
	desc = "Костяной исполин. Разгоняется и сметает всё на своём пути."
	icon = 'icons/mob/pve/legionnaire.dmi'
	icon_state = "legionnaire"
	icon_living = "legionnaire"
	maxHealth = 1600
	health = 1600
	melee_damage_lower = 28
	melee_damage_upper = 28
	bounty = 600
	ability_cooldown_time = 7 SECONDS
	attacktext = "рубит"
	attack_sound = 'sound/weapons/bladeslice.ogg'

/mob/living/simple_animal/hostile/pve/boss/legionnaire/get_ru_names()
	return alist(
		NOMINATIVE = "легионер",
		GENITIVE = "легионера",
		DATIVE = "легионеру",
		ACCUSATIVE = "легионера",
		INSTRUMENTAL = "легионером",
		PREPOSITIONAL = "легионере",
	)

/mob/living/simple_animal/hostile/pve/boss/legionnaire/use_ability()
	if(get_dist(src, target) > PVE_CHARGE_RANGE)
		return
	start_charge(get_turf(target))

/mob/living/simple_animal/hostile/pve/boss/herald
	name = "herald"
	desc = "Вестник тумана. Обрушивает на защитников град кровавых снарядов, а между залпами прячется за мерцающим щитом."
	icon = 'icons/mob/pve/flesh_prophet.dmi'
	icon_state = "flesh_prophet"
	icon_living = "flesh_prophet"
	maxHealth = 2200
	health = 2200
	melee_damage_lower = 15
	melee_damage_upper = 15
	bounty = 800
	ranged = TRUE
	projectiletype = /obj/projectile/pve_enemy/bolt
	projectilesound = 'sound/magic/fireball.ogg'
	ranged_message = "выпускает кровавые снаряды"
	ranged_cooldown_time = 2 SECONDS
	rapid = 3
	ranged_distance = 9
	retreat_distance = 3
	minimum_distance = 5
	ability_cooldown_time = 6 SECONDS
	var/shielded = FALSE
	var/shield_next = FALSE
	var/shield_duration = 4 SECONDS
	var/shield_damage_mod = 0.25

/mob/living/simple_animal/hostile/pve/boss/herald/get_ru_names()
	return alist(
		NOMINATIVE = "вестник",
		GENITIVE = "вестника",
		DATIVE = "вестнику",
		ACCUSATIVE = "вестника",
		INSTRUMENTAL = "вестником",
		PREPOSITIONAL = "вестнике",
	)

/mob/living/simple_animal/hostile/pve/boss/herald/use_ability()
	shield_next = !shield_next
	if(shield_next && !shielded)
		raise_shield()
		return
	radial_volley(/obj/projectile/pve_enemy/bolt, 16)

/mob/living/simple_animal/hostile/pve/boss/herald/proc/raise_shield()
	shielded = TRUE
	icon_living = "flesh_prophet_shield"
	icon_state = icon_living
	visible_message(span_danger("[DECLENT_RU_CAP(src, NOMINATIVE)] укрывается мерцающим щитом!"))
	playsound(src, 'sound/magic/charge.ogg', 60, TRUE)
	addtimer(CALLBACK(src, PROC_REF(drop_shield)), shield_duration)

/mob/living/simple_animal/hostile/pve/boss/herald/proc/drop_shield()
	if(QDELETED(src) || !shielded)
		return
	shielded = FALSE
	icon_living = initial(icon_living)
	icon_state = icon_living

/mob/living/simple_animal/hostile/pve/boss/herald/adjustHealth(amount = 0, updating_health = TRUE, blocked = 0, damage_type = BRUTE, forced = FALSE)
	if(shielded && amount > 0 && !forced)
		amount *= shield_damage_mod
	return ..()

/mob/living/simple_animal/hostile/pve/boss/devourer
	name = "fog devourer"
	desc = "Красный туман во плоти. В последней волне он выходит из гнезда, чтобы защитники не добрались до сердца гнезда."
	icon = 'icons/mob/lavaland/96x96megafauna.dmi'
	icon_state = "mega_legion"
	icon_living = "mega_legion"
	pixel_x = -32
	base_pixel_x = -32
	maxHealth = 6000
	health = 6000
	melee_damage_lower = 40
	melee_damage_upper = 40
	move_to_delay = 5
	bounty = 2000
	ranged = TRUE
	projectiletype = /obj/projectile/pve_enemy/bolt
	projectilesound = 'sound/magic/fireball.ogg'
	ranged_message = "изрыгает кровавые снаряды"
	rapid = 2
	ranged_distance = 8
	ability_cooldown_time = 7 SECONDS
	attacktext = "сокрушает"
	attack_sound = 'sound/effects/meteorimpact.ogg'
	var/ability_index = 0
	var/enraged = FALSE

/mob/living/simple_animal/hostile/pve/boss/devourer/get_ru_names()
	return alist(
		NOMINATIVE = "пожиратель тумана",
		GENITIVE = "пожирателя тумана",
		DATIVE = "пожирателю тумана",
		ACCUSATIVE = "пожирателя тумана",
		INSTRUMENTAL = "пожирателем тумана",
		PREPOSITIONAL = "пожирателе тумана",
	)

/mob/living/simple_animal/hostile/pve/boss/devourer/use_ability()
	ability_index++
	switch(ability_index % 3)
		if(0)
			visible_message(span_danger("[DECLENT_RU_CAP(src, NOMINATIVE)] исторгает из себя безликих!"))
			summon_minions(/mob/living/simple_animal/hostile/pve/grunt, enraged ? 6 : 4)
		if(1)
			radial_volley(/obj/projectile/pve_enemy/bolt, enraged ? 32 : 20)
		if(2)
			if(get_dist(src, target) <= PVE_CHARGE_RANGE)
				start_charge(get_turf(target))

/mob/living/simple_animal/hostile/pve/boss/devourer/adjustHealth(amount = 0, updating_health = TRUE, blocked = 0, damage_type = BRUTE, forced = FALSE)
	. = ..()
	if(enraged || stat || health > maxHealth * 0.4)
		return
	enraged = TRUE
	move_to_delay = 3
	ability_cooldown_time = 4 SECONDS
	add_atom_colour("#ff8080", FIXED_COLOUR_PRIORITY)
	visible_message(span_userdanger("[DECLENT_RU_CAP(src, NOMINATIVE)] впадает в ярость!"))
	playsound(src, 'sound/effects/curse5.ogg', 100, TRUE)

/mob/living/simple_animal/hostile/pve/boss/proc/cone_volley(projectile_type, count, spread)
	var/turf/start = get_turf(src)
	var/base_angle = get_angle(start, get_turf(target)) - spread / 2
	playsound(start, 'sound/effects/splat.ogg', 80, TRUE)
	for(var/i in 0 to count - 1)
		var/obj/projectile/glob = new projectile_type(start)
		glob.firer = src
		glob.firer_source_atom = src
		glob.fire(base_angle + i * spread / max(1, count - 1))

/mob/living/simple_animal/hostile/pve/boss/praetorian
	name = "praetorian"
	desc = "Страж королевы улья. Поливает защитников веером кислоты и созывает трутней."
	icon = 'icons/mob/alienlarge.dmi'
	icon_state = "aliens_s"
	icon_living = "aliens_s"
	pixel_x = -16
	base_pixel_x = -16
	brood = PVE_BROOD_HIVE
	acid_blood = TRUE
	melee_damage_lower = 18
	melee_damage_upper = 18
	bounty = 400
	ranged = TRUE
	projectiletype = /obj/projectile/pve_enemy/spit
	projectilesound = 'sound/effects/splat.ogg'
	ranged_message = "плюётся кислотой"
	ranged_distance = 7
	attacktext = "полосует"
	attack_sound = 'sound/weapons/bladeslice.ogg'
	speak_emote = list("шипит")
	var/ability_index = 0

/mob/living/simple_animal/hostile/pve/boss/praetorian/get_ru_names()
	return alist(
		NOMINATIVE = "преторианец",
		GENITIVE = "преторианца",
		DATIVE = "преторианцу",
		ACCUSATIVE = "преторианца",
		INSTRUMENTAL = "преторианцем",
		PREPOSITIONAL = "преторианце",
	)

/mob/living/simple_animal/hostile/pve/boss/praetorian/use_ability()
	ability_index++
	if(ability_index % 2)
		visible_message(span_danger("[DECLENT_RU_CAP(src, NOMINATIVE)] разбрызгивает веер кислоты!"))
		cone_volley(/obj/projectile/pve_enemy/spit, 7, 50)
		return
	visible_message(span_danger("[DECLENT_RU_CAP(src, NOMINATIVE)] созывает трутней!"))
	playsound(src, 'sound/voice/hiss5.ogg', 80, TRUE)
	summon_minions(/mob/living/simple_animal/hostile/pve/hive/drone, 3)

/mob/living/simple_animal/hostile/pve/boss/ravager
	name = "ravager"
	desc = "Опустошитель улья. Врывается в строй рывком и рубит всех вокруг огромными клинками."
	icon = 'icons/mob/alienlarge.dmi'
	icon_state = "alienq_s"
	icon_living = "alienq_s"
	color = "#d07070"
	pixel_x = -16
	base_pixel_x = -16
	brood = PVE_BROOD_HIVE
	acid_blood = TRUE
	maxHealth = 1700
	health = 1700
	melee_damage_lower = 26
	melee_damage_upper = 26
	move_to_delay = 3
	bounty = 600
	ability_cooldown_time = 6 SECONDS
	attacktext = "рассекает"
	attack_sound = 'sound/weapons/bladeslice.ogg'
	speak_emote = list("шипит")

/mob/living/simple_animal/hostile/pve/boss/ravager/get_ru_names()
	return alist(
		NOMINATIVE = "опустошитель",
		GENITIVE = "опустошителя",
		DATIVE = "опустошителю",
		ACCUSATIVE = "опустошителя",
		INSTRUMENTAL = "опустошителем",
		PREPOSITIONAL = "опустошителе",
	)

/mob/living/simple_animal/hostile/pve/boss/ravager/use_ability()
	if(get_dist(src, target) > PVE_CHARGE_RANGE)
		return
	start_charge(get_turf(target))

/mob/living/simple_animal/hostile/pve/boss/ravager/AttackingTarget()
	. = ..()
	if(!.)
		return
	for(var/mob/living/victim in orange(1, src))
		if(victim != target && victim.stat != DEAD && !IS_PVE_ENEMY(victim))
			victim.apply_damage(melee_damage_upper / 2, BRUTE)
			victim.visible_message(span_danger("Клинок [declent_ru(GENITIVE)] задевает [victim.declent_ru(ACCUSATIVE)]!"))

/mob/living/simple_animal/hostile/pve/boss/queen
	name = "hive queen"
	desc = "Королева улья. Её визг сбивает с ног и приводит улей в бешенство, а свита носит с собой лицехватов."
	icon = 'icons/mob/alienhuge.dmi'
	icon_state = "alienq_s"
	icon_living = "alienq_s"
	pixel_x = -32
	base_pixel_x = -32
	brood = PVE_BROOD_HIVE
	acid_blood = TRUE
	maxHealth = 2400
	health = 2400
	melee_damage_lower = 20
	melee_damage_upper = 20
	move_to_delay = 5
	bounty = 800
	ranged = TRUE
	projectiletype = /obj/projectile/pve_enemy/spit
	projectilesound = 'sound/effects/splat.ogg'
	ranged_message = "плюётся кислотой"
	ranged_cooldown_time = 2 SECONDS
	rapid = 2
	ranged_distance = 8
	ability_cooldown_time = 7 SECONDS
	attacktext = "пронзает"
	attack_sound = 'sound/weapons/bladeslice.ogg'
	speak_emote = list("шипит")
	var/ability_index = 0

/mob/living/simple_animal/hostile/pve/boss/queen/get_ru_names()
	return alist(
		NOMINATIVE = "королева улья",
		GENITIVE = "королевы улья",
		DATIVE = "королеве улья",
		ACCUSATIVE = "королеву улья",
		INSTRUMENTAL = "королевой улья",
		PREPOSITIONAL = "королеве улья",
	)

/mob/living/simple_animal/hostile/pve/boss/queen/use_ability()
	ability_index++
	switch(ability_index % 3)
		if(0)
			screech()
		if(1)
			visible_message(span_danger("[DECLENT_RU_CAP(src, NOMINATIVE)] созывает свою свиту!"))
			summon_minions(/mob/living/simple_animal/hostile/pve/hive/drone, 2)
			summon_minions(/mob/living/simple_animal/hostile/pve/hive/facehugger, 2)
		if(2)
			cone_volley(/obj/projectile/pve_enemy/spit, 9, 70)

/mob/living/simple_animal/hostile/pve/boss/queen/proc/screech()
	visible_message(span_userdanger("[DECLENT_RU_CAP(src, NOMINATIVE)] издаёт оглушительный визг!"))
	playsound(src, 'sound/voice/hiss5.ogg', 100, TRUE, 10)
	for(var/mob/living/victim in range(PVE_SCREECH_RANGE, src))
		if(victim.stat == DEAD)
			continue
		if(IS_PVE_ENEMY(victim))
			if(victim != src)
				victim.apply_status_effect(/datum/status_effect/pve_rallied)
			continue
		victim.Weaken(1 SECONDS)
		to_chat(victim, span_userdanger("Визг королевы бьёт по ушам и валит с ног!"))

/obj/projectile/pve_enemy
	name = "fog spit"
	damage = 12
	damage_type = BURN
	flag = ACID
	icon_state = "neurotoxin"
	hitsound = 'sound/weapons/sear.ogg'

/obj/projectile/pve_enemy/prehit(atom/target)
	. = ..()
	nodamage = IS_PVE_ENEMY(target)
	forcedodge = nodamage

/obj/projectile/pve_enemy/on_hit(atom/target, blocked = 0, hit_zone)
	if(IS_PVE_ENEMY(target))
		return -1
	return ..()

/obj/projectile/pve_enemy/spit

/obj/projectile/pve_enemy/tendril
	name = "fog tendril"
	icon_state = "shadow_hand"
	damage = 5
	damage_type = BRUTE
	flag = MELEE
	hitsound = 'sound/weapons/whip.ogg'

/obj/projectile/pve_enemy/tendril/on_hit(atom/target, blocked = 0, hit_zone)
	. = ..()
	var/atom/movable/lasher = firer
	if(!isliving(target) || IS_PVE_ENEMY(target) || !istype(lasher) || QDELETED(lasher))
		return
	var/mob/living/victim = target
	victim.apply_status_effect(/datum/status_effect/pve_slowed)
	var/pull_distance = min(PVE_LASHER_PULL, get_dist(victim, lasher) - 1)
	if(pull_distance < 1)
		return
	lasher.Beam(victim, icon_state = "tentacle", time = 0.5 SECONDS)
	victim.throw_at(get_turf(lasher), pull_distance, 1, lasher)
	to_chat(victim, span_userdanger("Теневое щупальце обвивает вас и тянет к себе!"))

/obj/projectile/pve_enemy/bolt
	name = "blood bolt"
	icon_state = "blood_bolt"
	damage = 15
	flag = LASER
	speed = 1

#undef PVE_ENEMY_SMASH_COOLDOWN
#undef PVE_ENEMY_STUCK_TIME
#undef PVE_ELITE_HEALTH_MULT
#undef PVE_ELITE_DAMAGE_MULT
#undef PVE_ELITE_BOUNTY_MULT
#undef PVE_BOMBER_DAMAGE
#undef PVE_BOMBER_OBJ_DAMAGE
#undef PVE_SHAMAN_HEAL
#undef PVE_SHAMAN_RANGE
#undef PVE_CHARGE_DAMAGE
#undef PVE_CHARGE_RANGE
#undef PVE_TREASURE_ESCAPE_TIME
#undef PVE_CARRIER_BROOD
#undef PVE_STALKER_REVEAL_RANGE
#undef PVE_STALKER_HIDDEN_ALPHA
#undef PVE_STALKER_REVEAL_TIME
#undef PVE_HOWLER_RANGE
#undef PVE_HOWLER_COOLDOWN
#undef PVE_RALLY_DURATION
#undef PVE_RALLY_DAMAGE_MULT
#undef PVE_ACID_BLOOD_CHANCE
#undef PVE_ACID_BLOOD_DAMAGE
#undef PVE_POUNCE_RANGE
#undef PVE_POUNCE_COOLDOWN
#undef PVE_POUNCE_DAMAGE
#undef PVE_BOILER_DELAY
#undef PVE_BOILER_DAMAGE
#undef PVE_BOILER_OBJ_DAMAGE
#undef PVE_CRUSHER_CHARGE_RANGE
#undef PVE_SCREECH_RANGE
#undef PVE_DARK_REGEN_FRACTION
#undef PVE_DARK_LIGHTING_ALPHA
#undef PVE_DARK_LUMCOUNT
#undef PVE_GRAB_CHANCE
#undef PVE_SLOW_DURATION
#undef PVE_PACK_RANGE
#undef PVE_PACK_BONUS
#undef PVE_PACK_MAX_MATES
#undef PVE_FOG_CLOUD_DURATION
#undef PVE_FOG_CLOUD_TOXIN
#undef PVE_VEIL_DURATION
#undef PVE_VEIL_DAMAGE_MOD
#undef PVE_GOLEM_SHARDS
#undef PVE_WRAITH_BLINK_RANGE
#undef PVE_WRAITH_BLINK_COOLDOWN
#undef PVE_BRUTE_ENRAGE_FRACTION
#undef PVE_LASHER_PULL
#undef PVE_WEED_REGEN_FRACTION
#undef PVE_HUGGER_HELMET_BLOCK_CHANCE
#undef PVE_EMBRYO_GESTATION
#undef PVE_EMBRYO_BURST_DAMAGE
#undef PVE_LARVA_GROW_TIME
#undef PVE_HIVE_CARRIER_HUGGERS
#undef PVE_HIVE_CARRIER_THROW_RANGE
#undef PVE_HIVE_CARRIER_COOLDOWN
#undef PVE_CAPTURE_CHANCE
#undef PVE_CAPTURE_DRAG_DELAY
#undef PVE_CAPTURE_TIMEOUT
#undef PVE_EVOLVE_RETRY
