#define BARTENDER_BAR_RANGE 9
#define BARTENDER_DRINK_VOLUME 30
#define BARTENDER_RECIPE_DEPTH 3
#define BARTENDER_ZONE_LIMIT 150
#define BARTENDER_WARN_GRACE (5 SECONDS)
#define BARTENDER_RESHOOT_GRACE (2 SECONDS)
#define BARTENDER_FORGIVE_TIME (2 MINUTES)
#define BARTENDER_OFFENSE_MEMORY (1 MINUTES)
#define BARTENDER_SERVED_LISTED 4
#define BARTENDER_ROOM_LIMIT 80
#define BARTENDER_COUNTER "counter"
#define BARTENDER_BACKROOM "backroom"
#define BARTENDER_HALL "hall"
#define BARTENDER_COUNTER_FRONT 2
#define BARTENDER_CUTOFF_DRUNK (100 SECONDS)
#define BARTENDER_GUN_TROUBLE (30 SECONDS)
#define BARTENDER_CHORE_AFTER (90 SECONDS)
#define BARTENDER_CHORE_COOLDOWN (1 MINUTES)
#define BARTENDER_CHORE_GLASSES 2
#define BARTENDER_VISIT_GAP (10 MINUTES)
#define BARTENDER_GREET_COOLDOWN (30 SECONDS)
#define BARTENDER_REGULAR_ROUNDS 3
#define BARTENDER_REGULAR_DRINKS 8
#define BARTENDER_RECIPE_TIME (2 MINUTES)
#define BARTENDER_REGULARS_FILE "data/llm_npc_regulars.json"
#define BARTENDER_MAX_COUNT 5
#define BARTENDER_MAX_SHOVES 3
#define BARTENDER_NEAR_GLASS 2
#define BARTENDER_DOWNED_GRACE (8 SECONDS)
#define BARTENDER_GLASS_LIMIT 50
#define BARTENDER_ALLOW_TIME (5 MINUTES)
#define BARTENDER_ALLOW_MAX_MINUTES 30
#define BARTENDER_LISTED_WANTED 12
#define BARTENDER_LISTED_SUPPLIES 6

/datum/component/llm_npc/bartender
	var/list/known_drinks = list()
	var/list/wanted_drinks = list()
	var/list/orders = list()
	var/list/served = list()
	var/list/staff_turfs = list()
	var/list/intruders = list()
	var/list/offenders = list()
	var/list/allowed = list()
	var/guard_bar = TRUE
	var/list/counter_turfs = list()
	var/gun_trouble_until = 0
	var/list/seen_visitors = list()
	var/recipe_info
	var/recipe_until = 0
	var/last_request = 0
	COOLDOWN_DECLARE(chore_cooldown)
	COOLDOWN_DECLARE(greet_cooldown)

/datum/component/llm_npc/bartender/Initialize(persona, guard = TRUE)
	guard_bar = guard
	. = ..(persona, get_area(parent))
	if(. == COMPONENT_INCOMPATIBLE)
		return
	build_staff_zone()
	for(var/mob/living/carbon/human/someone in view(BARTENDER_BAR_RANGE, parent))
		seen_visitors[someone.UID()] = world.time

/datum/component/llm_npc/bartender/proc/build_staff_zone()
	var/mob/living/npc = parent
	staff_turfs = list()
	counter_turfs = list()
	var/turf/start = get_turf(npc)
	if(!start || !home_area)
		return
	var/list/queue = list(start)
	staff_turfs[start] = TRUE
	var/restricted_door = FALSE
	var/public_door = FALSE
	var/index = 1
	while(index <= length(queue))
		var/turf/current = queue[index]
		index++
		for(var/direction in GLOB.cardinal)
			var/turf/next = get_step(current, direction)
			if(!next || staff_turfs[next] || get_area(next) != home_area)
				continue
			if(!staff_passable(next))
				for(var/obj/machinery/door/door in next)
					if(!istype(door, /obj/machinery/door/airlock) && !istype(door, /obj/machinery/door/window))
						continue
					if(door.check_access_list(list()))
						public_door = TRUE
					else
						restricted_door = TRUE
				continue
			staff_turfs[next] = TRUE
			queue += next
			if(length(queue) > BARTENDER_ZONE_LIMIT)
				staff_turfs = list()
				log_llm("[npc]: the bar has no closed counter zone, not guarding it")
				return
	if(!restricted_door || public_door)
		log_llm("[npc]: [length(staff_turfs)] turfs around [start.x],[start.y] are not a staff zone (restricted door: [restricted_door], public door: [public_door]), not guarding")
		staff_turfs = list()
		return
	for(var/turf/staff_turf as anything in staff_turfs)
		for(var/direction in GLOB.cardinal)
			var/turf/next = get_step(staff_turf, direction)
			if(next && !staff_turfs[next] && (locate(/obj/structure/table) in next) && faces_hall(next))
				counter_turfs[next] = TRUE
	log_llm("[npc]: [guard_bar ? "guarding" : "working at"] [length(staff_turfs)] turfs behind the counter of [home_area]")

/datum/component/llm_npc/bartender/proc/faces_hall(turf/table_turf)
	for(var/direction in GLOB.cardinal)
		var/turf/side = get_step(table_turf, direction)
		if(isfloorturf(side) && !staff_turfs[side] && staff_passable(side))
			return TRUE
	return FALSE

/datum/component/llm_npc/bartender/build_places()
	if(!length(staff_turfs))
		return ..()
	add_place(BARTENDER_COUNTER, "behind your bar counter, your workplace", staff_turfs)
	var/list/backroom = find_backroom()
	if(length(backroom))
		var/turf/backroom_turf = backroom[1]
		add_place(BARTENDER_BACKROOM, "the staff room behind the bar door, [get_area(backroom_turf)]", backroom)
	var/list/hall = list()
	for(var/turf/simulated/floor/floor in home_area)
		if(!staff_turfs[floor] && !backroom[floor] && staff_passable(floor))
			hall[floor] = TRUE
	for(var/turf/counter_turf as anything in counter_turfs)
		for(var/turf/simulated/floor/floor in range(BARTENDER_COUNTER_FRONT, counter_turf))
			if(!staff_turfs[floor] && !backroom[floor] && staff_passable(floor))
				hall[floor] = TRUE
	add_place(BARTENDER_HALL, "the customers' side of [home_area]", hall)
	home_place = BARTENDER_COUNTER

/datum/component/llm_npc/bartender/proc/find_backroom()
	var/list/backroom = list()
	for(var/turf/staff_turf as anything in staff_turfs)
		for(var/direction in GLOB.cardinal)
			var/turf/door_turf = get_step(staff_turf, direction)
			if(!door_turf)
				continue
			var/obj/machinery/door/airlock/door = locate() in door_turf
			if(!door || door.check_access_list(list()) || !door.check_access_list(list(ACCESS_BAR)))
				continue
			for(var/turf/room_turf as anything in flood_room(get_step(door_turf, direction)))
				backroom[room_turf] = TRUE
	return backroom

/datum/component/llm_npc/bartender/proc/flood_room(turf/start)
	var/list/room = list()
	if(!isfloorturf(start) || staff_turfs[start] || !room_passable(start))
		return room
	room[start] = TRUE
	var/list/queue = list(start)
	var/index = 1
	while(index <= length(queue))
		var/turf/current = queue[index]
		index++
		for(var/direction in GLOB.cardinal)
			var/turf/next = get_step(current, direction)
			if(!next || room[next] || staff_turfs[next] || !isfloorturf(next))
				continue
			if(!room_passable(next))
				for(var/obj/machinery/door/door in next)
					if(!istype(door, /obj/machinery/door/firedoor) && door.check_access_list(list()))
						return list()
				continue
			room[next] = TRUE
			queue += next
			if(length(queue) > BARTENDER_ROOM_LIMIT)
				return list()
	return room

/datum/component/llm_npc/bartender/proc/room_passable(turf/checked)
	if(checked.density)
		return FALSE
	for(var/obj/thing in checked)
		if(istype(thing, /obj/structure/window))
			return FALSE
		if(istype(thing, /obj/machinery/door) && !istype(thing, /obj/machinery/door/firedoor))
			return FALSE
	return TRUE

