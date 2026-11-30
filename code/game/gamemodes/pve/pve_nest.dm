#define PVE_NEST_GROWTH_START_WAVE 2
#define PVE_NEST_GROWTH_STEP 4
#define PVE_NEST_WAVES_PER_EXTRA_NODE 4
#define PVE_NEST_MAX_NODES 14
#define PVE_NEST_GATE_DISTANCE 6
#define PVE_NODE_REWARD 20
#define PVE_HEART_BASE_INTEGRITY 2500
#define PVE_HEART_INTEGRITY_PER_PLAYER 700
#define PVE_HEART_SPAWN_INTERVAL (8 SECONDS)
#define PVE_HEART_SPAWN_AMOUNT 2
#define PVE_HEART_MAX_ENEMIES 30

/obj/structure/alien/weeds/node/pve
	name = "nest node"
	desc = "Пульсирующий узел гнезда. Он разращивает вокруг поросль, на которой твари залечивают раны, и из него лезет подкрепление. Выжгите его — поросль увянет следом."
	max_integrity = 120
	light_range = 2
	light_color = "#d070ff"

/obj/structure/alien/weeds/node/pve/get_ru_names()
	return alist(
		NOMINATIVE = "узел гнезда",
		GENITIVE = "узла гнезда",
		DATIVE = "узлу гнезда",
		ACCUSATIVE = "узел гнезда",
		INSTRUMENTAL = "узлом гнезда",
		PREPOSITIONAL = "узле гнезда",
	)

/obj/structure/alien/weeds/node/pve/examine(mob/user)
	. = ..()
	. += span_notice("Целостность: [round(obj_integrity / max_integrity * 100)]%.")

/obj/structure/alien/weeds/node/pve/obj_destruction(damage_flag)
	for(var/obj/structure/alien/weeds/weed in range(node_range, src))
		if(weed != src && weed.linked_node == src)
			qdel(weed)
	var/datum/game_mode/pve/mode = get_pve_mode()
	mode?.on_nest_node_destroyed(src)
	return ..()

/obj/structure/pve_nest_heart
	name = "nest heart"
	desc = "Сердце гнезда, из которого сочится туман и выползают твари. Пока идут обычные волны, его укрывает непробиваемая пелена."
	icon = 'icons/obj/pve/boss_heart.dmi'
	icon_state = "boss_heart"
	pixel_x = -32
	pixel_y = -32
	anchored = TRUE
	density = TRUE
	max_integrity = PVE_HEART_BASE_INTEGRITY
	resistance_flags = LAVA_PROOF | FIRE_PROOF | UNACIDABLE | ACID_PROOF | FREEZE_PROOF
	light_range = 4
	light_power = 1.5
	light_color = "#ff3040"
	var/exposed = FALSE
	COOLDOWN_DECLARE(spawn_cooldown)

/obj/structure/pve_nest_heart/get_ru_names()
	return alist(
		NOMINATIVE = "сердце гнезда",
		GENITIVE = "сердца гнезда",
		DATIVE = "сердцу гнезда",
		ACCUSATIVE = "сердце гнезда",
		INSTRUMENTAL = "сердцем гнезда",
		PREPOSITIONAL = "сердце гнезда",
	)

/obj/structure/pve_nest_heart/Destroy()
	STOP_PROCESSING(SSobj, src)
	return ..()

/obj/structure/pve_nest_heart/examine(mob/user)
	. = ..()
	if(exposed)
		. += span_danger("Пелена спала! Целостность: [round(obj_integrity / max_integrity * 100)]%.")
	else
		. += span_notice("Сердце укрыто пеленой тумана — сейчас его не пробить.")

/obj/structure/pve_nest_heart/take_damage(damage_amount, damage_type = BRUTE, damage_flag = "", sound_effect = TRUE, attack_dir, armour_penetration = 0)
	if(!exposed)
		return
	return ..()

/obj/structure/pve_nest_heart/ex_act(severity, target)
	return

/obj/structure/pve_nest_heart/proc/expose(player_count)
	exposed = TRUE
	modify_max_integrity(PVE_HEART_BASE_INTEGRITY + PVE_HEART_INTEGRITY_PER_PLAYER * max(player_count - 1, 0))
	add_filter("pve_heart", 2, outline_filter(2, "#ff3040"))
	START_PROCESSING(SSobj, src)

/obj/structure/pve_nest_heart/process(seconds_per_tick)
	var/datum/game_mode/pve/mode = get_pve_mode()
	if(!mode || mode.finished || !COOLDOWN_FINISHED(src, spawn_cooldown))
		return
	COOLDOWN_START(src, spawn_cooldown, PVE_HEART_SPAWN_INTERVAL)
	if(length(mode.active_enemies) >= PVE_HEART_MAX_ENEMIES)
		return
	var/list/weights = mode.wave_weights()
	if(!length(weights))
		return
	var/list/turf/free_turfs = list()
	for(var/turf/nearby in orange(2, src))
		if(!nearby.is_blocked_turf(exclude_mobs = TRUE))
			free_turfs += nearby
	if(!length(free_turfs))
		return
	for(var/i in 1 to PVE_HEART_SPAWN_AMOUNT)
		mode.spawn_enemy(pickweight(weights), pick(free_turfs))

