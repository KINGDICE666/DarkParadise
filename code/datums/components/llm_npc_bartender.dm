#define BARTENDER_BAR_RANGE 9
#define BARTENDER_DRINK_VOLUME 30
#define BARTENDER_RECIPE_DEPTH 3

/datum/component/llm_npc/bartender
	var/list/known_drinks = list()

/datum/component/llm_npc/bartender/Initialize(persona)
	return ..(persona, get_area(parent))

/datum/component/llm_npc/bartender/role_instructions()
	return {"

You are the bartender of this bar: stay in it, serve customers and keep it tidy. Talk about drinks, recommend some and tell what they are made of; you know the recipes of every drink on your menu.
mix target=drink id from the menu item=person: make the drink and hand it to that person. Leave item empty to keep the drink in your hand and then put it on a table with put target=table. Always make menu drinks with mix, even if a bottle is around: you take a clean glass and the shaker, pour, shake and fill the glass by yourself.
Customers may tip you: when someone leaves money for you, thank them, take it and stash it.
You keep a double-barreled shotgun with beanbag shells to protect the bar: shoot whoever attacks you or your customers or wrecks the bar, then tell them to get out."}

/datum/component/llm_npc/bartender/role_names()
	return list("бармен")

/datum/component/llm_npc/bartender/describe_role(list/situation)
	known_drinks = list()
	var/list/dispensers = find_dispensers()
	if(!length(dispensers))
		situation += "There are no drink dispensers near you, you cannot mix drinks now."
		return
	var/list/available = available_reagents(dispensers)
	var/list/menu = list()
	for(var/drink in available | recipes())
		if(!is_drink(drink) || !add_ingredients(drink, 1, available, list(), 0))
			continue
		var/datum/reagent/reagent = GLOB.chemical_reagents_list[drink]
		var/id = "d[length(known_drinks) + 1]"
		known_drinks[id] = drink
		menu += "[id] [reagent.name]"
	situation += "Drinks you can make: [menu.Join(", ")]."
	if(!find_container(/obj/item/reagent_containers/cup/glass/drinkingglass) && !find_glass_vendor())
		situation += "There are no clean glasses around."

/datum/component/llm_npc/bartender/make_steps(list/raw_step)
	if(raw_step["do"] != "mix")
		return ..()
	var/drink_id = raw_step["target"]
	var/customer_id = raw_step["item"]
	if(!find_drink(drink_id))
		drink_id = raw_step["item"]
		customer_id = raw_step["target"]
	var/list/steps = plan_drink(find_drink(drink_id), drink_id)
	var/mob/living/customer = find_atom(customer_id)
	if(length(steps) && isliving(customer) && customer != parent)
		steps += list(make_step("give", customer, find_atom(drink_id)))
	return steps

/datum/component/llm_npc/bartender/do_step(action, atom/target, obj/item/item)
	switch(action)
		if("dispense")
			return dispense(target, item)
		if("pour")
			return pour(item, target)
		if("vend")
			return vend_glass(target)
		if("mix")
			plan.Insert(1, plan_drink(current_step["drink"], allow_vend = FALSE))
			return TRUE
	return ..()

/datum/component/llm_npc/bartender/proc/recipes()
	var/static/list/recipes
	if(recipes)
		return recipes
	recipes = list()
	for(var/reagent in GLOB.chemical_reactions_list)
		for(var/datum/chemical_reaction/reaction as anything in GLOB.chemical_reactions_list[reagent])
			if(!reaction.result || !reaction.result_amount || recipes[reaction.result])
				continue
			if(reaction.min_temp > T20C || reaction.max_temp < T20C || reaction.required_container || reaction.required_other || reaction.required_blood_group || reaction.required_blood_species)
				continue
			recipes[reaction.result] = reaction
	return recipes

/datum/component/llm_npc/bartender/proc/is_drink(reagent_type)
	var/static/list/generic_drinks = list(
		/datum/reagent/consumable/drink,
		/datum/reagent/consumable/drink/cold,
		/datum/reagent/consumable/ethanol,
	)
	if(reagent_type in generic_drinks)
		return FALSE
	if(reagent_type == /datum/reagent/water)
		return TRUE
	return ispath(reagent_type, /datum/reagent/consumable/drink) || ispath(reagent_type, /datum/reagent/consumable/ethanol)

/datum/component/llm_npc/bartender/proc/add_ingredients(reagent_type, amount, list/available, list/ingredients, depth)
	if(reagent_type in available)
		ingredients[reagent_type] += amount
		return TRUE
	if(depth >= BARTENDER_RECIPE_DEPTH)
		return FALSE
	var/list/known_recipes = recipes()
	var/datum/chemical_reaction/reaction = known_recipes[reagent_type]
	if(!reaction)
		return FALSE
	for(var/catalyst in reaction.required_catalysts)
		if(!add_ingredients(catalyst, reaction.required_catalysts[catalyst], available, ingredients, depth + 1))
			return FALSE
	var/multiplier = amount / reaction.result_amount
	for(var/required in reaction.required_reagents)
		if(!add_ingredients(required, reaction.required_reagents[required] * multiplier, available, ingredients, depth + 1))
			return FALSE
	return TRUE

/datum/component/llm_npc/bartender/proc/needs_shaking(reagent_type, list/available, depth)
	if((reagent_type in available) || depth >= BARTENDER_RECIPE_DEPTH)
		return FALSE
	var/list/known_recipes = recipes()
	var/datum/chemical_reaction/reaction = known_recipes[reagent_type]
	if(!reaction)
		return FALSE
	if(reaction.requires_shaking)
		return TRUE
	for(var/required in reaction.required_reagents | reaction.required_catalysts)
		if(needs_shaking(required, available, depth + 1))
			return TRUE
	return FALSE

/datum/component/llm_npc/bartender/proc/find_drink(id)
	if(!istext(id) || !id)
		return
	if(known_drinks[id])
		return known_drinks[id]
	for(var/known_id in known_drinks)
		var/datum/reagent/reagent = GLOB.chemical_reagents_list[known_drinks[known_id]]
		if(cmptext(reagent.name, id))
			return known_drinks[known_id]

/datum/component/llm_npc/bartender/proc/find_dispensers()
	var/mob/living/npc = parent
	var/list/dispensers = list()
	for(var/obj/machinery/chem_dispenser/dispenser in range(BARTENDER_BAR_RANGE, npc))
		if(dispenser.is_drink && dispenser.is_operational())
			dispensers += dispenser
	return dispensers

/datum/component/llm_npc/bartender/proc/available_reagents(list/dispensers)
	var/list/available = list()
	for(var/obj/machinery/chem_dispenser/dispenser as anything in dispensers)
		available |= dispenser.dispensable_reagents
	return available

/datum/component/llm_npc/bartender/proc/find_container(container_type, allow_used = FALSE)
	var/mob/living/npc = parent
	var/list/reserved = list()
	for(var/id in known_drinks)
		var/datum/weakref/glass_ref = known_atoms[id]
		reserved += glass_ref?.resolve()
	for(var/obj/item/reagent_containers/container in npc.get_all_gear())
		if(istype(container, container_type) && !(container in reserved) && (allow_used || !container.reagents.total_volume))
			return container
	var/list/candidates = list()
	for(var/obj/item/thing in range(BARTENDER_BAR_RANGE, npc))
		if(isstorage(thing))
			candidates += thing.contents
		else
			candidates += thing
	var/obj/item/reagent_containers/best
	for(var/obj/item/reagent_containers/container in candidates)
		if(!istype(container, container_type) || (container in reserved) || (!allow_used && container.reagents.total_volume))
			continue
		if(!best || get_dist(npc, container) < get_dist(npc, best))
			best = container
	return best

/datum/component/llm_npc/bartender/proc/find_glass_vendor()
	var/mob/living/npc = parent
	for(var/obj/machinery/vending/vendor in range(BARTENDER_BAR_RANGE, npc))
		if(vendor.is_operational() && glass_record(vendor))
			return vendor

/datum/component/llm_npc/bartender/proc/glass_record(obj/machinery/vending/vendor)
	for(var/datum/data/vending_product/record as anything in vendor.product_records)
		if(record.amount && ispath(record.product_path, /obj/item/reagent_containers/cup/glass/drinkingglass))
			return record

/datum/component/llm_npc/bartender/proc/vend_glass(obj/machinery/vending/vendor)
	var/mob/living/npc = parent
	if(!istype(vendor) || !vendor.vend_ready || !free_active_hand())
		return FALSE
	var/datum/data/vending_product/record = glass_record(vendor)
	if(!record)
		return FALSE
	vendor.vend(record, npc)
	return TRUE

/datum/component/llm_npc/bartender/proc/plan_drink(drink, drink_id, allow_vend = TRUE)
	if(!drink)
		fail_plan("(there is no such drink on your menu)")
		return list()
	var/datum/reagent/reagent = GLOB.chemical_reagents_list[drink]
	var/list/dispensers = find_dispensers()
	var/list/available = available_reagents(dispensers)
	var/list/ingredients = list()
	if(!add_ingredients(drink, BARTENDER_DRINK_VOLUME, available, ingredients, 0))
		fail_plan("(you cannot make [reagent.name] here)")
		return list()
	var/obj/item/reagent_containers/glass = find_container(/obj/item/reagent_containers/cup/glass/drinkingglass)
	if(!glass)
		var/obj/machinery/vending/vendor = allow_vend && find_glass_vendor()
		if(vendor)
			return list(
				list("do" = "vend", "target" = WEAKREF(vendor)),
				list("do" = "mix", "drink" = drink),
			)
		fail_plan("(there is no clean glass for [reagent.name])")
		return list()
	var/obj/item/reagent_containers/shaker
	if(needs_shaking(drink, available, 0))
		shaker = find_container(/obj/item/reagent_containers/cup/glass/shaker, allow_used = TRUE)
		if(!shaker)
			fail_plan("(there is no shaker to make [reagent.name])")
			return list()
	if(drink_id)
		known_atoms[drink_id] = WEAKREF(glass)

	var/obj/item/reagent_containers/mixer = shaker || glass
	var/list/steps = list()
	var/obj/machinery/chem_dispenser/current_dispenser
	var/list/portion
	for(var/ingredient in ingredients)
		if(!current_dispenser || !(ingredient in current_dispenser.dispensable_reagents))
			for(var/obj/machinery/chem_dispenser/dispenser as anything in dispensers)
				if(ingredient in dispenser.dispensable_reagents)
					current_dispenser = dispenser
					break
			portion = list()
			steps += list(list("do" = "dispense", "target" = WEAKREF(current_dispenser), "item" = WEAKREF(mixer), "reagents" = portion))
		portion[ingredient] = max(1, round(ingredients[ingredient], 1))
	var/list/first_step = steps[1]
	first_step["empty_first"] = TRUE
	if(shaker)
		steps += list(list("do" = "activate", "item" = WEAKREF(shaker)))
		steps += list(list("do" = "pour", "target" = WEAKREF(glass), "item" = WEAKREF(shaker)))
		steps += list(list("do" = "take", "target" = WEAKREF(glass)))
	return steps

/datum/component/llm_npc/bartender/proc/dispense(obj/machinery/chem_dispenser/dispenser, obj/item/reagent_containers/container)
	var/mob/living/npc = parent
	if(!istype(dispenser) || !hold_in_active_hand(container))
		return FALSE
	if(current_step["empty_first"] && container.reagents.total_volume)
		container.reagents.clear_reagents()
		npc.visible_message(span_notice("[npc] выплёскива[PLUR_ET_YUT(npc)] остатки из [container.declent_ru(GENITIVE)]."))
	npc.ClickOn(dispenser)
	if(dispenser.beaker != container)
		return FALSE
	var/list/portion = current_step["reagents"]
	for(var/reagent in portion)
		if(!dispenser.dispense(reagent, portion[reagent]))
			dispenser.eject_beaker(npc)
			return FALSE
	dispenser.eject_beaker(npc)
	return !!npc.is_in_hands(container)

/datum/component/llm_npc/bartender/proc/pour(obj/item/reagent_containers/shaker, obj/item/reagent_containers/glass)
	var/mob/living/npc = parent
	if(!hold_in_active_hand(shaker) || !shaker.reagents.total_volume)
		return FALSE
	shaker.amount_per_transfer_from_this = max(shaker.possible_transfer_amounts)
	npc.ClickOn(glass)
	return glass.reagents.total_volume > 0

#undef BARTENDER_BAR_RANGE
#undef BARTENDER_DRINK_VOLUME
#undef BARTENDER_RECIPE_DEPTH