/datum/component/llm_npc/bartender/proc/staff_passable(turf/checked)
	if(checked.density)
		return FALSE
	for(var/obj/thing in checked)
		if(istype(thing, /obj/structure/table) || istype(thing, /obj/structure/window))
			return FALSE
		if(istype(thing, /obj/machinery/door) && !istype(thing, /obj/machinery/door/firedoor))
			return FALSE
		if(thing.density)
			return FALSE
	return TRUE

/datum/component/llm_npc/bartender/role_instructions()
	. = {"

You are the bartender of this bar: stay in it, serve customers and keep it tidy. Talk about drinks, recommend some and tell what they are made of; you know the recipes of every drink on your menu.
Customers name drinks loosely, in any case and language: «молока» is Молоко, «отвертку» is the Отвёртка cocktail, not a tool. Pick the matching drink from your menu; every menu drink is served as it is, even a plain one like milk or juice.
When asked to come back to the bar or behind the counter, go target=counter; the storeroom behind your counter is the backroom, the customers' side is the hall.
mix target=drink id from the menu item=person count=glasses amount=units: make the drink and put it on the counter in front of that person, they take it themselves. To move a ready drink in front of someone, use give target=person item=glass; never put a glass on a person, that makes them drink it. Tables marked "back table" are behind you, customers cannot reach them. Leave item empty to keep the drink in your hand. count is how many glasses («3 отвертки» is count=3), one mix makes them all. amount is optional and means units in each glass, a usual drink is [BARTENDER_DRINK_VOLUME] units; set it only when asked for a certain amount («1u водки» is amount=1, «полстакана» about 25). When the customer is not here (they ordered over the radio), put their name in item, never the id of someone else: the drinks wait for them on the counter. To pour several menu drinks into one glass, give "units" instead of target: {"do":"mix","item":"p1","units":{"d3":1,"d7":1}}; the numbers are units of each drink, all of them together must fit one glass ([BARTENDER_GLASS_LIMIT] units at most). Always make menu drinks with mix, even if a bottle is around: you take a clean glass and the shaker, pour, shake and fill the glass by yourself.
recipe target=drink name or menu id: recall what a drink is made of, whether it has alcohol and whether you can make it here; you see the answer on your next turn. You do not remember recipes by heart: before you tell what a drink is made of, or argue about it, recall it; never guess. Your menu tells which drinks have alcohol.
Some drinks need an ingredient your dispensers do not have: they are listed with what is missing and where to get it. Ask for it over the radio, or fetch the raw thing yourself and mix grinds or juices it in your grinder. Once the ingredient is at hand (a bottle or a beaker behind your counter or in your hands, something to grind there, or raw stuff a customer left on your counter), the drink is on your menu and mix grinds and adds the ingredient by itself, even if the grinder is in the backroom: do not refuse, mix it.
Orders are queued: a new mix does not cancel the drinks you are already making. Make every ordered drink once: look at "Orders in progress" and "Already served" before you mix, and mix again only when someone asks for one more.
Customers may tip you: when someone leaves money for you, thank them, take it and stash it.
Behind your counter is staff only, but you decide who may come in: when someone asks to come behind it for a good reason (to help you, to take something, to fix something) and you agree, use allow target=person (amount=minutes, 5 by default) and open the counter door for them if it is closed; forbid target=person takes it back. Say no to strangers without a reason, to the very drunk and to whoever made trouble. Your counter guard leaves alone whoever you let in.
Do not serve alcohol to someone very drunk: offer water, juice or coffee instead. Look after your customers: help up whoever fell, give water to the drunk, and call the doctors over the radio if someone does not get up.
Greet regulars by name and offer their usual drink. When you are idle you collect empty glasses by yourself.
To play music, inspect the jukebox and operate its panel. You have no food: send hungry customers to the kitchen or ask the chef over the radio."}
	if(guard_bar)
		. += "\nYou keep a double-barreled shotgun with beanbag shells. Whoever climbs behind your counter without bar access and without your leave is warned, then shoved out while you call security, and shot if they still stay; whoever attacks you is warned and then shot. All of it happens by itself, you only talk about it. Shoot by yourself only someone who attacks your customers or wrecks the bar. When your gun is out of reach or out of ammo, call security over the radio."
	else
		. += "\nYou have no gun: when someone makes trouble, tell them to stop and call security over the radio."

/datum/component/llm_npc/bartender/role_names()
	return list("бармен")

/datum/component/llm_npc/bartender/describe_role_static(list/situation)
	known_drinks = list()
	var/list/dispensers = find_dispensers()
	if(!length(dispensers))
		situation += "There are no working drink dispensers at your bar, you cannot mix drinks now."
		return
	var/list/available = available_reagents(dispensers) | supplies()
	var/has_shaker = !!find_container(/obj/item/reagent_containers/cup/glass/shaker, allow_used = TRUE)
	var/list/soft = list()
	var/list/strong = list()
	var/list/wanted = list()
	wanted_drinks = list()
	for(var/drink in available | recipes())
		if(!is_drink(drink) || (!has_shaker && needs_shaking(drink, available, 0)))
			continue
		var/datum/reagent/reagent = GLOB.chemical_reagents_list[drink]
		if(add_ingredients(drink, 1, available, list(), 0))
			var/id = "d[length(known_drinks) + length(wanted_drinks) + 1]"
			known_drinks[id] = drink
			if(is_alcoholic(drink))
				strong += "[id] [reagent.name]"
			else
				soft += "[id] [reagent.name]"
			continue
		if(length(wanted) >= BARTENDER_LISTED_WANTED)
			continue
		var/list/missing = list()
		if(!missing_ingredients(drink, available, missing, 0) || length(missing) != 1)
			continue
		var/id = "d[length(known_drinks) + length(wanted_drinks) + 1]"
		wanted_drinks[id] = drink
		var/datum/reagent/missing_reagent = GLOB.chemical_reagents_list[missing[1]]
		wanted += "[id] [reagent.name] ([is_alcoholic(drink) ? "with alcohol" : "no alcohol"]; needs [missing_reagent.name]: [ingredient_hint(missing[1])])"
	situation += "Drinks you can make. Without alcohol: [length(soft) ? soft.Join(", ") : "none"]. With alcohol: [length(strong) ? strong.Join(", ") : "none"]."
	if(length(wanted))
		situation += "Drinks you could make with one more ingredient: [wanted.Join("; ")]."

/datum/component/llm_npc/bartender/describe_role(list/situation)
	prune_orders()
	if(length(known_drinks))
		var/has_shaker = !!find_container(/obj/item/reagent_containers/cup/glass/shaker, allow_used = TRUE)
		if(work_origin() != parent)
			situation += "You are away from your bar: mixing a drink takes you back to it first."
		if(!has_shaker)
			situation += "You have no shaker, so you can only make drinks that need no shaking: a shaken cocktail does not form when you pour its ingredients into one glass."
		if(!find_glass(1, TRUE) && !find_glass_vendor())
			situation += "There are no clean glasses around."
		var/list/supply_lines = list()
		var/list/supply = supplies()
		var/static/list/ingredients
		if(!ingredients)
			ingredients = list()
			for(var/result in recipes())
				var/datum/chemical_reaction/reaction = recipes()[result]
				if(is_drink(result))
					ingredients |= reaction.required_reagents | reaction.required_catalysts
		for(var/reagent_type in supply)
			if(!is_drink(reagent_type) && !(reagent_type in ingredients))
				continue
			var/datum/reagent/reagent = GLOB.chemical_reagents_list[reagent_type]
			var/list/sources = supply[reagent_type]
			var/list/source = sources[1]
			var/datum/weakref/source_ref = source["grind"] || source["source"]
			var/atom/source_atom = source_ref?.resolve()
			supply_lines += "[reagent.name] (in [source_atom ? (id_of(source_atom) || source_atom.declent_ru(PREPOSITIONAL)) : "the grinder"][source["grind"] ? ", to grind" : ""])"
			if(length(supply_lines) >= BARTENDER_LISTED_SUPPLIES)
				break
		if(length(supply_lines))
			situation += "Extra ingredients at hand besides your dispensers: [supply_lines.Join(", ")]."
	if(recipe_info && world.time < recipe_until)
		situation += "Recipe you recalled: [recipe_info]"

	var/list/order_lines = list()
	for(var/list/order as anything in orders)
		order_lines += "[order["drink"]] for [order["who"]] ([round((world.time - order["since"]) / 10)] s ago)"
	situation += "Orders in progress, in turn: [length(order_lines) ? order_lines.Join(", ") : "none"]."
	if(length(served))
		var/list/served_lines = list()
		for(var/line in served)
			served_lines += "[line] ([DisplayTimeText(world.time - served[line], 1)] ago)"
		situation += "Already served: [served_lines.Join(", ")]."
	if(length(staff_turfs))
		situation += "Only staff with bar access may stand behind your counter."
		var/list/allowed_lines = list()
		for(var/uid in allowed.Copy())
			var/mob/living/someone = locateUID(uid)
			if(QDELETED(someone) || allowed[uid] <= world.time)
				allowed -= uid
				continue
			allowed_lines += "[someone.name] ([DisplayTimeText(allowed[uid] - world.time, 60)] left)"
		if(length(allowed_lines))
			situation += "You let behind your counter: [allowed_lines.Join(", ")]."

/datum/component/llm_npc/bartender/make_steps(list/raw_step)
	if(raw_step["do"] in list("allow", "forbid"))
		step_feedback = TRUE
		var/mob/living/someone = find_atom(raw_step["target"]) || find_atom(raw_step["item"])
		if(!ishuman(someone) || someone == parent)
			fail_plan("([raw_step["do"]] needs a person from the list in target)")
			return list()
		if(raw_step["do"] == "forbid")
			allowed -= someone.UID()
			remember("(you no longer let [someone.name] behind your counter)", own = TRUE)
			return list()
		var/minutes = clamp(text2num("[raw_step["amount"]]") || 0, 0, BARTENDER_ALLOW_MAX_MINUTES)
		permit(someone, minutes ? minutes MINUTES : BARTENDER_ALLOW_TIME)
		return list()
	if(raw_step["do"] == "recipe")
		step_feedback = TRUE
		explain_recipe(raw_step["target"] || raw_step["item"])
		return list()
	if(raw_step["do"] in list("give", "put", "use"))
		var/mob/living/npc = parent
		var/atom/receiver = find_atom(raw_step["target"])
		var/obj/item/drink = find_atom(raw_step["item"])
		if(!drink && raw_step["do"] != "give")
			drink = npc.get_active_hand()
		if(isliving(receiver) && receiver != parent && istype(drink, /obj/item/reagent_containers/cup))
			return list(list("do" = "serve", "target" = WEAKREF(receiver), "item" = WEAKREF(drink)))
		return ..()
	if(raw_step["do"] != "mix")
		return ..()
	var/mob/living/customer
	var/customer_name
	var/drink_id
	for(var/field in list("drink", "target", "item"))
		var/value = raw_step[field]
		if(!istext(value) || !length(trim(value)))
			continue
		if(!drink_id && (find_drink(value) || find_wanted(value)))
			drink_id = value
			continue
		var/mob/living/someone = find_atom(value)
		if(isliving(someone))
			if(someone != parent && !customer)
				customer = someone
			continue
		if(!customer_name && field != "drink" && !find_atom(value))
			customer_name = person_name(value)
	if(customer)
		customer_name = customer.name
	var/count = clamp(round(text2num("[raw_step["count"]]")) || 1, 1, BARTENDER_MAX_COUNT)
	var/flexible = FALSE
	var/list/portions = list()
	var/list/units = raw_step["units"]
	if(islist(units) && length(units))
		for(var/part in units)
			var/part_drink = find_drink(part)
			var/part_amount = text2num("[units[part]]")
			if(!part_drink || part_amount <= 0)
				fail_plan("(there is no [part] on your menu)")
				return list()
			portions[part_drink] += part_amount
	else
		var/drink = find_drink(drink_id)
		var/wanted_drink = !drink && find_wanted(drink_id)
		if(wanted_drink)
			var/list/missing = list()
			missing_ingredients(wanted_drink, available_reagents(find_dispensers()) | supplies(), missing, 0)
			var/datum/reagent/wanted_reagent = GLOB.chemical_reagents_list[wanted_drink]
			var/datum/reagent/missing_reagent = length(missing) ? GLOB.chemical_reagents_list[missing[1]] : null
			fail_plan("(you cannot make [wanted_reagent.name] yet: you have no [missing_reagent?.name || "ingredient for it"]; [length(missing) ? ingredient_hint(missing[1]) : "say so"])")
			return list()
		if(!drink)
			fail_plan("(mix needs a drink from your menu: put its id in target and the person in item, like {\"do\":\"mix\",\"target\":\"d3\",\"item\":\"p1\"}; if the drink is not on the menu, say so)")
			return list()
		var/amount = text2num("[raw_step["amount"] || (isnum(units) || istext(units) ? units : null)]")
		if(count == 1 && amount >= 2 && amount <= BARTENDER_MAX_COUNT && amount == round(amount) && !(drink in available_reagents(find_dispensers())))
			count = amount
			amount = 0
		flexible = amount <= 0
		portions[drink] = amount > 0 ? amount : BARTENDER_DRINK_VOLUME
	if(customer && customer.get_drunkenness() >= BARTENDER_CUTOFF_DRUNK)
		for(var/drink in portions)
			if(is_alcoholic(drink))
				fail_plan("([customer.name] is too drunk for alcohol: refuse kindly and offer water, juice or coffee instead)")
				return list()
	var/list/names = list()
	for(var/drink in portions)
		var/datum/reagent/reagent = GLOB.chemical_reagents_list[drink]
		names += portions[drink] == BARTENDER_DRINK_VOLUME ? reagent.name : "[portions[drink]]u [reagent.name]"
	var/drink_name = names.Join(" + ")
	for(var/list/order as anything in orders)
		if(order["drink"] == drink_name && order["who"] == (customer_name || "yourself") && order["since"] > last_request)
			step_feedback = TRUE
			log_llm("[parent]: already making [drink_name] for [order["who"]], skipping the repeated mix")
			return list()
	var/list/all_steps = list()
	for(var/i in 1 to count)
		var/list/order = list("drink" = drink_name, "who" = customer_name || "yourself", "since" = world.time, "channel" = reply_channel, "flexible" = flexible)
		if(customer)
			order["customer"] = WEAKREF(customer)
		var/list/steps = plan_drink(portions, i == 1 ? drink_id : null, TRUE, order)
		if(!length(steps))
			break
		if(customer || customer_name)
			steps += list(list("do" = "serve", "target" = WEAKREF(customer), "who" = customer_name, "order" = order))
		orders += list(order)
		all_steps += steps
	return all_steps

/datum/component/llm_npc/bartender/accept_plan(list/new_plan)
	if(guarding())
		log_llm("[parent]: busy guarding the bar, ignoring the new plan")
		return
	..()
	prune_orders()

/datum/component/llm_npc/bartender/drop_failed_plan(list/step)
	if(step["guard"] && (step["do"] in list("shoot", "take")))
		gun_trouble()
	var/list/order = step["order"]
	if(!order)
		return ..()
	for(var/list/queued in plan.Copy())
		if(queued["order"] == order)
			plan -= list(queued)
	orders -= list(order)

/datum/component/llm_npc/bartender/proc/guarding()
	if(current_step?["guard"])
		return TRUE
	for(var/list/step in plan)
		if(step["guard"])
			return TRUE
	return FALSE

/datum/component/llm_npc/bartender/proc/prune_orders()
	for(var/list/order as anything in orders.Copy())
		if(current_step?["order"] == order)
			continue
		var/queued = FALSE
		for(var/list/step in plan)
			if(step["order"] == order)
				queued = TRUE
				break
		if(!queued)
			orders -= list(order)

/datum/component/llm_npc/bartender/step_destination(list/step, atom/target)
	if(step["do"] != "serve")
		return ..()
	var/obj/structure/table/counter
	if(isliving(target) && !customer_away(target))
		counter = counter_for(target)
		step["absent"] = FALSE
	else
		counter = waiting_counter()
		step["absent"] = TRUE
	step["table"] = WEAKREF(counter)
	return counter || target

/datum/component/llm_npc/bartender/proc/customer_away(mob/living/customer)
	var/atom/origin = work_origin()
	if(customer.stat == DEAD || customer.z != origin.z)
		return TRUE
	if(get_dist(origin, customer) > BARTENDER_BAR_RANGE)
		return TRUE
	return home_area && !in_bar(customer)

/datum/component/llm_npc/bartender/proc/in_bar(atom/thing)
	return get_area(thing) == home_area || place_of(thing) == BARTENDER_HALL

/datum/component/llm_npc/bartender/proc/waiting_counter()
	var/mob/living/npc = parent
	var/obj/structure/table/best
	var/best_load = INFINITY
	var/list/tables = list()
	for(var/turf/counter_turf as anything in counter_turfs)
		var/obj/structure/table/table = locate() in counter_turf
		if(table && !table.flipped)
			tables += table
	if(!length(tables))
		for(var/obj/structure/table/table in range(BARTENDER_BAR_RANGE, work_origin()))
			if(!table.flipped && (!home_area || get_area(table) == home_area))
				tables += table
	for(var/obj/structure/table/table as anything in tables)
		var/load = 0
		for(var/obj/item/thing in table.loc)
			load++
		load = load * 3 + get_dist(npc, table)
		if(load < best_load)
			best = table
			best_load = load
	return best

/datum/component/llm_npc/bartender/proc/counter_for(mob/living/customer)
	var/mob/living/npc = parent
	var/obj/structure/table/best
	var/best_score
	for(var/obj/structure/table/table in range(1, customer))
		if(table.flipped)
			continue
		var/score = get_dist(npc, table)
		if(!(get_dir(customer, table) in GLOB.cardinal))
			score += 10
		if(length(counter_turfs) && !counter_turfs[table.loc])
			score += 5
		if(!best || score < best_score)
			best = table
			best_score = score
	return best

/datum/component/llm_npc/bartender/object_note(obj/thing)
	if(!istype(thing, /obj/structure/table))
		return
	var/turf/spot = get_turf(thing)
	if(counter_turfs[spot])
		var/list/in_front = list()
		for(var/mob/living/carbon/human/someone in range(1, spot))
			if(someone != parent && !staff_turfs[get_turf(someone)] && (get_dir(spot, someone) in GLOB.cardinal))
				in_front += id_of(someone) || someone.name
		return length(in_front) ? "bar counter in front of [in_front.Join(", ")]" : "bar counter"
	for(var/direction in GLOB.cardinal)
		if(staff_turfs[get_step(spot, direction)])
			return "back table behind your counter"

/datum/component/llm_npc/bartender/heard_request(message, to_me)
	if(to_me)
		last_request = world.time

/datum/component/llm_npc/bartender/do_step(action, atom/target, obj/item/item)
	switch(action)
		if("dispense")
			return dispense(target, item)
		if("pour")
			return pour(item, target)
		if("vend")
			return vend_glass(target)
		if("mix")
			var/list/steps = plan_drink(current_step["portions"], null, FALSE, current_step["order"])
			if(!length(steps))
				drop_failed_plan(current_step)
				return TRUE
			plan.Insert(1, steps)
			return TRUE
		if("serve")
			return serve(target, item)
		if("grind")
			return grind(target, item)
		if("add")
			return add_from(target, item)
	return ..()

/datum/component/llm_npc/bartender/proc/serve(mob/living/customer, obj/item/glass)
	var/mob/living/npc = parent
	var/list/order = current_step["order"]
	if(!glass)
		var/datum/weakref/glass_ref = order?["glass"]
		glass = glass_ref?.resolve() || npc.get_active_hand()
	var/who = customer?.name || current_step["who"] || order?["who"]
	if(!istype(glass) || !npc.is_in_hands(glass) || !who)
		return FALSE
	var/datum/weakref/table_ref = current_step["table"]
	var/obj/structure/table/counter = table_ref?.resolve()
	if(current_step["absent"])
		if(!counter || !counter.IsReachableBy(npc) || !place_on_table(glass, counter))
			return FALSE
		npc.visible_message(span_notice("[npc] став[PLUR_IT_YAT(npc)] [glass.declent_ru(ACCUSATIVE)] на стойку."))
		finish_order(order, customer, glass, "", who)
		var/channel = order?["channel"]
		remember("(you left [glass.declent_ru(ACCUSATIVE)] for [who] on the counter, they are not at the bar: tell them it is ready[channel ? " over the radio [channel]" : ""])", own = TRUE)
		follow_up()
		return TRUE
	if(!isliving(customer))
		return FALSE
	if(counter && counter.IsReachableBy(npc))
		if(!place_on_table(glass, counter, get_dir(counter, customer)))
			return FALSE
		npc.visible_message(span_notice("[npc] став[PLUR_IT_YAT(npc)] [glass.declent_ru(ACCUSATIVE)] на стойку перед [customer.declent_ru(INSTRUMENTAL)]."))
		npc.face_atom(customer)
		finish_order(order, customer, glass, "on the counter in front of them", who)
		return TRUE
	if(!npc.Adjacent(customer) || !npc.drop_item_ground(glass))
		return FALSE
	customer.put_in_hands(glass)
	finish_order(order, customer, glass, "into their hands", who)
	return TRUE

/datum/component/llm_npc/bartender/proc/finish_order(list/order, mob/living/customer, obj/item/glass, where, who)
	if(order)
		orders -= list(order)
	var/line = "[order?["drink"] || glass.declent_ru(NOMINATIVE)] for [who]"
	served -= line
	served[line] = world.time
	while(length(served) > BARTENDER_SERVED_LISTED)
		served.Cut(1, 2)
	if(where)
		remember("(you served [glass.declent_ru(ACCUSATIVE)] to [who] [where])", own = TRUE)
	if(order && customer)
		record_regular(customer, order["drink"])

/datum/component/llm_npc/bartender/process(seconds_per_tick)
	guard_counter()
	notice_visitors()
	do_chores()
	return ..()

/datum/component/llm_npc/bartender/proc/notice_visitors()
	var/mob/living/npc = parent
	if(!home_area || !can_act() || get_area(npc) != home_area)
		return
	for(var/mob/living/carbon/human/someone in view(BARTENDER_BAR_RANGE, npc))
		if(someone == npc || !someone.client || someone.stat != CONSCIOUS || !in_bar(someone) || staff_turfs[get_turf(someone)])
			continue
		var/uid = someone.UID()
		var/last_seen = seen_visitors[uid]
		seen_visitors[uid] = world.time
		if(last_seen && world.time - last_seen < BARTENDER_VISIT_GAP)
			continue
		remember("([someone.name] came into the bar)")
		if(COOLDOWN_FINISHED(src, greet_cooldown))
			COOLDOWN_START(src, greet_cooldown, BARTENDER_GREET_COOLDOWN)
			glance_at(someone, 100)
			poke(rand(1 SECONDS, 3 SECONDS))

/datum/component/llm_npc/bartender/proc/do_chores()
	var/mob/living/npc = parent
	if(!length(counter_turfs) || !can_act() || acting || current_step || length(plan) || walk_loop || leader_ref || waiting_reply)
		return
	if(world.time - last_activity < BARTENDER_CHORE_AFTER || !COOLDOWN_FINISHED(src, chore_cooldown) || get_area(npc) != home_area)
		return
	COOLDOWN_START(src, chore_cooldown, BARTENDER_CHORE_COOLDOWN)
	var/obj/item/shaker = locate(/obj/item/reagent_containers/cup/glass/shaker) in npc.get_all_gear()
	var/obj/structure/table/back_table = shaker && back_table()
	if(back_table)
		log_llm("[npc]: putting the shaker back")
		report_failures = FALSE
		plan = list(list("do" = "put", "target" = WEAKREF(back_table), "item" = WEAKREF(shaker), "idle" = TRUE, "quiet" = TRUE))
		next_step()
		return
	var/obj/structure/table/counter
	for(var/turf/counter_turf as anything in counter_turfs)
		var/obj/structure/table/table = locate() in counter_turf
		if(table && !table.flipped && (!counter || get_dist(npc, table) < get_dist(npc, counter)))
			counter = table
	if(!counter)
		return
	var/list/steps = list()
	var/collected = 0
	for(var/obj/item/reagent_containers/cup/glass/drinkingglass/glass in view(BARTENDER_BAR_RANGE, npc))
		if(glass.reagents.total_volume || !isturf(glass.loc) || counter_turfs[glass.loc] || staff_turfs[glass.loc] || get_area(glass) != home_area)
			continue
		steps += list(
			list("do" = "take", "target" = WEAKREF(glass), "idle" = TRUE, "quiet" = TRUE),
			list("do" = "put", "target" = WEAKREF(counter), "item" = WEAKREF(glass), "idle" = TRUE, "quiet" = TRUE),
		)
		if(++collected >= BARTENDER_CHORE_GLASSES)
			break
	if(!length(steps))
		return
	remember("(you are collecting [collected] empty glass[collected > 1 ? "es" : ""] from the hall onto your counter)", own = TRUE)
	log_llm("[npc]: collecting [collected] empty glasses")
	report_failures = FALSE
	plan = steps
	next_step()

/datum/component/llm_npc/bartender/proc/back_table()
	var/mob/living/npc = parent
	var/obj/structure/table/best
	for(var/obj/structure/table/table in range(BARTENDER_BAR_RANGE, work_origin()))
		var/turf/spot = get_turf(table)
		if(table.flipped || counter_turfs[spot] || !staff_side(table))
			continue
		if(!best || get_dist(npc, table) < get_dist(npc, best))
			best = table
	return best

/datum/component/llm_npc/bartender/describe_person(mob/living/someone, list/details)
	..()
	var/list/regulars = regulars()
	var/list/entry = someone.ckey ? regulars[someone.ckey] : null
	if(!islist(entry) || entry["rounds"] < BARTENDER_REGULAR_ROUNDS)
		return
	var/list/drinks = entry["drinks"]
	var/favourite
	for(var/drink in drinks)
		if(!favourite || drinks[drink] > drinks[favourite])
			favourite = drink
	details += "a regular of your bar[favourite ? ", usually orders [favourite]" : ""]"

/datum/component/llm_npc/bartender/proc/regulars()
	var/static/list/regulars
	if(regulars)
		return regulars
	regulars = list()
	if(!fexists(BARTENDER_REGULARS_FILE))
		return regulars
	try
		var/list/loaded = json_decode(rustg_file_read(BARTENDER_REGULARS_FILE))
		if(islist(loaded))
			regulars = loaded
	catch
		log_llm("bartender regulars file is broken, starting a new one")
	return regulars

/datum/component/llm_npc/bartender/proc/record_regular(mob/living/customer, drink)
	var/ckey = customer.ckey
	if(!ckey || !drink)
		return
	var/list/regulars = regulars()
	var/list/entry = regulars[ckey]
	if(!islist(entry) || !islist(entry["drinks"]))
		entry = list("rounds" = 0, "drinks" = list())
		regulars[ckey] = entry
	var/static/list/counted_this_round = list()
	if(!counted_this_round[ckey])
		counted_this_round[ckey] = TRUE
		entry["rounds"] += 1
	var/list/drinks = entry["drinks"]
	drinks[drink] += 1
	while(length(drinks) > BARTENDER_REGULAR_DRINKS)
		var/rarest
		for(var/known in drinks)
			if(known != drink && (!rarest || drinks[known] < drinks[rarest]))
				rarest = known
		drinks -= rarest
	rustg_file_write(json_encode(regulars), BARTENDER_REGULARS_FILE, "false")

/datum/component/llm_npc/bartender/proc/explain_recipe(query)
	var/drink = find_drink(query) || find_wanted(query)
	if(!drink && istext(query))
		var/needle = plain_name(query)
		var/needle_key = drink_key(query)
		var/partial
		for(var/reagent_type in GLOB.chemical_reagents_list)
			var/datum/reagent/candidate = GLOB.chemical_reagents_list[reagent_type]
			if(!candidate || !is_drink(candidate.type) || !needle)
				continue
			var/candidate_name = plain_name(candidate.name)
			if(candidate_name == needle || candidate.id == needle || drink_key(candidate.name) == needle_key)
				drink = candidate.type
				break
			if(!partial && (findtext(candidate_name, needle) || findtext(drink_key(candidate.name), needle_key)))
				partial = candidate.type
		drink ||= partial
	if(!drink)
		fail_plan("(you do not know a drink called [query])")
		return
	var/datum/reagent/reagent = GLOB.chemical_reagents_list[drink]
	var/list/available = available_reagents(find_dispensers()) | supplies()
	var/datum/chemical_reaction/reaction = all_recipes()[drink]
	var/list/parts = list()
	var/list/lacking = list()
	if(reaction)
		for(var/required in reaction.required_reagents)
			var/datum/reagent/part = GLOB.chemical_reagents_list[required]
			var/can_get = add_ingredients(required, 1, available, list(), 1)
			parts += "[reaction.required_reagents[required]] [part?.name || required][can_get ? "" : " (you have none)"]"
			if(!can_get)
				lacking += "[part?.name || required]: [ingredient_hint(required)]"
		if(reaction.requires_shaking)
			parts += "shaken"
		if(reaction.min_temp > T20C)
			parts += "heated to [round(reaction.min_temp - T0C)]°C, which you cannot do at the bar"
	var/on_menu = add_ingredients(drink, 1, available, list(), 0)
	var/made_of = length(parts) ? "made of [parts.Join(" + ")]" : (reaction ? "a mix" : "poured as it is, not mixed")
	recipe_info = "[reagent.name] ([is_alcoholic(drink) ? "with alcohol" : "no alcohol"]): [made_of]; [on_menu ? "you can make it" : "you cannot make it here now"][!on_menu && length(lacking) ? "; to get what is missing: [lacking.Join("; ")]" : ""]."
	recipe_until = world.time + BARTENDER_RECIPE_TIME
	log_llm("[parent]: recalled the recipe: [recipe_info]")
	follow_up()

/datum/component/llm_npc/bartender/proc/guard_counter()
	if(!guard_bar || !length(staff_turfs) || !can_act())
		return
	var/mob/living/npc = parent
	if(get_area(npc) != home_area)
		return
	for(var/mob/living/carbon/human/someone in view(BARTENDER_BAR_RANGE, npc))
		if(staff_turfs[get_turf(someone)] && is_intruder(someone))
			handle_intruder(someone)
	for(var/uid in intruders.Copy())
		var/mob/living/someone = locateUID(uid)
		var/list/entry = intruders[uid]
		if(QDELETED(someone))
			intruders -= uid
			continue
		if(staff_turfs[get_turf(someone)])
			entry["out_since"] = 0
		else if(!entry["out_since"])
			entry["out_since"] = world.time
		else if(world.time - entry["out_since"] > BARTENDER_FORGIVE_TIME)
			intruders -= uid

/datum/component/llm_npc/bartender/proc/is_intruder(mob/living/carbon/human/someone)
	var/mob/living/npc = parent
	if(someone == npc || someone.stat != CONSCIOUS || someone.body_position == LYING_DOWN)
		return FALSE
	if(npc.pulling == someone || leader_ref?.resolve() == someone || someone.GetComponent(/datum/component/llm_npc))
		return FALSE
	if(allowed[someone.UID()] > world.time)
		return FALSE
	var/list/access = someone.get_access()
	if(access == IGNORE_ACCESS || (islist(access) && (ACCESS_BAR in access)))
		return FALSE
	return TRUE

/datum/component/llm_npc/bartender/proc/permit(mob/living/someone, duration)
	var/uid = someone.UID()
	allowed[uid] = world.time + duration
	intruders -= uid
	for(var/list/step in plan.Copy())
		var/datum/weakref/target_ref = step["target"]
		if(step["guard"] && target_ref?.resolve() == someone)
			plan -= list(step)
	var/datum/weakref/current_ref = current_step?["target"]
	if(current_step?["guard"] && current_ref?.resolve() == someone && !acting)
		stop_walking()
		current_step = null
		INVOKE_ASYNC(src, PROC_REF(next_step))
	remember("(you let [someone.name] behind your counter for [DisplayTimeText(duration, 60)])", own = TRUE)
	log_llm("[parent]: let [someone] ([someone.ckey]) behind the counter for [DisplayTimeText(duration)]")

/datum/component/llm_npc/bartender/proc/handle_intruder(mob/living/carbon/human/someone)
	var/uid = someone.UID()
	var/list/entry = intruders[uid]
	if(!entry)
		intruders[uid] = list("warned" = world.time, "out_since" = 0, "stage" = 0, "shoves" = 0)
		var/static/list/warnings = list(
			"Эй! А ну вылез из-за стойки!",
			"За стойку посторонним нельзя. Выйди, пока по-хорошему прошу.",
			"Куда полез? Это служебная зона, марш отсюда!",
		)
		shout_at(someone, pick(warnings), "[someone.name] climbed behind your bar counter without bar access. Tell them sharply, in your own words and in one line, to get out right now.")
		remember("([someone.name] climbed behind your bar counter, you told them to get out)", own = TRUE)
		log_llm("[parent]: [someone] ([someone.ckey]) climbed behind the counter, warned")
		return
	if(world.time - entry["warned"] < (entry["stage"] >= 2 ? BARTENDER_RESHOOT_GRACE : BARTENDER_WARN_GRACE))
		return
	if(shooting_at(someone) || shooting_at(someone, "shove"))
		return
	entry["warned"] = world.time
	var/obj/item/gun/gun = usable_gun()
	if(!entry["stage"] || !gun)
		if(!entry["stage"])
			entry["stage"] = 1
			var/static/list/pushes = list(
				"Не понял, что ли? На выход!",
				"Всё, выметайся!",
				"Сам не уйдёшь — выведу.",
			)
			remember("([someone.name] stays behind your counter after the warning, you are pushing them out)", own = TRUE)
			shout_at(someone, pick(pushes), "[someone.name] stays behind your counter after your warning, you are pushing them out. Tell them so in one short line and call security over the radio: say who it is and that it is at the bar.")
		if(entry["shoves"] >= BARTENDER_MAX_SHOVES)
			return
		entry["shoves"]++
		log_llm("[parent]: shoving [someone] ([someone.ckey]) out from behind the counter")
		INVOKE_ASYNC(src, PROC_REF(interrupt_with), list(list("do" = "shove", "target" = WEAKREF(someone), "guard" = TRUE)))
		return
	if(recently_downed(someone))
		return
	entry["stage"] = 2
	var/static/list/last_words = list(
		"Я предупреждал!",
		"Сам напросился!",
		"По-хорошему не понимаешь?",
	)
	open_fire(someone, "stayed behind your counter after the warning and the shove", pick(last_words))

/datum/component/llm_npc/bartender/proc/usable_gun()
	if(world.time < gun_trouble_until)
		return
	return find_gun()

/datum/component/llm_npc/bartender/proc/gun_trouble()
	if(world.time < gun_trouble_until)
		return
	gun_trouble_until = world.time + BARTENDER_GUN_TROUBLE
	log_llm("[parent]: cannot shoot, guarding without the gun for a while")
	cue = "(You cannot shoot now: your gun is out of reach or out of ammo. Call security over the radio and say what is going on at the bar.)"
	unanswered = TRUE
	poke()

/datum/component/llm_npc/bartender/react_to_hostility(mob/living/hostile, damaging, kind)
	if(guard_bar && usable_gun() && hostile.stat == CONSCIOUS && hostile.body_position != LYING_DOWN && !recently_downed(hostile))
		warn_or_shoot(hostile, damaging)
	if(!shooting_at(hostile))
		return ..()

/datum/component/llm_npc/bartender/proc/recently_downed(mob/living/someone)
	var/downed_at = downed_by_me[someone.UID()]
	return downed_at && world.time - downed_at < BARTENDER_DOWNED_GRACE

/datum/component/llm_npc/bartender/proc/warn_or_shoot(mob/living/hostile, damaging)
	var/uid = hostile.UID()
	var/warned = offenders[uid]
	if(warned && world.time - warned < BARTENDER_OFFENSE_MEMORY)
		if(!shooting_at(hostile))
			open_fire(hostile, "kept at it after your warning", "Сам напросился!")
		return
	offenders[uid] = world.time
	var/static/list/warnings = list(
		"Руки убрал! Ещё раз — получишь дробью.",
		"Последнее предупреждение. Ещё раз — стреляю.",
		"Полегче! Тронешь ещё раз — пожалеешь.",
	)
	remember("(you warned [hostile.name]: one more time and you shoot)", own = TRUE)
	shout_at(hostile, pick(warnings), "Warn [hostile.name] sharply, in your own words and in one line: if they do it once more, you shoot.")

/datum/component/llm_npc/bartender/proc/shout_at(mob/living/someone, line, intent)
	if(intent)
		urge("([intent])", line, someone)
		return
	say_line(line, someone)

/datum/component/llm_npc/bartender/proc/shooting_at(mob/living/someone, action = "shoot")
	var/datum/weakref/target_ref = current_step?["target"]
	if(current_step?["do"] == action && target_ref?.resolve() == someone)
		return TRUE
	for(var/list/step in plan)
		target_ref = step["target"]
		if(step["do"] == action && target_ref?.resolve() == someone)
			return TRUE
	return FALSE

/datum/component/llm_npc/bartender/proc/open_fire(mob/living/someone, reason, line)
	var/obj/item/gun/gun = usable_gun()
	if(!gun)
		return
	remember("([someone.name] [reason], you open fire)", own = TRUE)
	shout_at(someone, line, "You are opening fire at [someone.name] because they [reason]. Shout one short line at them.")
	log_llm("[parent]: opening fire at [someone] ([someone.ckey]): [reason]")
	INVOKE_ASYNC(src, PROC_REF(interrupt_with), list(list("do" = "shoot", "target" = WEAKREF(someone), "item" = WEAKREF(gun), "guard" = TRUE)))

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
	id = short_id(id)
	if(known_drinks[id])
		return known_drinks[id]
	var/wanted = drink_key(id)
	if(!wanted)
		return
	for(var/known_id in known_drinks)
		var/datum/reagent/reagent = GLOB.chemical_reagents_list[known_drinks[known_id]]
		if(drink_key(reagent.name) == wanted)
			return known_drinks[known_id]

/datum/component/llm_npc/bartender/proc/plain_name(name)
	var/static/list/punctuation = list("-", "–", "—", "_", ".", ",", "!", "?", "«", "»", "\"", "'", "(", ")")
	var/static/regex/spaces = regex(@"\s+", "g")
	name = replacetext(lowertext("[name]"), "ё", "е")
	for(var/mark in punctuation)
		name = replacetext(name, mark, " ")
	return trim(spaces.Replace(name, " "))

/datum/component/llm_npc/bartender/proc/drink_key(name)
	var/list/stems = list()
	for(var/word in splittext(plain_name(name), " "))
		var/word_length = length_char(word)
		if(word_length)
			stems += word_length > 3 ? copytext_char(word, 1, word_length) : word
	return stems.Join(" ")

/datum/component/llm_npc/bartender/proc/find_dispensers()
	var/list/dispensers = list()
	for(var/obj/machinery/chem_dispenser/dispenser in range(BARTENDER_BAR_RANGE, work_origin()))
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
	for(var/list/order as anything in orders)
		var/datum/weakref/glass_ref = order["glass"]
		reserved += glass_ref?.resolve()
	for(var/obj/item/reagent_containers/container in npc.get_all_gear())
		if(istype(container, container_type) && !(container in reserved) && (allow_used || !container.reagents.total_volume))
			return container
	var/list/candidates = list()
	for(var/obj/item/thing in range(BARTENDER_BAR_RANGE, work_origin()))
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
	var/obj/machinery/vending/best
	for(var/obj/machinery/vending/vendor in range(BARTENDER_BAR_RANGE, work_origin()))
		if(!vendor.is_operational() || !glass_record(vendor, 1))
			continue
		if(!best || staff_side(vendor) > staff_side(best) || (staff_side(vendor) == staff_side(best) && get_dist(npc, vendor) < get_dist(npc, best)))
			best = vendor
	return best

/datum/component/llm_npc/bartender/proc/staff_side(atom/thing)
	var/turf/spot = get_turf(thing)
	if(staff_turfs[spot])
		return TRUE
	for(var/direction in GLOB.cardinal)
		if(staff_turfs[get_step(spot, direction)])
			return TRUE
	return FALSE

/datum/component/llm_npc/bartender/proc/glass_record(obj/machinery/vending/vendor, volume)
	var/datum/data/vending_product/best
	var/best_volume
	for(var/datum/data/vending_product/record as anything in vendor.product_records)
		if(!record.amount || !ispath(record.product_path, /obj/item/reagent_containers/cup/glass/drinkingglass))
			continue
		var/obj/item/reagent_containers/glass_type = record.product_path
		var/glass_volume = initial(glass_type.volume)
		if(glass_volume < volume)
			continue
		if(!best || glass_volume < best_volume)
			best = record
			best_volume = glass_volume
	return best

/datum/component/llm_npc/bartender/proc/vend_glass(obj/machinery/vending/vendor)
	var/mob/living/npc = parent
	if(!istype(vendor) || !vendor.vend_ready || !free_active_hand())
		return FALSE
	var/datum/data/vending_product/record = glass_record(vendor, current_step["volume"] || 1) || glass_record(vendor, 1)
	if(!record)
		return FALSE
	vendor.vend(record, npc)
	return TRUE

/datum/component/llm_npc/bartender/proc/reserved_containers()
	. = list()
	for(var/id in known_drinks)
		var/datum/weakref/glass_ref = known_atoms[id]
		. += glass_ref?.resolve()
	for(var/list/order as anything in orders)
		var/datum/weakref/glass_ref = order["glass"]
		. += glass_ref?.resolve()

/datum/component/llm_npc/bartender/proc/find_glass(volume, allow_far = FALSE)
	var/mob/living/npc = parent
	var/list/reserved = reserved_containers()
	for(var/obj/item/reagent_containers/cup/glass/drinkingglass/glass in npc.get_all_gear())
		if(!(glass in reserved) && !glass.reagents.total_volume && glass.reagents.maximum_volume >= volume)
			return glass
	var/list/candidates = list()
	for(var/obj/item/thing in range(BARTENDER_BAR_RANGE, work_origin()))
		if(isstorage(thing))
			candidates += thing.contents
		else
			candidates += thing
	var/obj/item/reagent_containers/near
	var/obj/item/reagent_containers/far
	for(var/obj/item/reagent_containers/cup/glass/drinkingglass/glass in candidates)
		if((glass in reserved) || glass.reagents.total_volume || glass.reagents.maximum_volume < volume)
			continue
		var/turf/spot = get_turf(glass)
		if(staff_turfs[spot] || counter_turfs[spot] || get_dist(npc, glass) <= BARTENDER_NEAR_GLASS)
			if(!near || get_dist(npc, glass) < get_dist(npc, near))
				near = glass
		else if(!far || get_dist(npc, glass) < get_dist(npc, far))
			far = glass
	return near || (allow_far ? far : null)

/datum/component/llm_npc/bartender/proc/plan_drink(list/portions, drink_id, allow_vend = TRUE, list/order)
	var/list/dispensers = find_dispensers()
	var/list/dispensable = available_reagents(dispensers)
	var/list/supply = supplies()
	var/list/available = dispensable | supply
	var/list/ingredients = list()
	var/needs_shaker = FALSE
	for(var/drink in portions)
		var/datum/reagent/reagent = GLOB.chemical_reagents_list[drink]
		if(!add_ingredients(drink, portions[drink], available, ingredients, 0))
			fail_plan("(you did not make [reagent.name]: you cannot make it here)")
			return list()
		if(needs_shaking(drink, available, 0))
			needs_shaker = TRUE
	var/drink_name = order?["drink"] || "the drink"
	var/total = 0
	for(var/ingredient in ingredients)
		total += max(1, round(ingredients[ingredient], 1))
	var/obj/item/reagent_containers/glass = find_glass(total)
	if(!glass)
		var/obj/machinery/vending/vendor = allow_vend && find_glass_vendor()
		if(vendor && (order?["flexible"] || glass_record(vendor, total)))
			return list(
				list("do" = "vend", "target" = WEAKREF(vendor), "order" = order, "volume" = total),
				list("do" = "mix", "portions" = portions, "order" = order),
			)
		glass = find_glass(total, TRUE) || find_glass(1, TRUE)
	if(!glass)
		fail_plan("(you did not make [drink_name]: there is no clean glass for it)")
		return list()
	if(total > glass.reagents.maximum_volume)
		if(!order?["flexible"])
			fail_plan("(you did not make [drink_name]: it is [total]u, more than your glass holds: [glass.reagents.maximum_volume]u)")
			return list()
		var/scale = glass.reagents.maximum_volume / total
		for(var/ingredient in ingredients)
			ingredients[ingredient] *= scale
	var/obj/item/reagent_containers/shaker
	if(needs_shaker)
		shaker = find_container(/obj/item/reagent_containers/cup/glass/shaker, allow_used = TRUE)
		if(!shaker)
			fail_plan("(you did not make [drink_name]: there is no shaker)")
			return list()
	if(drink_id)
		known_atoms[drink_id] = WEAKREF(glass)
	if(order)
		order["glass"] = WEAKREF(glass)

	var/obj/item/reagent_containers/mixer = shaker || glass
	var/list/steps = list()
	var/list/extra_steps = list()
	var/obj/machinery/chem_dispenser/current_dispenser
	var/list/portion
	for(var/ingredient in ingredients)
		if(!(ingredient in dispensable))
			var/list/supply_part = supply_steps(ingredient, max(1, round(ingredients[ingredient], 1)), mixer, order, supply)
			if(!length(supply_part))
				var/datum/reagent/lacking = GLOB.chemical_reagents_list[ingredient]
				fail_plan("(you did not make [drink_name]: there is not enough [lacking.name] at hand)")
				return list()
			extra_steps += supply_part
			continue
		if(!current_dispenser || !(ingredient in current_dispenser.dispensable_reagents))
			for(var/obj/machinery/chem_dispenser/dispenser as anything in dispensers)
				if(ingredient in dispenser.dispensable_reagents)
					current_dispenser = dispenser
					break
			portion = list()
			steps += list(list("do" = "dispense", "target" = WEAKREF(current_dispenser), "item" = WEAKREF(mixer), "reagents" = portion, "order" = order))
		portion[ingredient] = max(1, round(ingredients[ingredient], 1))
	steps += extra_steps
	for(var/list/step as anything in steps)
		if(step["do"] in list("dispense", "add"))
			step["empty_first"] = TRUE
			break
	if(shaker)
		steps += list(list("do" = "activate", "item" = WEAKREF(shaker), "order" = order))
		steps += list(list("do" = "pour", "target" = WEAKREF(glass), "item" = WEAKREF(shaker), "order" = order))
		steps += list(list("do" = "take", "target" = WEAKREF(glass), "order" = order))
	return steps

/datum/component/llm_npc/bartender/proc/is_alcoholic(drink)
	var/datum/reagent/consumable/ethanol/alcohol = GLOB.chemical_reagents_list[drink]
	return istype(alcohol) && alcohol.alcohol_perc > 0

/datum/component/llm_npc/bartender/proc/all_recipes()
	var/static/list/all_recipes
	if(all_recipes)
		return all_recipes
	all_recipes = list()
	for(var/reagent in GLOB.chemical_reactions_list)
		for(var/datum/chemical_reaction/reaction as anything in GLOB.chemical_reactions_list[reagent])
			if(reaction.result && reaction.result_amount && !all_recipes[reaction.result])
				all_recipes[reaction.result] = reaction
	return all_recipes

/datum/component/llm_npc/bartender/proc/missing_ingredients(reagent_type, list/available, list/missing, depth)
	if(reagent_type in available)
		return TRUE
	var/datum/chemical_reaction/reaction = depth < BARTENDER_RECIPE_DEPTH ? recipes()[reagent_type] : null
	if(!reaction)
		if(!depth)
			return FALSE
		missing |= reagent_type
		return TRUE
	for(var/required in reaction.required_reagents | reaction.required_catalysts)
		missing_ingredients(required, available, missing, depth + 1)
	return TRUE

/datum/component/llm_npc/bartender/proc/find_wanted(text)
	if(!istext(text) || !text)
		return
	var/id = short_id(text)
	if(wanted_drinks[id])
		return wanted_drinks[id]
	var/wanted = drink_key(id)
	if(!wanted)
		return
	for(var/wanted_id in wanted_drinks)
		var/datum/reagent/reagent = GLOB.chemical_reagents_list[wanted_drinks[wanted_id]]
		if(drink_key(reagent.name) == wanted)
			return wanted_drinks[wanted_id]

/datum/component/llm_npc/bartender/proc/find_grinder()
	for(var/obj/machinery/reagentgrinder/grinder in range(BARTENDER_BAR_RANGE, work_origin()))
		if(grinder.beaker && grinder.is_operational() && (!home_area || get_area(grinder) == home_area || staff_side(grinder) || place_of(grinder) == BARTENDER_BACKROOM))
			return grinder

/datum/component/llm_npc/bartender/proc/grind_yield(obj/machinery/reagentgrinder/grinder, obj/item/thing)
	. = list()
	if(istype(thing, /obj/item/stack/sheet))
		var/list/allowed = grinder.get_allowed_by_id(thing)
		for(var/reagent_type in allowed)
			if(allowed[reagent_type] > 0)
				.[reagent_type] = allowed[reagent_type] * (grinder.efficiency || 1)
	else if(istype(thing, /obj/item/reagent_containers/food/snacks/grown))
		var/list/juice = grinder.get_allowed_juice_by_id(thing)
		for(var/reagent_type in juice)
			.[reagent_type] = grinder.get_juice_amount(thing) * (grinder.efficiency || 1)

/datum/component/llm_npc/bartender/proc/raw_for(obj/machinery/reagentgrinder/grinder, reagent_type)
	. = list()
	for(var/item_type in grinder.blend_items)
		var/list/yield = grinder.blend_items[item_type]
		if(ispath(item_type, /obj/item/stack/sheet) && yield[reagent_type] > 0)
			var/obj/item/raw = item_type
			. += "grind [initial(raw.name)] sheets"
	for(var/item_type in grinder.juice_items)
		var/list/yield = grinder.juice_items[item_type]
		if(reagent_type in yield)
			var/obj/item/raw = item_type
			. += "juice [initial(raw.name)]"

/datum/component/llm_npc/bartender/proc/ingredient_hint(reagent_type)
	var/ask = "ask chemistry or cargo for it"
	if(ispath(reagent_type, /datum/reagent/consumable/ethanol))
		ask = "ask cargo for a bottle"
	else if(ispath(reagent_type, /datum/reagent/medicine))
		ask = "ask medbay or chemistry for it"
	else if(ispath(reagent_type, /datum/reagent/consumable))
		ask = "ask the kitchen or botany for it"
	var/obj/machinery/reagentgrinder/grinder = find_grinder()
	var/list/raw = grinder ? raw_for(grinder, reagent_type) : list()
	if(!length(raw))
		return ask
	return "[raw[1]] in your grinder, or [ask]"

/datum/component/llm_npc/bartender/proc/staff_stock(obj/item/thing)
	var/turf/spot = get_turf(thing)
	if(!isturf(thing.loc))
		return FALSE
	if(counter_turfs[spot])
		return FALSE
	if(!length(staff_turfs))
		return get_area(thing) == home_area
	return staff_side(thing) || place_of(thing) == BARTENDER_BACKROOM

/datum/component/llm_npc/bartender/proc/add_supply(list/supply, reagent_type, list/source)
	var/list/sources = supply[reagent_type] || list()
	sources += list(source)
	supply[reagent_type] = sources

/datum/component/llm_npc/bartender/proc/supplies()
	. = list()
	var/mob/living/npc = parent
	var/list/reserved = reserved_containers()
	var/list/candidates = npc.get_all_gear()
	var/list/raw = list()
	for(var/obj/item/thing in range(BARTENDER_BAR_RANGE, work_origin()))
		if(staff_stock(thing))
			candidates |= thing
		else if(isturf(thing.loc) && counter_turfs[thing.loc] && (isstack(thing) || istype(thing, /obj/item/reagent_containers/food/snacks/grown)))
			raw |= thing
	for(var/obj/item/reagent_containers/cup/container in candidates)
		if((container in reserved) || istype(container, /obj/item/reagent_containers/cup/glass/shaker) || istype(container, /obj/item/reagent_containers/cup/glass/drinkingglass) || !container.reagents?.total_volume)
			continue
		for(var/datum/reagent/reagent as anything in container.reagents.reagent_list)
			add_supply(., reagent.type, list("source" = WEAKREF(container), "amount" = reagent.volume))
	var/obj/machinery/reagentgrinder/grinder = find_grinder()
	if(!grinder)
		return
	for(var/datum/reagent/reagent as anything in grinder.beaker.reagents.reagent_list)
		add_supply(., reagent.type, list("source" = WEAKREF(grinder), "amount" = reagent.volume))
	for(var/obj/item/thing in candidates | raw)
		var/list/yield = grind_yield(grinder, thing)
		for(var/reagent_type in yield)
			add_supply(., reagent_type, list("source" = WEAKREF(grinder), "grind" = WEAKREF(thing), "mode" = isstack(thing) ? "grind" : "juice", "amount" = yield[reagent_type]))

/datum/component/llm_npc/bartender/proc/supply_steps(reagent_type, amount, obj/item/reagent_containers/mixer, list/order, list/supply)
	for(var/list/source as anything in supply[reagent_type])
		if(source["amount"] < amount)
			continue
		var/list/add = list("do" = "add", "target" = source["source"], "item" = WEAKREF(mixer), "reagent" = reagent_type, "amount" = amount, "order" = order)
		if(!source["grind"])
			return list(add)
		return list(list("do" = "grind", "target" = source["source"], "item" = source["grind"], "mode" = source["mode"], "order" = order), add)

/datum/component/llm_npc/bartender/proc/grind(obj/machinery/reagentgrinder/grinder, obj/item/thing)
	var/mob/living/npc = parent
	if(!istype(grinder) || grinder.operating || !grinder.beaker || !npc.Adjacent(grinder) || !hold_in_active_hand(thing) || length(grinder.holdingitems) >= grinder.limit)
		return FALSE
	var/obj/item/portion = thing
	if(isstack(thing))
		var/obj/item/stack/stack = thing
		if(stack.amount > 1)
			portion = stack.split(npc, 1)
	if(portion == thing ? !npc.transfer_item_to_loc(thing, grinder) : !portion.forceMove(grinder))
		return FALSE
	grinder.holdingitems += portion
	npc.face_atom(grinder)
	npc.visible_message(span_notice("[npc] загружа[PLUR_ET_YUT(npc)] [portion.declent_ru(ACCUSATIVE)] в [grinder.declent_ru(ACCUSATIVE)]."))
	if(current_step["mode"] == "juice")
		grinder.juice()
	else
		grinder.grind()
	return TRUE

/datum/component/llm_npc/bartender/proc/add_from(atom/source, obj/item/reagent_containers/mixer)
	var/mob/living/npc = parent
	var/obj/machinery/reagentgrinder/grinder = source
	var/datum/reagents/holder = istype(grinder) ? grinder.beaker?.reagents : source.reagents
	var/reagent_type = current_step["reagent"]
	var/amount = current_step["amount"]
	if(!holder || !hold_in_active_hand(mixer) || (!npc.Adjacent(source) && !(source in npc.get_all_gear())) || holder.get_reagent_amount(reagent_type) < amount)
		return FALSE
	if(current_step["empty_first"] && mixer.reagents.total_volume)
		mixer.reagents.clear_reagents()
		npc.visible_message(span_notice("[npc] выплёскива[PLUR_ET_YUT(npc)] остатки из [mixer.declent_ru(GENITIVE)]."))
	if(!holder.trans_id_to(mixer, reagent_type, amount))
		return FALSE
	var/datum/reagent/reagent = GLOB.chemical_reagents_list[reagent_type]
	npc.face_atom(source)
	npc.visible_message(span_notice("[npc] добавля[PLUR_ET_YUT(npc)] [lowertext(reagent.name)] в [mixer.declent_ru(ACCUSATIVE)]."))
	return TRUE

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
#undef BARTENDER_ZONE_LIMIT
#undef BARTENDER_WARN_GRACE
#undef BARTENDER_RESHOOT_GRACE
#undef BARTENDER_FORGIVE_TIME
#undef BARTENDER_OFFENSE_MEMORY
#undef BARTENDER_SERVED_LISTED
#undef BARTENDER_ROOM_LIMIT
#undef BARTENDER_COUNTER
#undef BARTENDER_BACKROOM
#undef BARTENDER_HALL
#undef BARTENDER_COUNTER_FRONT
#undef BARTENDER_CUTOFF_DRUNK
#undef BARTENDER_GUN_TROUBLE
#undef BARTENDER_CHORE_AFTER
#undef BARTENDER_CHORE_COOLDOWN
#undef BARTENDER_CHORE_GLASSES
#undef BARTENDER_VISIT_GAP
#undef BARTENDER_GREET_COOLDOWN
#undef BARTENDER_REGULAR_ROUNDS
#undef BARTENDER_REGULAR_DRINKS
#undef BARTENDER_RECIPE_TIME
#undef BARTENDER_REGULARS_FILE
#undef BARTENDER_MAX_COUNT
#undef BARTENDER_MAX_SHOVES
#undef BARTENDER_NEAR_GLASS
#undef BARTENDER_DOWNED_GRACE
#undef BARTENDER_GLASS_LIMIT
#undef BARTENDER_ALLOW_TIME
#undef BARTENDER_ALLOW_MAX_MINUTES
#undef BARTENDER_LISTED_WANTED
#undef BARTENDER_LISTED_SUPPLIES