/obj/structure/pve_nest_heart/obj_destruction(damage_flag)
	var/datum/game_mode/pve/mode = get_pve_mode()
	mode?.on_nest_heart_destroyed()
	return ..()

/datum/game_mode/pve/proc/add_nest_node(obj/structure/alien/weeds/node/pve/node)
	nest_nodes += node
	RegisterSignal(node, COMSIG_QDELETING, PROC_REF(on_nest_node_deleted))

/datum/game_mode/pve/proc/on_nest_node_deleted(obj/structure/alien/weeds/node/pve/node)
	SIGNAL_HANDLER
	nest_nodes -= node

/datum/game_mode/pve/proc/on_nest_node_destroyed(obj/structure/alien/weeds/node/pve/node)
	if(finished)
		return
	for(var/account_key in player_accounts)
		var/datum/pve_account/account = player_accounts[account_key]
		account.add_credits(PVE_NODE_REWARD)
	if(wave_active)
		contract?.on_node_destroyed(src)
	broadcast(span_boldnotice("Узел гнезда выжжен! Каждый получает [PVE_NODE_REWARD] кредитов. Узлов на поле: [length(nest_nodes) - 1]."))

/datum/game_mode/pve/proc/nest_frontier_x()
	. = nest_edge_x
	for(var/obj/structure/alien/weeds/node/pve/node as anything in nest_nodes)
		. = min(., node.x)

/datum/game_mode/pve/proc/nest_at_gates()
	return length(nest_nodes) && nest_frontier_x() <= base_edge_x + PVE_NEST_GATE_DISTANCE

/datum/game_mode/pve/proc/grow_nest()
	if(wave < PVE_NEST_GROWTH_START_WAVE || wave >= PVE_FINAL_WAVE)
		return
	var/frontier = nest_frontier_x()
	var/target_x = max(base_edge_x + PVE_NEST_GATE_DISTANCE, frontier - PVE_NEST_GROWTH_STEP)
	var/list/turf/candidates = list()
	for(var/turf/tile as anything in drop_turfs)
		if(tile.x >= target_x && tile.x <= frontier && !(locate(/obj/structure/alien/weeds/node) in tile) && !tile.is_blocked_turf())
			candidates += tile
	var/amount = min(1 + round(wave / PVE_NEST_WAVES_PER_EXTRA_NODE), PVE_NEST_MAX_NODES - length(nest_nodes))
	var/grown = 0
	for(var/i in 1 to amount)
		if(!length(candidates))
			break
		add_nest_node(new /obj/structure/alien/weeds/node/pve(pick_n_take(candidates)))
		grown++
	if(!grown)
		return
	if(nest_at_gates())
		broadcast(span_userdanger("Гнездо разрослось до самого лагеря! Узлов на поле: [length(nest_nodes)]. Пока их не выжгут, волны будут крупнее."), 'sound/effects/siren-spooky.ogg')
		return
	broadcast(span_warning("Гнездо разрастается к лагерю! Узлов на поле: [length(nest_nodes)]. Выжгите их, пока они не дотянулись до лагеря."))

/datum/game_mode/pve/proc/on_nest_heart_destroyed()
	if(finished)
		return
	banner("СЕРДЦЕ ГНЕЗДА РАЗРУШЕНО", "#ffd040")
	broadcast(span_boldannounceic("Сердце гнезда разрушено! Туман корчится и отступает."), 'sound/effects/explosion_distant.ogg')
	spawn_queue.Cut()
	boss_type = null
	treasure_spawn_at = 0
	for(var/mob/living/simple_animal/hostile/pve/enemy as anything in active_enemies.Copy())
		new /obj/effect/temp_visual/small_smoke/halfsecond(get_turf(enemy))
		qdel(enemy)

#undef PVE_NEST_GROWTH_START_WAVE
#undef PVE_NEST_GROWTH_STEP
#undef PVE_NEST_WAVES_PER_EXTRA_NODE
#undef PVE_NEST_MAX_NODES
#undef PVE_NEST_GATE_DISTANCE
#undef PVE_NODE_REWARD
#undef PVE_HEART_BASE_INTEGRITY
#undef PVE_HEART_INTEGRITY_PER_PLAYER
#undef PVE_HEART_SPAWN_INTERVAL
#undef PVE_HEART_SPAWN_AMOUNT
#undef PVE_HEART_MAX_ENEMIES
