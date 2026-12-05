/datum/unit_test/pve_survival
	var/datum/game_mode/previous_mode
	var/datum/game_mode/pve/mode
	var/previous_force_ending

/datum/unit_test/pve_survival/Run()
	previous_mode = SSticker.mode
	previous_force_ending = SSticker.force_ending
	mode = allocate(/datum/game_mode/pve)
	SSticker.mode = mode
	TEST_ASSERT(mode.pre_setup(), "PvE arena failed to load.")
	TEST_ASSERT_NOTNULL(mode.core, "PvE arena has no beacon.")
	TEST_ASSERT(length(mode.player_spawns) >= 4, "PvE arena has too few player spawns.")
	TEST_ASSERT(length(mode.enemy_spawns) >= 4, "PvE arena has too few enemy spawns.")
	TEST_ASSERT(length(mode.drop_turfs), "PvE arena has no supply drop turfs.")
	TEST_ASSERT_EQUAL(length(mode.classes), 7, "Unexpected PvE class count.")
	var/turf/player_spawn = mode.player_spawns[1]
	var/turf/enemy_spawn = mode.enemy_spawns[1]
	TEST_ASSERT(player_spawn.x < enemy_spawn.x, "Players must spawn to the left of enemies.")
	TEST_ASSERT_NOTNULL(mode.flow_field.distance_at(enemy_spawn), "Enemy spawns cannot reach the base.")
	var/cover_found = FALSE
	for(var/turf/tile as anything in block(locate(1, 1, mode.arena_z), locate(world.maxx, world.maxy, mode.arena_z)))
		if((locate(/obj/structure/flora/rock/pve) in tile) || (locate(/obj/structure/barricade/sandbags) in tile))
			cover_found = TRUE
			break
	TEST_ASSERT(cover_found, "The field got no random cover.")
	mode.start_difficulty_vote()
	TEST_ASSERT(mode.vote_timer, "The difficulty vote did not start.")
	mode.resolve_vote()
	TEST_ASSERT_EQUAL(mode.difficulty, PVE_DIFFICULTY_VETERAN, "An empty difficulty vote did not fall back to veteran.")
	TEST_ASSERT_NULL(mode.vote_timer, "The resolved vote kept its timer.")

	var/mob/living/carbon/human/player = allocate(/mob/living/carbon/human, player_spawn)
	player.mind_initialize()
	var/datum/outfit/pve/outfit = allocate(/datum/outfit/pve)
	outfit.equip(player)
	var/datum/pve_account/account = mode.get_account(player)
	TEST_ASSERT_NOTNULL(account, "Equipping the PvE outfit did not register an account.")
	TEST_ASSERT_EQUAL(account.credits, 200, "Unexpected starting credits.")
	TEST_ASSERT(mode.choose_class(account, PVE_CLASS_ASSAULT), "Choosing a class failed.")
	TEST_ASSERT(istype(player.wear_suit, /obj/item/clothing/suit/armor/vest), "Assault class did not equip its vest.")
	TEST_ASSERT(!mode.choose_class(account, PVE_CLASS_MEDIC), "A class was chosen twice.")
	TEST_ASSERT_EQUAL(mode.class_slots_left(PVE_CLASS_LEADER), 1, "The squad leader slot is not open.")
	mode.register_player(player)
	TEST_ASSERT_EQUAL(account.credits, 200, "Registering a player twice must preserve the balance.")

	var/obj/machinery/computer/pve_shop/armory/armory
	for(var/obj/machinery/computer/pve_shop/armory/candidate as anything in SSmachines.get_by_type(/obj/machinery/computer/pve_shop/armory))
		if(candidate.z == mode.arena_z)
			armory = candidate
			break
	TEST_ASSERT_NOTNULL(armory, "PvE arena has no armory terminal.")
	player.forceMove(get_step(armory, SOUTH))
	TEST_ASSERT(armory.purchase(player, "[/datum/pve_product/weapon/mosin]"), "An affordable purchase failed.")
	TEST_ASSERT_EQUAL(account.credits, 35, "The assault weapon discount was not applied.")
	TEST_ASSERT(!armory.purchase(player, "[/datum/pve_product/weapon/sniper]"), "A class-locked product was sold to another class.")
	TEST_ASSERT(!armory.purchase(player, "[/datum/pve_product/armor/heavy]"), "An unaffordable purchase succeeded.")
	TEST_ASSERT(!armory.purchase(player, "[/datum/pve_product/medicine/firstaid]"), "The armory sold a medbay product.")
	TEST_ASSERT_EQUAL(account.credits, 35, "A failed purchase changed the balance.")
	player.forceMove(player_spawn)
	TEST_ASSERT(!armory.purchase(player, "[/datum/pve_product/ammo/pistol]"), "A remote purchase succeeded.")

	var/obj/machinery/computer/pve_shop/command/command
	for(var/obj/machinery/computer/pve_shop/command/candidate as anything in SSmachines.get_by_type(/obj/machinery/computer/pve_shop/command))
		if(candidate.z == mode.arena_z)
			command = candidate
			break
	TEST_ASSERT_NOTNULL(command, "PvE arena has no command terminal.")
	player.forceMove(get_step(command, SOUTH))
	account.credits = 1000
	var/base_max_health = player.maxHealth
	TEST_ASSERT(command.purchase(player, "[/datum/pve_product/upgrade/toughness]"), "Buying an upgrade failed.")
	TEST_ASSERT_EQUAL(account.upgrade_level(PVE_UPGRADE_TOUGHNESS), 1, "The upgrade level was not recorded.")
	TEST_ASSERT_EQUAL(player.maxHealth, base_max_health + 15, "The toughness upgrade did not raise max health.")
	TEST_ASSERT(command.purchase(player, "[/datum/pve_product/upgrade/sprint]"), "Buying the sprint upgrade failed.")
	TEST_ASSERT(!command.purchase(player, "[/datum/pve_product/upgrade/sprint]"), "An upgrade was bought past its max level.")
	account.credits = 35
	player.forceMove(player_spawn)

	mode.started = TRUE
	mode.next_wave_time = world.time + 1 MINUTES
	mode.process()
	TEST_ASSERT_EQUAL(mode.wave, 0, "A wave started before preparation ended.")
	mode.next_wave_time = world.time
	mode.process()
	TEST_ASSERT_EQUAL(mode.wave, 1, "The first wave did not start.")
	TEST_ASSERT(mode.wave_active, "The first wave did not activate.")
	TEST_ASSERT(length(mode.spawn_queue), "The first wave has no enemies.")
	mode.process()
	TEST_ASSERT(length(mode.active_enemies), "No enemies spawned during the wave.")
	var/mob/living/simple_animal/hostile/pve/enemy = mode.active_enemies[1]
	TEST_ASSERT(enemy.CanAttack(player), "Enemies cannot attack defenders.")
	TEST_ASSERT(mode.core in enemy.ListTargets(), "Enemies cannot see the beacon.")
	var/turf/next_turf = mode.flow_field.next_step(enemy)
	TEST_ASSERT_NOTNULL(next_turf, "The flow field gives enemies no route.")
	TEST_ASSERT(mode.flow_field.distance_at(next_turf) < mode.flow_field.distance_at(get_turf(enemy)), "The flow field leads enemies away from defenders.")

	enemy.note_attacker(player)
	var/expected_credits = account.credits + enemy.bounty
	enemy.death()
	TEST_ASSERT_EQUAL(account.kills, 1, "A kill was not attributed.")
	TEST_ASSERT_EQUAL(account.credits, expected_credits, "A kill bounty was not paid.")

	mode.spawn_queue.Cut()
	for(var/mob/living/remaining_enemy as anything in mode.active_enemies.Copy())
		qdel(remaining_enemy)
	var/datum/pve_contract/flawless = new /datum/pve_contract/flawless
	mode.contract = flawless
	var/obj/item/organ/external/arm = player.get_organ(BODY_ZONE_L_ARM)
	arm.droplimb(TRUE, DROPLIMB_SHARP, FALSE, TRUE, TRUE)
	TEST_ASSERT_NULL(player.get_organ(BODY_ZONE_L_ARM), "The arm was not removed.")
	player.death()
	TEST_ASSERT_EQUAL(account.deaths, 1, "A defender death was not counted.")
	TEST_ASSERT(flawless.failed, "A defender death did not fail the flawless contract.")
	expected_credits = account.credits + round((60 + 15) / 2)
	mode.complete_wave()
	TEST_ASSERT(!mode.wave_active, "Preparation did not resume after clearing the wave.")
	TEST_ASSERT_NULL(mode.contract, "The wave contract was not cleared.")
	TEST_ASSERT_EQUAL(account.credits, expected_credits, "A fallen defender did not get half of the wave reward.")
	var/mob/living/carbon/human/respawned = account.get_body()
	TEST_ASSERT(ishuman(respawned) && respawned != player, "A fallen defender was revived in place instead of getting a fresh body.")
	TEST_ASSERT(istype(player.wear_suit, /obj/item/clothing/suit/armor/vest), "The fallen body lost its gear on respawn.")
	TEST_ASSERT(istype(respawned.wear_suit, /obj/item/clothing/suit/armor/vest), "The fresh body did not get its class kit.")
	player = respawned
	TEST_ASSERT(player.stat != DEAD, "A fallen defender was not revived after the wave.")
	TEST_ASSERT(get_turf(player) in mode.player_spawns, "A revived defender was not returned to the base.")
	TEST_ASSERT_EQUAL(player.maxHealth, base_max_health + 15, "The toughness upgrade was lost on revival.")
	TEST_ASSERT_NOTNULL(player.get_organ(BODY_ZONE_L_ARM), "A revived defender did not regrow a lost arm.")

	var/obj/item/organ/external/survivor_arm = player.get_organ(BODY_ZONE_R_ARM)
	survivor_arm.droplimb(TRUE, DROPLIMB_SHARP, FALSE, TRUE, TRUE)
	player.apply_damage(40, BRUTE, BODY_ZONE_CHEST)
	mode.restore_survivors()
	TEST_ASSERT_NOTNULL(player.get_organ(BODY_ZONE_R_ARM), "A surviving defender did not regrow a lost arm after the wave.")
	TEST_ASSERT_EQUAL(player.getBruteLoss(), 0, "A surviving defender was not healed after the wave.")
	TEST_ASSERT_EQUAL(player.maxHealth, base_max_health + 15, "The toughness upgrade was lost on restoration.")

	var/obj/machinery/autodoc/pve/autodoc
	for(var/obj/machinery/autodoc/pve/candidate as anything in SSmachines.get_by_type(/obj/machinery/autodoc/pve))
		if(candidate.z == mode.arena_z)
			autodoc = candidate
			break
	TEST_ASSERT_NOTNULL(autodoc, "PvE arena has no autodoc.")
	TEST_ASSERT(autodoc.get_fuel() > 0, "The PvE autodoc starts without synthflesh.")
	TEST_ASSERT(autodoc.allowed(player), "The PvE autodoc is locked for defenders.")

	var/obj/machinery/computer/pve_shop/mutations/mutations
	for(var/obj/machinery/computer/pve_shop/mutations/candidate as anything in SSmachines.get_by_type(/obj/machinery/computer/pve_shop/mutations))
		if(candidate.z == mode.arena_z)
			mutations = candidate
			break
	TEST_ASSERT_NOTNULL(mutations, "PvE arena has no mutation terminal.")
	var/turf/previous_turf = get_turf(player)
	player.forceMove(get_step(mutations, EAST))
	var/credits_before_mutation = account.credits
	account.credits = 8000
	TEST_ASSERT(mutations.purchase(player, "[/datum/pve_product/mutation/changeling]"), "Buying the changeling mutation failed.")
	TEST_ASSERT(ischangeling(player), "The changeling mutation did not make a changeling.")
	TEST_ASSERT(!mutations.purchase(player, "[/datum/pve_product/mutation/vampire]"), "A defender mutated twice.")
	TEST_ASSERT_EQUAL(account.credits, 4000, "The mutation price was not charged once.")
	player.mind.remove_antag_datum(/datum/antagonist/changeling)
	account.credits = credits_before_mutation
	player.forceMove(previous_turf)

	var/datum/pve_contract/beacon/beacon_contract = allocate(/datum/pve_contract/beacon)
	beacon_contract.start(mode)
	beacon_contract.on_core_damage(mode, 10)
	TEST_ASSERT(beacon_contract.is_complete(mode), "Light beacon damage failed the beacon contract.")
	beacon_contract.on_core_damage(mode, mode.core.max_integrity)
	TEST_ASSERT(!beacon_contract.is_complete(mode), "Heavy beacon damage did not fail the beacon contract.")

	mode.wave = 4
	mode.next_brood = PVE_BROOD_FOG
	mode.start_wave(1)
	TEST_ASSERT_EQUAL(mode.boss_type, /mob/living/simple_animal/hostile/pve/boss/broodmother, "The fifth wave has no boss.")
	mode.spawn_boss(1)
	TEST_ASSERT(istype(mode.active_boss, /mob/living/simple_animal/hostile/pve/boss/broodmother), "The boss did not spawn.")
	TEST_ASSERT_EQUAL(mode.boss_for_wave(5, PVE_BROOD_HIVE), /mob/living/simple_animal/hostile/pve/boss/praetorian, "A hive boss wave has no hive boss.")
	mode.wave_brood = PVE_BROOD_HIVE
	for(var/mob/living/simple_animal/hostile/pve/queued as anything in mode.build_wave_queue(4))
		TEST_ASSERT_EQUAL(initial(queued.brood), PVE_BROOD_HIVE, "A hive wave queued a creature of another brood.")

	var/enemies_before = length(mode.active_enemies)
	var/mob/living/simple_animal/hostile/pve/carrier/carrier = mode.spawn_enemy(/mob/living/simple_animal/hostile/pve/carrier)
	carrier.death()
	TEST_ASSERT_EQUAL(length(mode.active_enemies), enemies_before + 3, "A dead carrier did not release its swarm.")
	enemies_before = length(mode.active_enemies)
	var/mob/living/simple_animal/hostile/pve/armored/golem = mode.spawn_enemy(/mob/living/simple_animal/hostile/pve/armored)
	golem.death()
	TEST_ASSERT_EQUAL(length(mode.active_enemies), enemies_before + 2, "A dead golem did not split into shards.")
	var/mob/living/simple_animal/hostile/pve/armored/shard/shard = locate() in mode.active_enemies
	shard.death()
	TEST_ASSERT_EQUAL(length(mode.active_enemies), enemies_before + 1, "A golem shard split again.")
	var/mob/living/simple_animal/hostile/pve/bomber/bloater = mode.spawn_enemy(/mob/living/simple_animal/hostile/pve/bomber)
	var/turf/bloater_turf = get_turf(bloater)
	bloater.death()
	TEST_ASSERT_NOTNULL(locate(/obj/effect/pve_fog_cloud) in bloater_turf, "A bloater left no toxic cloud.")
	mode.spawn_treasure()
	var/mob/living/simple_animal/hostile/pve/treasure/wisp = locate() in mode.active_enemies
	TEST_ASSERT_NOTNULL(wisp, "The treasure wisp did not spawn.")
	wisp.escape()
	TEST_ASSERT(!(wisp in mode.active_enemies), "An escaped treasure wisp stayed in the wave.")

	var/obj/machinery/porta_turret/syndicate/pve/turret = allocate(/obj/machinery/porta_turret/syndicate/pve, get_step(player, EAST))
	mode.active_boss.forceMove(get_step(turret, EAST))
	TEST_ASSERT_EQUAL(turret.assess_living(player), TURRET_NOT_TARGET, "Turrets target defenders.")
	TEST_ASSERT_EQUAL(turret.assess_living(mode.active_boss), TURRET_PRIORITY_TARGET, "Turrets ignore wave enemies.")
	var/obj/projectile/bullet/pve_iff/bullet = allocate(/obj/projectile/bullet/pve_iff/smartgun, get_turf(turret))
	var/previous_damage = player.getBruteLoss()
	bullet.prehit(player)
	player.bullet_act(bullet)
	TEST_ASSERT_EQUAL(player.getBruteLoss(), previous_damage, "IFF bullets hurt a defender.")
	bullet.prehit(mode.active_boss)
	TEST_ASSERT(!bullet.nodamage, "A turret bullet stayed harmless after passing a defender.")
	var/obj/projectile/bullet/stray = allocate(/obj/projectile/bullet, get_turf(player))
	stray.firer = player
	stray.starting = locate(mode.active_boss.x + 15, mode.active_boss.y, mode.active_boss.z)
	stray.def_zone = BODY_ZONE_PRECISE_L_FOOT
	for(var/i in 1 to 20)
		TEST_ASSERT(!mode.active_boss.projectile_allow_through(stray, WEST), "A defender's bullet missed a living enemy by accuracy roll.")
	var/datum/pve_product/structure/turret/turret_product = mode.products["[/datum/pve_product/structure/turret]"]
	var/list/turret_entry = turret_product.ui_entry()
	TEST_ASSERT_NOTNULL(turret_entry["icon_state"], "Deployable kits have no shop preview.")

	var/obj/item/flamethrower/full/tank/pve/flamer = allocate(/obj/item/flamethrower/full/tank/pve, get_turf(player))
	var/fuel = flamer.ptank.air_contents.toxins()
	var/boss_health = mode.active_boss.health
	var/player_health = player.health
	flamer.default_ignite(get_turf(mode.active_boss))
	flamer.default_ignite(get_turf(player))
	TEST_ASSERT(mode.active_boss.health < boss_health, "The flamethrower did not burn an enemy.")
	TEST_ASSERT(mode.active_boss.has_status_effect(/datum/status_effect/pve_burning), "The flamethrower did not ignite an enemy.")
	TEST_ASSERT_EQUAL(player.health, player_health, "The flamethrower burned a defender.")
	TEST_ASSERT(flamer.ptank.air_contents.toxins() < fuel, "The flamethrower used no fuel.")

	var/mob/living/simple_animal/hostile/pve/grunt/veteran_grunt = mode.spawn_enemy(/mob/living/simple_animal/hostile/pve/grunt)
	mode.difficulty = PVE_DIFFICULTY_NIGHTMARE
	var/mob/living/simple_animal/hostile/pve/grunt/nightmare_grunt = mode.spawn_enemy(/mob/living/simple_animal/hostile/pve/grunt)
	TEST_ASSERT(nightmare_grunt.maxHealth > veteran_grunt.maxHealth || nightmare_grunt.elite || veteran_grunt.elite, "Nightmare difficulty did not toughen enemies.")
	mode.difficulty = PVE_DIFFICULTY_VETERAN
	qdel(veteran_grunt)
	qdel(nightmare_grunt)
	var/mob/living/simple_animal/hostile/pve/hive/drone/evolving_drone = mode.spawn_enemy(/mob/living/simple_animal/hostile/pve/hive/drone)
	var/enemies_before_evolution = length(mode.active_enemies)
	evolving_drone.evolve()
	TEST_ASSERT(QDELETED(evolving_drone), "An evolving drone stayed in its old form.")
	TEST_ASSERT_EQUAL(length(mode.active_enemies), enemies_before_evolution, "Evolution changed the enemy count.")

	QDEL_NULL(player.head)
	var/mob/living/simple_animal/hostile/pve/hive/facehugger/hugger = mode.spawn_enemy(/mob/living/simple_animal/hostile/pve/hive/facehugger, get_step(player, NORTH))
	hugger.target = player
	hugger.AttackingTarget()
	var/obj/item/organ/internal/body_egg/pve_embryo/embryo = player.get_int_organ(/obj/item/organ/internal/body_egg/pve_embryo)
	TEST_ASSERT_NOTNULL(embryo, "A facehugger did not implant an embryo.")
	TEST_ASSERT(QDELETED(hugger), "A facehugger survived implanting its embryo.")
	var/enemies_before_burst = length(mode.active_enemies)
	embryo.burst_at = world.time
	embryo.egg_process()
	TEST_ASSERT_NULL(player.get_int_organ(/obj/item/organ/internal/body_egg/pve_embryo), "The embryo stayed inside after bursting.")
	TEST_ASSERT_EQUAL(length(mode.active_enemies), enemies_before_burst + 1, "A burst embryo released no chestburster.")
	player.rejuvenate()

	var/perk_base_health = player.maxHealth
	mode.grant_perk(/datum/pve_perk/rations)
	TEST_ASSERT(mode.has_perk(/datum/pve_perk/rations), "A granted team perk was not recorded.")
	TEST_ASSERT_EQUAL(player.maxHealth, perk_base_health + 20, "The rations perk did not raise max health.")
	mode.team_fund = 1000
	account.credits = 0
	player.forceMove(get_step(command, SOUTH))
	TEST_ASSERT(command.purchase(player, "[/datum/pve_product/support/air_strike]"), "The team fund did not pay for support.")
	TEST_ASSERT_EQUAL(mode.team_fund, 300, "The air strike was not charged to the team fund.")
	player.forceMove(player_spawn)

	var/mob/living/simple_animal/hostile/pve/hive/drone/drone = mode.spawn_enemy(/mob/living/simple_animal/hostile/pve/hive/drone, get_step(player, EAST))
	ADD_TRAIT(player, TRAIT_KNOCKEDOUT, UID())
	player.update_stat()
	TEST_ASSERT_EQUAL(player.stat, UNCONSCIOUS, "The defender did not fall unconscious.")
	TEST_ASSERT(drone.start_capture(player), "A drone failed to grab a downed defender.")
	TEST_ASSERT_EQUAL(player.pulledby, drone, "The captured defender is not being dragged.")
	TEST_ASSERT(!drone.CanAttack(player), "Enemies keep attacking a captured defender.")
	drone.cocoon_captive()
	TEST_ASSERT(istype(player.buckled, /obj/structure/bed/nest), "A captured defender was not cocooned.")
	TEST_ASSERT_NOTNULL(player.get_int_organ(/obj/item/organ/internal/body_egg/pve_embryo), "A cocooned defender got no embryo.")
	TEST_ASSERT_NULL(drone.captive, "The drone kept its captive after cocooning.")
	var/obj/structure/bed/nest/cocoon = player.buckled
	cocoon.unbuckle_mob(player, force = TRUE)
	qdel(cocoon)
	var/obj/item/organ/internal/body_egg/pve_embryo/cocoon_embryo = player.get_int_organ(/obj/item/organ/internal/body_egg/pve_embryo)
	cocoon_embryo.remove(player)
	qdel(cocoon_embryo)
	REMOVE_TRAIT(player, TRAIT_KNOCKEDOUT, UID())
	player.rejuvenate()
	player.forceMove(player_spawn)

	var/datum/pve_mission/cargo/cargo = new
	TEST_ASSERT(cargo.start(mode, mode.drop_turfs[1]), "The cargo mission failed to start.")
	mode.mission = cargo
	var/obj/structure/closet/crate/pve_cargo/crate = cargo.mission_atoms[1]
	var/fund_before_cargo = mode.team_fund
	crate.forceMove(player_spawn)
	TEST_ASSERT_NULL(mode.mission, "Delivering the cargo did not complete the mission.")
	TEST_ASSERT_EQUAL(mode.team_fund, fund_before_cargo + 100, "The cargo mission paid nothing into the team fund.")
	TEST_ASSERT(!QDELETED(crate), "The delivered cargo crate was deleted.")
	qdel(crate)
	var/datum/pve_mission/scout/scout_mission = new
	TEST_ASSERT(scout_mission.start(mode, mode.drop_turfs[1]), "The scout mission failed to start.")
	mode.mission = scout_mission
	var/mob/living/carbon/human/scout = scout_mission.mission_atoms[1]
	TEST_ASSERT_EQUAL(scout.stat, UNCONSCIOUS, "The wounded scout is not unconscious.")
	mode.finish_mission(FALSE)
	TEST_ASSERT(QDELETED(scout), "A failed mission left its scout behind.")

	TEST_ASSERT_NOTNULL(mode.nest_heart, "The nest has no heart.")
	var/heart_integrity = mode.nest_heart.obj_integrity
	mode.nest_heart.take_damage(500)
	TEST_ASSERT_EQUAL(mode.nest_heart.obj_integrity, heart_integrity, "The veiled nest heart took damage.")
	var/nodes_before = length(mode.nest_nodes)
	mode.grow_nest()
	TEST_ASSERT(length(mode.nest_nodes) > nodes_before, "The nest did not grow after a wave.")
	var/obj/structure/alien/weeds/node/pve/node = mode.nest_nodes[length(mode.nest_nodes)]
	TEST_ASSERT(istype(get_area(node), /area/pve/field), "A nest node grew outside the field.")
	var/credits_before_node = account.credits
	node.take_damage(node.max_integrity)
	TEST_ASSERT(!(node in mode.nest_nodes), "A destroyed nest node stayed registered.")
	TEST_ASSERT_EQUAL(account.credits, credits_before_node + 20, "Destroying a nest node paid no reward.")

	mode.wave = PVE_FINAL_WAVE - 1
	mode.start_wave(1)
	TEST_ASSERT(mode.nest_heart.exposed, "The final wave did not expose the nest heart.")
	mode.spawn_queue.Cut()
	mode.boss_type = null
	for(var/mob/living/remaining_enemy as anything in mode.active_enemies.Copy())
		qdel(remaining_enemy)
	mode.process()
	TEST_ASSERT(mode.wave_active, "The final wave ended while the nest heart was still alive.")
	mode.nest_heart.take_damage(100)
	TEST_ASSERT(mode.nest_heart.obj_integrity < mode.nest_heart.max_integrity, "The exposed nest heart took no damage.")

	player.death()
	mode.process()
	TEST_ASSERT(mode.finished, "PvE did not end after all defenders died.")
	TEST_ASSERT(!mode.victory, "A wipe was counted as a victory.")

/datum/unit_test/pve_survival/Destroy()
	mode.started = FALSE
	SSticker.mode = previous_mode
	SSticker.force_ending = previous_force_ending
	previous_mode = null
	mode = null
	return ..()
