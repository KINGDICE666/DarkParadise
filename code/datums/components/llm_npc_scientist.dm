#define SCIENTIST_LAB_RANGE 7
#define SCIENTIST_LISTED_DESIGNS 5
#define SCIENTIST_LISTED_ITEMS 5
#define SCIENTIST_LISTED_LOOKUPS 4
#define SCIENTIST_LISTED_SLIMES 8
#define SCIENTIST_MAX_WAITS 90
#define SCIENTIST_MAX_PRINT 10
#define SCIENTIST_PERSON_LIMIT 12
#define SCIENTIST_PERSON_WINDOW (10 MINUTES)
#define SCIENTIST_IDLE_AFTER (40 SECONDS)
#define SCIENTIST_RESEARCH_COOLDOWN (2 MINUTES)
#define SCIENTIST_ANNOUNCE_COOLDOWN (5 MINUTES)
#define SCIENTIST_MATERIALS_COOLDOWN (15 MINUTES)
#define SCIENTIST_LOOKUP_TIME (2 MINUTES)
#define SCIENTIST_RESERVE_PRINTS 3
#define SCIENTIST_LAB "lab"
#define SCIENTIST_DESK "desk"
#define SCIENTIST_RUN_TIME (20 MINUTES)
#define SCIENTIST_RUN_ROUNDS 40
#define SCIENTIST_MAX_BORROWS 4
#define SCIENTIST_BORROW_COOLDOWN (10 MINUTES)
#define SCIENTIST_MATCH_EXACT 1000
#define SCIENTIST_MATCH_START 500
#define SCIENTIST_MATCH_PART 300
#define SCIENTIST_MATCH_WORDS 200
#define SCIENTIST_MATCH_SCALE 1000
#define SCIENTIST_LISTED_CHOICES 5
#define SCIENTIST_DESIGN_REFS 30
#define SCIENTIST_DESK_WALKS 3
#define SCIENTIST_WINDOW_OPEN_TIME (2 SECONDS)
#define SCIENTIST_AUTOLATHE_LOW 10
#define SCIENTIST_AUTOLATHE_FILL 30
#define SCIENTIST_LATHE_RESERVE 20
#define SCIENTIST_AUTOLATHE_COOLDOWN (1 MINUTES)
#define SCIENTIST_ASKED_RESERVE 5

/datum/component/llm_npc/scientist
	var/list/known_designs = list()
	var/list/orders = list()
	var/list/printed_for = list()
	var/list/tried_scans = list()
	var/list/good_scans = list()
	var/list/looked_up = list()
	var/looked_up_until = 0
	var/list/research_run
	var/list/bad_sheets = list()
	var/design_choices
	var/last_lookup
	var/list/design_refs = list()
	var/design_ref_count = 0
	COOLDOWN_DECLARE(research_cooldown)
	COOLDOWN_DECLARE(autolathe_cooldown)
	COOLDOWN_DECLARE(announce_cooldown)
	COOLDOWN_DECLARE(materials_cooldown)
	COOLDOWN_DECLARE(borrow_cooldown)

/datum/component/llm_npc/scientist/Initialize(persona)
	return ..(persona, get_area(parent))

/datum/component/llm_npc/scientist/role_instructions()
	return {"

You are a scientist of the research lab: you run the R&D console, the protolathe, the circuit imprinter, the destructive analyzer and the E.X.P.E.R.I-MENTOR. Help the crew with what they ask from science, and push research forward on your own when you are free.
research target=level: the research run, what people call «разбивка», «разбор» or «прокачать НИО»: you load the material sheets you hold or that lie next to you, then print the designs that raise research levels and deconstruct them in the destructive analyzer, one after another, until the levels reach the target (empty target: as high as printing allows) or the materials run out, then sync. One step does the whole run and you hear how it went. Start it right away when asked, do not only talk about it.
print target=design id or name item=person or name amount=number: print the design on the protolathe, the circuit imprinter or the autolathe (the right machine is picked for you), wait for it and hand it over: into the hands of a person in your lab, otherwise you put it on the front desk window, where people outside the lab take it. Every known design can be printed by its name, not only the listed ones. When several designs match the name, you are told the choices with their ids: pick the one the person meant, or ask them. Printing takes a while: never say it is ready or on the desk before you hear that you handed it over or left it there. Orders queue up: you can take a new one while printing.
lookup target=words: look up designs in the database: what they are, what they cost, which research levels they need. Many design names are in English: search with a key word, in English too («toolset», «implant»), not with a whole phrase. Use it before answering questions about designs, and never name a design you have not seen in your lists or lookups. A request to print needs no lookup first: print by the name the person said.
load target=protolathe, imprinter or autolathe item=sheets amount=number: load material sheets into the machine; without amount the whole stack goes in. When someone brings sheets, take them from the floor or ask them to hand them over, then load them.
To fill up a machine, leave item empty or name the material (item=glass): you find spare sheets by yourself, in your hands, the lab closets and on the floor, and for the autolathe also in the protolathe stock, and you hear what you loaded or what was missing.
You keep the autolathe of your lab stocked with metal and glass for the crew: when it runs low you refill it by yourself, and fill it at once when someone asks.
analyze target=item: put the item into the destructive analyzer and deconstruct it at the console to raise research levels. The item is destroyed.
experiment target=item: scan the item in the E.X.P.E.R.I-MENTOR; the right scan raises research, a wrong one can make the machine misbehave.
copy_disk target=research field or design item=disk: write a research field onto a tech disk or a design onto a design disk. load_disk item=disk: upload a disk into your console.
sync: sync research with the servers, so the whole station gets it.
feed target=slime: drop a monkey from the slime console stock to that slime. To get extracts, pull a dead slime next to the slime processor, then use the processor and take the extracts. Monkey cubes are loaded by putting them into the slime console.
A research level rises when you analyze or scan an item whose level in that field is equal to or higher than yours.
Rules of your department: the research director is your boss, do what they ask first. Weapons and armor come out in lockboxes that only security can open: say so. Do not print a pile of things for one person; a few items each is fine. Never analyze, scan or give away other people's things without their consent, nor your own work gear (ID, headset, disks in use). When materials run out, say so and ask cargo or the miners for sheets over the radio."}

/datum/component/llm_npc/scientist/role_names()
	return list("учен", "учён")

/datum/component/llm_npc/scientist/build_places()
	if(!home_area)
		return
	var/list/lab = list()
	for(var/turf/simulated/floor/floor in home_area)
		lab[floor] = TRUE
	var/list/desk = list()
	for(var/obj/structure/table/table as anything in find_desks())
		for(var/direction in GLOB.cardinal)
			var/turf/side = get_step(table, direction)
			if(lab[side] && !(locate(/obj/structure/table) in side) && !side.is_blocked_turf(exclude_mobs = TRUE))
				desk[side] = TRUE
	add_place(SCIENTIST_DESK, "behind the front desk window, where you leave prints for people outside the lab", desk)
	add_place(SCIENTIST_LAB, "[home_area], your lab", lab)
	home_place = SCIENTIST_LAB

/datum/component/llm_npc/scientist/proc/find_desks()
	. = list()
	if(!home_area || !post)
		return
	for(var/obj/machinery/door/window/windoor in range(SCIENTIST_LAB_RANGE * 2, post))
		var/obj/structure/table/table = locate() in get_turf(windoor)
		if(table && !table.flipped && (get_area(windoor) == home_area || get_area(get_step(windoor, windoor.dir)) == home_area || get_area(get_step(windoor, REVERSE_DIR(windoor.dir))) == home_area))
			. += table

/datum/component/llm_npc/scientist/proc/nearest_desk()
	var/mob/living/npc = parent
	var/obj/structure/table/best
	for(var/obj/structure/table/table as anything in find_desks())
		if(!best || get_dist(npc, table) < get_dist(npc, best))
			best = table
	return best

/datum/component/llm_npc/scientist/proc/find_console()
	var/mob/living/npc = parent
	var/obj/machinery/computer/rdconsole/best
	var/best_links = 0
	for(var/obj/machinery/computer/rdconsole/console in range(SCIENTIST_LAB_RANGE, work_origin()))
		var/links = !!console.linked_lathe + !!console.linked_imprinter + !!console.linked_destroy
		if(!console.is_operational() || !links)
			continue
		if(!best || links > best_links || (links == best_links && get_dist(npc, console) < get_dist(npc, best)))
			best = console
			best_links = links
	return best

/datum/component/llm_npc/scientist/proc/machine_materials(obj/machinery/r_n_d/machine, datum/research/files)
	var/static/list/materials_by_build = list()
	var/build_type = istype(machine, /obj/machinery/r_n_d/protolathe) ? PROTOLATHE : (istype(machine, /obj/machinery/r_n_d/circuit_imprinter) ? IMPRINTER : 0)
	var/key = "[build_type]"
	if(!materials_by_build[key])
		var/list/used = list()
		if(build_type)
			for(var/datum/design/design as anything in files.possible_designs)
				if(design.build_type & build_type)
					used |= design.materials
		materials_by_build[key] = used
	return materials_by_build[key]

/datum/component/llm_npc/scientist/proc/uses_sheets(obj/machinery/r_n_d/machine, obj/item/stack/sheets, datum/research/files)
	var/list/used = machine_materials(machine, files)
	for(var/material_id in sheets.materials)
		if(material_id in used)
			return TRUE
	return FALSE

/datum/component/llm_npc/scientist/proc/find_autolathe()
	for(var/obj/machinery/autolathe/autolathe in range(SCIENTIST_LAB_RANGE, work_origin()))
		if(autolathe.is_operational() && (!home_area || get_area(autolathe) == home_area))
			return autolathe

/datum/component/llm_npc/scientist/proc/material_box(obj/machinery/machine) as /datum/component/material_container
	if(istype(machine, /obj/machinery/r_n_d))
		var/obj/machinery/r_n_d/rnd_machine = machine
		return rnd_machine.materials
	return machine?.GetComponent(/datum/component/material_container)

/datum/component/llm_npc/scientist/proc/autolathe_needs(obj/machinery/autolathe/autolathe, low = SCIENTIST_AUTOLATHE_LOW, list/only)
	. = list()
	var/datum/component/material_container/box = material_box(autolathe)
	var/space = round((box.max_amount - box.total_amount) / MINERAL_MATERIAL_AMOUNT)
	for(var/material_id in list(MAT_METAL, MAT_GLASS))
		if(length(only) && !(material_id in only))
			continue
		var/sheets = round(box.amount(material_id) / MINERAL_MATERIAL_AMOUNT)
		if(sheets >= low || space < 1)
			continue
		var/wanted = min(SCIENTIST_AUTOLATHE_FILL - sheets, space)
		.[material_id] = wanted
		space -= wanted

/datum/component/llm_npc/scientist/proc/pure_sheets(obj/item/stack/sheet/sheets, material_id)
	if(length(sheets.materials) != 1 || belongs_to_someone_else(sheets) || is_reserved_stack(sheets))
		return FALSE
	if(islist(material_id))
		var/list/materials = material_id
		return sheets.materials[1] in materials
	return sheets.materials[material_id]

/datum/component/llm_npc/scientist/proc/is_reserved_stack(obj/item/stack/sheets)
	for(var/list/step in plan)
		var/datum/weakref/item_ref = step["item"]
		if(step["do"] == "load" && istype(item_ref) && item_ref.resolve() == sheets)
			return TRUE
	return FALSE

/datum/component/llm_npc/scientist/proc/idle_sheets(material_id)
	var/mob/living/npc = parent
	for(var/obj/item/stack/sheet/sheets in npc.get_all_gear())
		if(pure_sheets(sheets, material_id))
			return sheets
	var/obj/item/stack/sheet/loose
	for(var/atom/movable/thing in range(SCIENTIST_LAB_RANGE, work_origin()))
		if(home_area && get_area(thing) != home_area)
			continue
		if(istype(thing, /obj/structure/closet))
			var/obj/structure/closet/closet = thing
			if(closet.opened || closet.locked || closet.welded)
				continue
			for(var/obj/item/stack/sheet/sheets in closet)
				if(pure_sheets(sheets, material_id))
					return sheets
		else if(!loose && istype(thing, /obj/item/stack/sheet) && isturf(thing.loc) && pure_sheets(thing, material_id))
			loose = thing
	return loose

/datum/component/llm_npc/scientist/proc/restock_steps(obj/machinery/autolathe/autolathe, obj/machinery/computer/rdconsole/console, list/needs, reserve, list/missing, work = TRUE)
	. = list()
	for(var/material_id in needs)
		var/wanted = needs[material_id]
		var/obj/item/stack/sheet/sheets = idle_sheets(material_id)
		if(sheets)
			log_llm("[parent]: restocking [autolathe] with [sheets] ([min(wanted, sheets.amount)])")
			. += list(list("do" = "load", "target" = WEAKREF(autolathe), "item" = WEAKREF(sheets), "amount" = min(wanted, sheets.amount), "work" = work))
			continue
		var/found = FALSE
		for(var/obj/machinery/r_n_d/donor in list(console?.linked_lathe, console?.linked_imprinter))
			var/spare = round(donor.materials.amount(material_id) / MINERAL_MATERIAL_AMOUNT) - reserve
			if(spare < 1)
				continue
			log_llm("[parent]: restocking [autolathe] with [min(wanted, spare)] sheets of [CallMaterialName(material_id)] from [donor]")
			. += list(list("do" = "borrow", "target" = WEAKREF(donor), "into" = WEAKREF(autolathe), "material" = material_id, "amount" = min(wanted, spare), "work" = work))
			found = TRUE
			break
		if(!found)
			missing += CallMaterialName(material_id)

/datum/component/llm_npc/scientist/proc/restock_autolathe(obj/machinery/computer/rdconsole/console)
	if(!COOLDOWN_FINISHED(src, autolathe_cooldown))
		return FALSE
	var/obj/machinery/autolathe/autolathe = find_autolathe()
	if(!autolathe)
		return FALSE
	var/list/needs = autolathe_needs(autolathe)
	if(!length(needs))
		return FALSE
	COOLDOWN_START(src, autolathe_cooldown, SCIENTIST_AUTOLATHE_COOLDOWN)
	var/list/missing = list()
	var/list/steps = restock_steps(autolathe, console, needs, SCIENTIST_LATHE_RESERVE, missing)
	if(length(steps))
		report_failures = FALSE
		accept_plan(steps)
		return TRUE
	if(!COOLDOWN_FINISHED(src, materials_cooldown) || !length(headset_channels()))
		return FALSE
	COOLDOWN_START(src, materials_cooldown, SCIENTIST_MATERIALS_COOLDOWN)
	cue = "(The autolathe of your lab is running out of [missing.Join(" and ")], and there are no spare sheets in the lab or in the protolathe. You may ask cargo or the miners for them over the radio, in one short line.)"
	unanswered = TRUE
	think()
	return TRUE

/datum/component/llm_npc/scientist/proc/find_experimentor()
	for(var/obj/machinery/r_n_d/experimentor/experimentor in range(SCIENTIST_LAB_RANGE, work_origin()))
		if(experimentor.is_operational())
			return experimentor

/datum/component/llm_npc/scientist/proc/find_slime_console()
	var/mob/living/npc = parent
	for(var/obj/machinery/computer/camera_advanced/xenobio/console in range(SCIENTIST_LAB_RANGE, npc))
		if(console.is_operational())
			return console

/datum/component/llm_npc/scientist/proc/is_boss(mob/living/someone)
	var/list/access = someone?.get_access()
	return access == IGNORE_ACCESS || (islist(access) && (ACCESS_RD in access))

/datum/component/llm_npc/scientist/proc/research_gain(item_path, datum/research/files)
	var/obj/item/item_type = item_path
	var/list/gain = list()
	if(!ispath(item_type, /obj/item))
		return gain
	var/list/tech = params2list(initial(item_type.origin_tech))
	for(var/tech_id in tech)
		var/level = text2num(tech[tech_id])
		if(level && files.IsTechHigher(tech_id, level))
			gain[tech_id] = level
	return gain

/datum/component/llm_npc/scientist/proc/describe_gain(list/gain, datum/research/files)
	var/list/parts = list()
	for(var/tech_id in gain)
		var/datum/tech/tech = files.known_tech[tech_id]
		parts += "[tech?.name || tech_id] [gain[tech_id]]"
	return parts.Join(", ")

/datum/component/llm_npc/scientist/proc/describe_materials(obj/machinery/machine)
	var/datum/component/material_container/box = material_box(machine)
	var/list/parts = list()
	for(var/material_id in box.materials)
		var/amount = box.amount(material_id)
		if(amount)
			parts += "[CallMaterialName(material_id)] [round(amount / MINERAL_MATERIAL_AMOUNT, 0.1)]"
	return length(parts) ? "[parts.Join(", ")] sheets" : "no materials"

/datum/component/llm_npc/scientist/proc/describe_cost(datum/design/design, obj/machinery/machine)
	var/list/costs = list()
	var/coeff = 1
	var/obj/machinery/r_n_d/rnd_machine = machine
	var/obj/machinery/autolathe/autolathe = machine
	if(istype(rnd_machine))
		coeff = rnd_machine.efficiency_coeff
	else if(istype(autolathe))
		coeff = 1 / autolathe.get_coeff(design)
	for(var/material_id in design.materials)
		costs += "[CallMaterialName(material_id)] [round(design.materials[material_id] * coeff / MINERAL_MATERIAL_AMOUNT, 0.01)]"
	return "[costs.Join(", ")] sheets"

/datum/component/llm_npc/scientist/proc/design_machine(obj/machinery/computer/rdconsole/console, datum/design/design)
	if((design.build_type & PROTOLATHE) && console.linked_lathe)
		return console.linked_lathe
	if((design.build_type & IMPRINTER) && console.linked_imprinter)
		return console.linked_imprinter

/datum/component/llm_npc/scientist/proc/autolathe_design(datum/design/design)
	var/obj/machinery/autolathe/autolathe = find_autolathe()
	if(!autolathe || !(design.build_type & AUTOLATHE) || !autolathe.files.known_designs[design.id] || length(design.make_reagents))
		return
	if(!autolathe.hacked && (PRINTER_CATEGORY_HACKED in design.category))
		return
	return autolathe

/datum/component/llm_npc/scientist/proc/print_machine(obj/machinery/computer/rdconsole/console, datum/design/design)
	var/obj/machinery/r_n_d/machine = design_machine(console, design)
	var/obj/machinery/autolathe/autolathe = autolathe_design(design)
	if(!machine || !autolathe)
		return machine || autolathe
	if(console.get_max_build_amount(machine, design) < 1 && autolathe.can_build(design))
		return autolathe
	return machine

/datum/component/llm_npc/scientist/proc/can_print(obj/machinery/computer/rdconsole/console, obj/machinery/machine, datum/design/design, amount)
	var/obj/machinery/autolathe/autolathe = machine
	if(istype(autolathe))
		return autolathe.can_build(design, amount)
	return console.get_max_build_amount(machine, design) >= amount

/datum/component/llm_npc/scientist/proc/design_by_id(design_id, obj/machinery/computer/rdconsole/console)
	if(!design_id)
		return
	var/datum/design/design = console.files.known_designs[design_id]
	if(design)
		return design
	var/obj/machinery/autolathe/autolathe = find_autolathe()
	return autolathe?.files.known_designs[design_id]

/datum/component/llm_npc/scientist/proc/research_candidates(obj/machinery/computer/rdconsole/console)
	var/static/list/dangerous_prints = typecacheof(list(
		/obj/item/gun,
		/obj/item/ammo_box,
		/obj/item/ammo_casing,
		/obj/item/grenade,
		/obj/item/transfer_valve,
	))
	var/datum/research/files = console.files
	var/list/candidates = list()
	for(var/design_id in files.known_designs)
		var/datum/design/design = files.known_designs[design_id]
		if(length(design.make_reagents) || design.locked || !design_machine(console, design) || is_type_in_typecache(design.build_path, dangerous_prints))
			continue
		var/list/gain = research_gain(design.build_path, files)
		if(!length(gain))
			continue
		var/score = 0
		for(var/tech_id in gain)
			var/datum/tech/tech = files.known_tech[tech_id]
			score += gain[tech_id] - tech.level + 1
		candidates[design] = score
	sortTim(candidates, GLOBAL_PROC_REF(cmp_numeric_dsc), associative = TRUE)
	return candidates

/datum/component/llm_npc/scientist/proc/research_levels(datum/research/files)
	. = list()
	for(var/tech_id in files.known_tech)
		var/datum/tech/tech = files.known_tech[tech_id]
		.[tech_id] = tech.level

/datum/component/llm_npc/scientist/proc/raised_since(list/levels, datum/research/files)
	. = list()
	for(var/tech_id in files.known_tech)
		var/datum/tech/tech = files.known_tech[tech_id]
		if(tech.level > levels[tech_id])
			. += "[tech.name] [levels[tech_id]]→[tech.level]"

/datum/component/llm_npc/scientist/describe_person(mob/living/someone, list/details)
	..()
	prune_orders()
	if(ishuman(someone) && is_boss(someone))
		details += "your boss"
	for(var/list/order as anything in orders)
		var/datum/weakref/customer_ref = order["customer"]
		if(customer_ref?.resolve() == someone)
			details += "waits for [order["name"]] from you"

/datum/component/llm_npc/scientist/describe_role(list/situation)
	known_designs = list()
	var/obj/machinery/computer/rdconsole/console = find_console()
	if(!console)
		situation += "There is no working R&D console with linked machines at your lab, you cannot do research now."
	else
		describe_lab(situation, console)
	if(length(orders))
		var/list/lines = list()
		for(var/list/order as anything in orders)
			lines += "[order["name"]] for [order["who"]]"
		situation += "Your print orders in progress: [lines.Join("; ")]."
	if(research_run && console)
		var/list/raised = raised_since(research_run["levels"], console.files)
		situation += "You are in the middle of a research run[research_run["goal"] ? " up to level [research_run["goal"]]" : ""], [research_run["rounds"]] items so far[length(raised) ? ", raised [raised.Join(", ")]" : ""]; it goes on by itself, use stop only when told to stop it."
	if(length(looked_up) && world.time < looked_up_until)
		situation += "Designs you looked up: [looked_up.Join("; ")]."
	describe_xenobiology(situation)

/datum/component/llm_npc/scientist/proc/describe_lab(list/situation, obj/machinery/computer/rdconsole/console)
	var/datum/research/files = console.files
	var/list/levels = list()
	for(var/tech_id in files.known_tech)
		var/datum/tech/tech = files.known_tech[tech_id]
		levels += "[tech.name] [tech.level]"
	situation += "Research levels on [id_of(console) || list_atom(console, "o")]: [levels.Join(", ")]."
	for(var/obj/machinery/r_n_d/machine in list(console.linked_lathe, console.linked_imprinter))
		var/list/used = list()
		for(var/material_id in machine_materials(machine, files))
			used += CallMaterialName(material_id)
		situation += "[id_of(machine) || list_atom(machine, "o")][machine.busy ? " (working)" : ""] holds [describe_materials(machine)]; it prints only from [used.Join(", ")]."
	var/obj/machinery/autolathe/autolathe = find_autolathe()
	if(autolathe)
		situation += "[id_of(autolathe) || list_atom(autolathe, "o")] holds [describe_materials(autolathe)][length(autolathe_needs(autolathe)) ? ", running low" : ""]; the crew prints basic tools there, you keep it stocked with metal and glass."
	var/obj/machinery/r_n_d/destructive_analyzer/analyzer = console.linked_destroy
	if(analyzer)
		situation += "[id_of(analyzer) || list_atom(analyzer, "o")][analyzer.busy ? " (working)" : ""]: [analyzer.loaded_item ? "holds [analyzer.loaded_item.declent_ru(ACCUSATIVE)]" : "empty"]."
	var/obj/machinery/r_n_d/experimentor/experimentor = find_experimentor()
	if(experimentor)
		situation += "[id_of(experimentor) || list_atom(experimentor, "o")]: [COOLDOWN_FINISHED(experimentor, run_experiment) ? "ready" : "cooling down"][experimentor.loaded_item ? ", holds [experimentor.loaded_item.declent_ru(ACCUSATIVE)]" : ""]."

	var/list/lines = list()
	for(var/datum/design/design as anything in research_candidates(console))
		var/obj/machinery/r_n_d/machine = design_machine(console, design)
		var/id = "b[length(known_designs) + 1]"
		known_designs[id] = design
		var/affordable = console.get_max_build_amount(machine, design) >= 1
		lines += "[id] [design.build_object_name] ([describe_gain(research_gain(design.build_path, files), files)]; [machine.declent_ru(NOMINATIVE)][affordable ? "" : "; not enough materials: [describe_cost(design, machine)]"])"
		if(length(lines) >= SCIENTIST_LISTED_DESIGNS)
			break
	situation += "Designs that raise research when printed and analyzed: [length(lines) ? lines.Join("; ") : "none, research needs items from other departments now"]."

	lines = list()
	for(var/id in known_atoms)
		if(copytext(id, 1, 2) != "i")
			continue
		var/datum/weakref/thing_ref = known_atoms[id]
		var/obj/item/thing = thing_ref.resolve()
		if(!thing || is_work_gear(thing) || belongs_to_someone_else(thing))
			continue
		var/list/gain = research_gain(thing.type, files)
		if(length(gain))
			lines += "[id] ([describe_gain(gain, files)])"
		if(length(lines) >= SCIENTIST_LISTED_ITEMS)
			break
	if(length(lines))
		situation += "Items here that would raise research: [lines.Join(", ")]."

/datum/component/llm_npc/scientist/proc/describe_xenobiology(list/situation)
	var/mob/living/npc = parent
	var/obj/machinery/computer/camera_advanced/xenobio/slime_console = find_slime_console()
	var/list/lines = list()
	for(var/mob/living/simple_animal/slime/slime in view(SCIENTIST_LAB_RANGE, npc))
		var/list/state = list(slime.colour, slime.age_state.age == SLIME_BABY ? "baby" : "adult")
		if(slime.stat == DEAD)
			state += "dead"
		else
			state += slime.nutrition <= slime.get_hunger_nutrition() ? "hungry" : "fed"
		lines += "[id_of(slime) || list_atom(slime, "p")] ([state.Join(", ")])"
		if(length(lines) >= SCIENTIST_LISTED_SLIMES)
			break
	if(!slime_console && !length(lines))
		return
	if(slime_console)
		situation += "[id_of(slime_console) || list_atom(slime_console, "o")] has [round(slime_console.monkeys)] monkeys in stock."
	if(length(lines))
		situation += "Slimes: [lines.Join(", ")]."

/datum/component/llm_npc/scientist/proc/search_stems(text)
	. = list()
	for(var/word in splittext(text, " "))
		var/word_length = length_char(word)
		if(word_length < 3)
			continue
		. += word_length > 5 ? copytext_char(word, 1, word_length - 1) : (word_length > 3 ? copytext_char(word, 1, word_length) : word)

/datum/component/llm_npc/scientist/proc/design_score(datum/design/design, text, list/stems)
	. = 0
	var/obj/item/build_path = design.build_path
	for(var/design_name in list(design.build_object_name, design.name == /datum/design::name ? null : design.name, build_path ? initial(build_path.name) : null))
		if(!design_name)
			continue
		design_name = replacetext(lowertext(design_name), "ё", "е")
		if(design_name == text)
			return SCIENTIST_MATCH_EXACT
		var/position = findtext(design_name, text)
		if(position)
			. = max(., position == 1 ? SCIENTIST_MATCH_START : SCIENTIST_MATCH_PART)
			continue
		var/matched = 0
		for(var/stem in stems)
			if(findtext(design_name, stem))
				matched++
		if(matched)
			. = max(., round(SCIENTIST_MATCH_WORDS * matched / length(stems)))

/datum/component/llm_npc/scientist/proc/rank_designs(text, list/designs)
	. = list()
	text = replacetext(lowertext(trim(text)), "ё", "е")
	if(!text)
		return
	var/list/stems = search_stems(text)
	for(var/datum/design/design as anything in designs)
		var/score = design_score(design, text, stems)
		if(score)
			.[design] = score * SCIENTIST_MATCH_SCALE - min(length_char(design.build_object_name), SCIENTIST_MATCH_SCALE - 1)
	sortTim(., GLOBAL_PROC_REF(cmp_numeric_dsc), associative = TRUE)

/datum/component/llm_npc/scientist/proc/find_design(text, obj/machinery/computer/rdconsole/console)
	design_choices = null
	if(!istext(text) || !text)
		return
	var/id = short_id(text)
	var/datum/design/design = known_designs[id] || design_by_id(design_refs[id], console)
	if(design)
		return design
	var/list/printable = list()
	for(var/design_id in console.files.known_designs)
		var/datum/design/candidate = console.files.known_designs[design_id]
		if(design_machine(console, candidate) && !length(candidate.make_reagents))
			printable += candidate
	var/obj/machinery/autolathe/autolathe = find_autolathe()
	if(autolathe)
		for(var/design_id in autolathe.files.known_designs)
			var/datum/design/candidate = autolathe.files.known_designs[design_id]
			if(autolathe_design(candidate))
				printable |= candidate
	var/list/ranked = rank_designs(text, printable)
	if(!length(ranked))
		return
	var/list/open = list()
	for(var/datum/design/candidate as anything in ranked)
		if(!candidate.locked)
			open[candidate] = ranked[candidate]
	if(length(open) && round(open[open[1]] / SCIENTIST_MATCH_SCALE, 1) >= SCIENTIST_MATCH_WORDS)
		ranked = open
	var/datum/design/best = ranked[1]
	var/best_score = round(ranked[best] / SCIENTIST_MATCH_SCALE, 1)
	var/list/tied = list()
	for(var/datum/design/candidate as anything in ranked)
		if(round(ranked[candidate] / SCIENTIST_MATCH_SCALE, 1) < best_score)
			break
		tied += candidate
	if(best_score >= SCIENTIST_MATCH_EXACT || (length(tied) == 1 && best_score >= SCIENTIST_MATCH_WORDS))
		return best
	var/list/choices = list()
	for(var/datum/design/candidate as anything in ranked)
		var/description = candidate.build_object_desc || candidate.desc
		description = description && description != /datum/design::desc ? "; [copytext_char(html_decode(STRIP_HTML_FULL(description, 60)), 1, 60)]" : ""
		var/obj/machinery/machine = print_machine(console, candidate)
		choices += "[design_ref(candidate)] [candidate.build_object_name] ([machine.declent_ru(NOMINATIVE)][candidate.locked ? ", in a lockbox only security can open" : ""][description])"
		if(length(choices) >= SCIENTIST_LISTED_CHOICES)
			break
	design_choices = choices.Join("; ")

/datum/component/llm_npc/scientist/proc/design_ref(datum/design/design)
	for(var/id in design_refs)
		if(design_refs[id] == design.id)
			return id
	var/id = "c[++design_ref_count]"
	design_refs[id] = design.id
	if(length(design_refs) > SCIENTIST_DESIGN_REFS)
		design_refs.Cut(1, 2)
	return id

/datum/component/llm_npc/scientist/proc/no_design(text)
	if(design_choices)
		return "(several designs match [text]: [design_choices]. Use the id of the one they meant, or ask them which one)"
	return "(there is no design called [text] in your R&D database: look it up by a key word, in English too)"

/datum/component/llm_npc/scientist/proc/lookup(text, obj/machinery/computer/rdconsole/console)
	looked_up = list()
	if(!istext(text) || !length(trim(text)))
		return
	text = trim(text)
	last_lookup = lowertext(text)
	var/datum/research/files = console.files
	var/list/candidates = list()
	for(var/datum/design/design as anything in files.possible_designs)
		if(((design.build_type & (PROTOLATHE | IMPRINTER)) && islist(design.req_tech)) || autolathe_design(design))
			candidates += design
	for(var/datum/design/design as anything in rank_designs(text, candidates))
		var/list/needs = list()
		var/obj/machinery/machine = print_machine(console, design)
		var/known = files.known_designs[design.id] || istype(machine, /obj/machinery/autolathe)
		if(!istype(machine, /obj/machinery/autolathe))
			for(var/tech_id in design.req_tech)
				var/datum/tech/tech = files.known_tech[tech_id]
				needs += "[tech?.name || tech_id] [design.req_tech[tech_id]] (you have [tech?.level || 0])"
		var/list/parts = list(known ? "known, you can print it" : "not researched yet")
		parts += machine ? machine.declent_ru(NOMINATIVE) : (design.build_type & PROTOLATHE ? "protolathe" : "circuit imprinter")
		parts += describe_cost(design, machine)
		if(length(needs))
			parts += "needs [needs.Join(", ")]"
		if(design.locked)
			parts += "comes out in a lockbox for [get_access_desc(design.access_requirement[1])]"
		var/description = design.build_object_desc || design.desc
		if(description && description != /datum/design::desc)
			parts += copytext_char(html_decode(STRIP_HTML_FULL(description, 120)), 1, 120)
		looked_up += "[known && machine ? "[design_ref(design)] " : ""][design.build_object_name || design.name]: [parts.Join("; ")]"
		if(length(looked_up) >= SCIENTIST_LISTED_LOOKUPS)
			break
	if(!length(looked_up))
		looked_up += "nothing called [text] in the database; many names are in English, try another key word or an English one"
	looked_up_until = world.time + SCIENTIST_LOOKUP_TIME

/datum/component/llm_npc/scientist/proc/find_tech(text, datum/research/files)
	if(!istext(text) || !text)
		return
	text = lowertext(trim(text))
	for(var/tech_id in files.known_tech)
		var/datum/tech/tech = files.known_tech[tech_id]
		if(lowertext(tech_id) == text || findtext(lowertext(tech.name), text) || findtext(text, lowertext(tech.name)))
			return tech

/datum/component/llm_npc/scientist/make_steps(list/raw_step)
	var/action = raw_step["do"]
	if(action in list("put", "use"))
		var/atom/machine = find_atom(raw_step["target"])
		var/obj/item/item = find_atom(raw_step["item"])
		if(istype(machine, /obj/machinery/r_n_d/destructive_analyzer) && isitem(item))
			return analyze_steps(item)
		if(istype(machine, /obj/machinery/r_n_d/experimentor) && isitem(item))
			return experiment_steps(item)
		if((istype(machine, /obj/machinery/r_n_d) || istype(machine, /obj/machinery/autolathe)) && isstack(item))
			action = "load"
	if(action == "feed")
		return feed_steps(find_atom(raw_step["target"]))
	if(action in list("breakdown", "research_run"))
		action = "research"
	if(action == "experiment")
		var/obj/item/thing = find_atom(raw_step["target"])
		return experiment_steps(isitem(thing) ? thing : find_atom(raw_step["item"]))
	if(!(action in list("print", "load", "analyze", "sync", "lookup", "copy_disk", "load_disk", "research")))
		return ..()
	var/obj/machinery/computer/rdconsole/console = find_console()
	if(!console)
		fail_plan("(there is no working R&D console at your lab)")
		return list()
	switch(action)
		if("print")
			return print_steps(raw_step, console)
		if("research")
			if(!console.linked_destroy || !(console.linked_lathe || console.linked_imprinter))
				fail_plan("(a research run needs a protolathe or a circuit imprinter and a destructive analyzer linked to the R&D console)")
				return list()
			if(research_run || planned("research_run"))
				step_feedback = TRUE
				return list()
			var/static/regex/number = regex(@"\d+")
			var/goal = number.Find("[raw_step["target"]] [raw_step["amount"]]") ? clamp(text2num(number.match), 1, 20) : 0
			return list(list("do" = "research_run", "target" = WEAKREF(console), "goal" = goal, "work" = TRUE))
		if("lookup")
			step_feedback = TRUE
			var/wanted = raw_step["target"] || raw_step["item"]
			if(istext(wanted) && lowertext(trim(wanted)) == last_lookup && world.time < looked_up_until)
				fail_plan("(you have just looked up [wanted]: the result is under \"Designs you looked up\"; try another key word or answer with what you found)")
				return list()
			lookup(wanted, console)
			follow_up()
			return list()
		if("load")
			var/obj/machinery/r_n_d/machine = find_atom(raw_step["target"])
			var/obj/item/stack/sheets = find_atom(raw_step["item"])
			var/obj/machinery/autolathe/autolathe = istype(machine, /obj/machinery/autolathe) ? machine : null
			var/target_text = istext(raw_step["target"]) ? lowertext(raw_step["target"]) : ""
			if(!autolathe && (findtext(target_text, "autolathe") || findtext(target_text, "автолат")))
				autolathe = find_autolathe()
			if(!autolathe && !istype(machine))
				if(findtext(target_text, "imprinter") || findtext(target_text, "принтер"))
					machine = console.linked_imprinter
				else if(findtext(target_text, "protolathe") || findtext(target_text, "протолат"))
					machine = console.linked_lathe
			if(!isstack(sheets))
				var/atom/into = autolathe || machine
				if(into && !istype(into, /obj/machinery/r_n_d) && !istype(into, /obj/machinery/autolathe))
					fail_plan("(you load sheets only into the protolathe, the circuit imprinter or the autolathe)")
					return list()
				return fill_steps(into, console, raw_step["item"])
			if(autolathe)
				if(!material_box(autolathe).get_item_material_amount(sheets))
					fail_plan("(the autolathe takes only metal and glass)")
					return list()
				var/autolathe_amount = round(text2num("[raw_step["amount"]]"))
				return list(list("do" = "load", "target" = WEAKREF(autolathe), "item" = WEAKREF(sheets), "amount" = autolathe_amount > 0 ? autolathe_amount : null))
			if(!istype(machine) || !uses_sheets(machine, sheets, console.files))
				machine = null
				for(var/obj/machinery/r_n_d/linked in list(console.linked_lathe, console.linked_imprinter))
					if(uses_sheets(linked, sheets, console.files))
						machine = linked
						break
			if(!machine)
				fail_plan("(no linked machine prints from [sheets.declent_ru(NOMINATIVE)], there is no point loading it)")
				return list()
			var/amount = round(text2num("[raw_step["amount"]]"))
			return list(list("do" = "load", "target" = WEAKREF(machine), "item" = WEAKREF(sheets), "amount" = amount > 0 ? amount : null))
		if("analyze")
			var/obj/item/thing = find_atom(raw_step["target"])
			if(!isitem(thing))
				thing = find_atom(raw_step["item"])
			if(!isitem(thing))
				fail_plan("(analyze needs an item)")
				return list()
			return analyze_steps(thing)
		if("sync")
			return list(list("do" = "sync", "target" = WEAKREF(console)))
		if("copy_disk", "load_disk")
			return disk_steps(action, raw_step, console)

/datum/component/llm_npc/scientist/proc/sheet_materials(text)
	. = list()
	if(!istext(text) || !length(trim(text)))
		return
	text = replacetext(lowertext(text), "ё", "е")
	var/static/list/synonyms = list(
		"металл" = MAT_METAL,
		"метал" = MAT_METAL,
		"желез" = MAT_METAL,
		"сталь" = MAT_METAL,
		"стали" = MAT_METAL,
		"metal" = MAT_METAL,
		"iron" = MAT_METAL,
		"steel" = MAT_METAL,
		"стекл" = MAT_GLASS,
		"плазм" = MAT_PLASMA,
		"блюспейс" = MAT_BLUESPACE,
	)
	for(var/word in synonyms)
		if(findtext(text, word))
			. |= synonyms[word]
	var/static/list/material_ids = list(MAT_METAL, MAT_GLASS, MAT_SILVER, MAT_GOLD, MAT_DIAMOND, MAT_URANIUM, MAT_PLASMA, MAT_BLUESPACE, MAT_BANANIUM, MAT_TRANQUILLITE, MAT_TITANIUM, MAT_PLASTIC)
	for(var/material_id in material_ids)
		var/name = replacetext(lowertext(CallMaterialName(material_id)), "ё", "е")
		var/stem = length_char(name) > 5 ? copytext_char(name, 1, length_char(name) - 1) : name
		if(findtext(text, stem) || findtext(text, material_id))
			. |= material_id

/datum/component/llm_npc/scientist/proc/fill_steps(obj/machinery/machine, obj/machinery/computer/rdconsole/console, item_text)
	var/list/only = sheet_materials(item_text)
	var/obj/machinery/autolathe/autolathe = machine
	if(istype(autolathe))
		var/list/needs = autolathe_needs(autolathe, SCIENTIST_AUTOLATHE_FILL, only)
		if(!length(needs))
			fail_plan("(the autolathe already holds [describe_materials(autolathe)]; it is full enough, say so)")
			return list()
		var/list/missing = list()
		var/list/steps = restock_steps(autolathe, console, needs, SCIENTIST_ASKED_RESERVE, missing, FALSE)
		if(length(missing))
			var/missing_text = "(there are no spare [missing.Join(" and ")] sheets for the autolathe: none in your hands, the lab closets or on the floor, and the protolathe and the imprinter have no more than their reserve; ask cargo or the miners for them)"
			if(length(steps))
				remember(missing_text, own = TRUE)
			else
				fail_plan(missing_text)
		return steps
	var/obj/machinery/r_n_d/rnd_machine = machine
	var/list/usable = istype(rnd_machine) ? machine_materials(rnd_machine, console.files) : (machine_materials(console.linked_lathe, console.files) | machine_materials(console.linked_imprinter, console.files))
	if(length(only))
		usable &= only
	var/list/steps = list()
	var/list/used_stacks = list()
	for(var/material_id in usable)
		var/obj/item/stack/sheet/sheets = idle_sheets(material_id)
		if(!sheets || (sheets in used_stacks))
			continue
		var/obj/machinery/r_n_d/into = istype(rnd_machine) ? rnd_machine : null
		if(!into)
			for(var/obj/machinery/r_n_d/linked in list(console.linked_lathe, console.linked_imprinter))
				if(uses_sheets(linked, sheets, console.files))
					into = linked
					break
		if(!into)
			continue
		used_stacks += sheets
		steps += list(list("do" = "load", "target" = WEAKREF(into), "item" = WEAKREF(sheets)))
	if(!length(steps))
		fail_plan("(there are no spare [length(only) ? "[CallMaterialName(only[1])] " : ""]sheets to load: none in your hands, the lab closets or on the floor; ask cargo or the miners, or ask whoever brings them to hand them over)")
	return steps

/datum/component/llm_npc/scientist/proc/is_work_gear(obj/item/thing)
	var/mob/living/npc = parent
	if(istype(thing, /obj/item/card/id) || istype(thing, /obj/item/pda) || istype(thing, /obj/item/radio/headset))
		return TRUE
	return (thing in npc.get_equipped_items()) && !npc.is_in_hands(thing)

/datum/component/llm_npc/scientist/proc/belongs_to_someone_else(obj/item/thing)
	var/mob/living/holder = get(thing, /mob/living)
	return holder && holder != parent

/datum/component/llm_npc/scientist/proc/print_steps(list/raw_step, obj/machinery/computer/rdconsole/console, datum/design/auto_design)
	var/auto = !!auto_design
	var/datum/design/design = auto_design || find_design(raw_step["target"], console)
	var/choices = design_choices
	var/for_whom = raw_step["item"]
	if(!design && !choices)
		design = find_design(raw_step["item"], console)
		choices = design_choices
		if(design || choices)
			for_whom = raw_step["target"]
	if(!design)
		design_choices = choices
		fail_plan(no_design(for_whom == raw_step["item"] ? raw_step["target"] : raw_step["item"]))
		return list()
	var/obj/machinery/machine = auto ? design_machine(console, design) : print_machine(console, design)
	if(!machine)
		fail_plan("(no linked machine can print [design.build_object_name])")
		return list()
	var/obj/machinery/autolathe/autolathe = machine
	var/on_autolathe = istype(autolathe)
	var/amount = clamp(round(text2num("[raw_step["amount"]]")) || 1, 1, SCIENTIST_MAX_PRINT)
	if(on_autolathe && length(autolathe.queue) + amount >= autolathe.queue_max_len)
		fail_plan("(the autolathe queue is full, wait until it prints what is queued)")
		return list()
	if(!can_print(console, machine, design, amount))
		fail_plan("(not enough materials in [machine.declent_ru(PREPOSITIONAL)] to print [amount > 1 ? "[amount] x " : ""][design.build_object_name]: it needs [describe_cost(design, machine)] each, there is [describe_materials(machine)][on_autolathe ? "; fill it with load target=autolathe first" : ""])")
		return list()
	var/mob/living/customer = find_atom(for_whom)
	if(!isliving(customer) || customer == parent)
		customer = null
	var/who = customer?.name || (find_place(for_whom) ? "the one who asked" : person_name(for_whom))
	if(who && !is_boss(customer))
		var/recent = printed_recently(who)
		if(recent + amount > SCIENTIST_PERSON_LIMIT)
			fail_plan("(you already printed [recent] items for [who] lately; politely refuse more unless the research director allows it)")
			return list()
	var/list/order
	if(who)
		order = list("name" = "[amount > 1 ? "[amount] x " : ""][design.build_object_name]", "who" = who, "customer" = WEAKREF(customer), "channel" = reply_channel, "since" = world.time)
		orders += list(order)
		for(var/i in 1 to amount)
			printed_for[who] += list(world.time)
	var/list/print = list("do" = "print", "target" = WEAKREF(on_autolathe ? machine : console), "machine" = WEAKREF(machine), "design" = design.id, "amount" = amount, "locked" = design.locked, "work" = auto)
	var/list/collect = list("do" = "collect", "target" = WEAKREF(machine), "design" = design.id, "analyze" = auto, "work" = auto)
	if(order)
		print["order"] = order
		collect["order"] = order
	return list(print, collect)

/datum/component/llm_npc/scientist/proc/printed_recently(who)
	var/list/times = printed_for[who]
	if(!times)
		return 0
	for(var/time in times.Copy())
		if(world.time - time > SCIENTIST_PERSON_WINDOW)
			times -= time
	return length(times)

/datum/component/llm_npc/scientist/proc/analyze_steps(obj/item/thing)
	var/obj/machinery/computer/rdconsole/console = find_console()
	var/obj/machinery/r_n_d/destructive_analyzer/analyzer = console?.linked_destroy
	if(!isitem(thing))
		fail_plan("(analyze needs an item)")
		return list()
	if(!analyzer)
		fail_plan("(there is no destructive analyzer linked to the R&D console)")
		return list()
	if(!thing.origin_tech)
		fail_plan("([thing.declent_ru(NOMINATIVE)] cannot be analyzed, it has no research value)")
		return list()
	if(is_work_gear(thing) || belongs_to_someone_else(thing))
		fail_plan("([thing.declent_ru(NOMINATIVE)] is not yours to destroy)")
		return list()
	return list(
		list("do" = "analyze", "target" = WEAKREF(analyzer), "item" = WEAKREF(thing)),
		list("do" = "deconstruct", "target" = WEAKREF(console), "analyzer" = WEAKREF(analyzer), "item_uid" = thing.UID()),
	)

/datum/component/llm_npc/scientist/proc/experiment_steps(obj/item/thing)
	var/obj/machinery/r_n_d/experimentor/experimentor = find_experimentor()
	if(!isitem(thing))
		fail_plan("(experiment needs an item)")
		return list()
	if(!experimentor || !experimentor.linked_console)
		fail_plan("(there is no working E.X.P.E.R.I-MENTOR linked to a console here)")
		return list()
	if(!thing.origin_tech)
		fail_plan("([thing.declent_ru(NOMINATIVE)] has no research value to scan)")
		return list()
	if(is_type_in_typecache(thing, experimentor.critical_items_typecache) || is_type_in_typecache(thing, experimentor.banned_typecache))
		fail_plan("(scanning [thing.declent_ru(ACCUSATIVE)] in the E.X.P.E.R.I-MENTOR is far too dangerous, you refuse)")
		return list()
	if(is_work_gear(thing) || belongs_to_someone_else(thing))
		fail_plan("([thing.declent_ru(NOMINATIVE)] is not yours to experiment on)")
		return list()
	return list(list("do" = "experiment", "target" = WEAKREF(experimentor), "item" = WEAKREF(thing)))

/datum/component/llm_npc/scientist/proc/feed_steps(mob/living/simple_animal/slime/slime)
	var/obj/machinery/computer/camera_advanced/xenobio/slime_console = find_slime_console()
	if(!istype(slime) || slime.stat == DEAD)
		fail_plan("(feed needs a living slime)")
		return list()
	if(!slime_console)
		fail_plan("(there is no slime console near you)")
		return list()
	return list(list("do" = "feed", "target" = WEAKREF(slime_console), "slime" = WEAKREF(slime)))

/datum/component/llm_npc/scientist/proc/disk_steps(action, list/raw_step, obj/machinery/computer/rdconsole/console)
	var/obj/item/disk/disk = find_atom(raw_step["item"])
	if(!istype(disk, /obj/item/disk/tech_disk) && !istype(disk, /obj/item/disk/design_disk))
		disk = find_atom(raw_step["target"])
	if(!istype(disk, /obj/item/disk/tech_disk) && !istype(disk, /obj/item/disk/design_disk))
		fail_plan("(that needs a tech disk or a design disk)")
		return list()
	var/list/step = list("do" = action, "target" = WEAKREF(console), "item" = WEAKREF(disk))
	if(action == "load_disk")
		return list(step)
	var/wanted = disk == find_atom(raw_step["target"]) ? raw_step["item"] : raw_step["target"]
	if(istype(disk, /obj/item/disk/tech_disk))
		var/datum/tech/tech = find_tech(wanted, console.files)
		if(!tech)
			fail_plan("(there is no research field called [wanted])")
			return list()
		step["button"] = "copy_tech"
		step["id"] = tech.id
		step["what"] = "[tech.name] [tech.level]"
		return list(step)
	var/datum/design/design = find_design(wanted, console)
	if(!design)
		fail_plan(no_design(wanted))
		return list()
	if(!console.can_copy_design(design))
		fail_plan("(you cannot copy [wanted] onto a design disk)")
		return list()
	step["button"] = "copy_design"
	step["id"] = design.id
	step["what"] = design.build_object_name
	return list(step)

/datum/component/llm_npc/scientist/accept_plan(list/new_plan)
	if(!length(new_plan))
		return
	..()
	prune_orders()

/datum/component/llm_npc/scientist/drop_failed_plan(list/step)
	var/list/order = step["order"]
	if(!order)
		return ..()
	for(var/list/queued in plan.Copy())
		if(queued["order"] == order)
			plan -= list(queued)
	orders -= list(order)

/datum/component/llm_npc/scientist/next_step()
	if(!acting && !current_step)
		prune_orders()
	return ..()

/datum/component/llm_npc/scientist/proc/prune_orders()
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

/datum/component/llm_npc/scientist/proc/wait_again()
	current_step["waits"]++
	if(current_step["waits"] > SCIENTIST_MAX_WAITS)
		return FALSE
	plan.Insert(1, list(current_step))
	return TRUE

/datum/component/llm_npc/scientist/do_step(action, atom/target, obj/item/item)
	var/mob/living/npc = parent
	switch(action)
		if("print")
			if(istype(target, /obj/machinery/autolathe))
				return autolathe_print(target)
			var/obj/machinery/computer/rdconsole/console = target
			var/datum/weakref/machine_ref = current_step["machine"]
			var/obj/machinery/r_n_d/machine = machine_ref.resolve()
			if(!machine || !console.allowed(npc))
				return FALSE
			if(machine.busy)
				return wait_again()
			var/list/before = list()
			for(var/obj/item/thing in machine.loc)
				before += thing.UID()
			for(var/list/step in plan)
				if(step["do"] == "collect" && step["design"] == current_step["design"] && !step["before"])
					step["before"] = before
					break
			npc.face_atom(console)
			return console.start_machine(machine, current_step["design"], current_step["amount"], npc)
		if("collect")
			return collect(target)
		if("deliver")
			return deliver(item)
		if("load")
			var/obj/item/stack/sheets = item
			var/datum/component/material_container/box = material_box(target)
			if(!box || !isstack(sheets) || !hold_in_active_hand(sheets))
				return FALSE
			var/obj/machinery/r_n_d/rnd_machine = target
			if(istype(rnd_machine) && !rnd_machine.is_insertion_ready(npc))
				return FALSE
			var/sheet_type = sheets.type
			var/inserted = box.insert_stack(sheets, current_step["amount"] || sheets.amount)
			if(!inserted)
				return FALSE
			if(istype(rnd_machine))
				rnd_machine.AfterMaterialInsert(sheet_type, box.last_inserted_id, inserted)
			else if(istype(target, /obj/machinery/autolathe))
				var/obj/machinery/autolathe/autolathe = target
				autolathe.AfterMaterialInsert(sheet_type, box.last_inserted_id, inserted)
			npc.face_atom(target)
			current_step["loaded"] = inserted
			return TRUE
		if("analyze")
			if(!hold_in_active_hand(item))
				return FALSE
			npc.ClickOn(target)
			return item.loc == target
		if("deconstruct")
			return deconstruct(target)
		if("experiment")
			return experiment(target, item)
		if("feed")
			return feed(target)
		if("copy_disk", "load_disk")
			return use_disk(target, item)
		if("borrow")
			return borrow(target)
		if("research_run")
			var/obj/machinery/computer/rdconsole/console = target
			if(!console.allowed(npc))
				return FALSE
			research_run = list("goal" = current_step["goal"], "levels" = research_levels(console.files), "rounds" = 0, "tried" = list(), "since" = world.time, "channel" = reply_channel)
			bad_sheets = list()
			log_llm("[npc]: research run started[research_run["goal"] ? ", goal [research_run["goal"]]" : ""]")
			return TRUE
		if("sync")
			var/obj/machinery/computer/rdconsole/console = target
			if(!console.sync || !console.allowed(npc))
				return FALSE
			npc.face_atom(console)
			console.griefProtection()
			console.sync_research()
			return TRUE
	return ..()

/datum/component/llm_npc/scientist/proc/autolathe_print(obj/machinery/autolathe/autolathe)
	var/mob/living/npc = parent
	if(autolathe.busy)
		return wait_again()
	var/datum/design/design = autolathe.files.known_designs[current_step["design"]]
	var/amount = current_step["amount"] || 1
	if(!design || (autolathe.stat & (NOPOWER|BROKEN)) || autolathe.disabled || !npc.Adjacent(autolathe) || !autolathe.can_build(design, amount))
		return FALSE
	var/list/before = list()
	for(var/obj/item/thing in autolathe.loc)
		before += thing.UID()
	for(var/list/step in plan)
		if(step["do"] == "collect" && step["design"] == current_step["design"] && !step["before"])
			step["before"] = before
			break
	autolathe.BuildTurf = autolathe.loc
	for(var/i in 1 to amount)
		autolathe.add_to_queue(design, 1, design.build_object_name)
	npc.face_atom(autolathe)
	INVOKE_ASYNC(src, PROC_REF(run_autolathe), autolathe)
	return TRUE

/datum/component/llm_npc/scientist/proc/run_autolathe(obj/machinery/autolathe/autolathe)
	if(autolathe.busy)
		return
	autolathe.busy = TRUE
	autolathe.process_queue()
	autolathe.busy = FALSE

/datum/component/llm_npc/scientist/proc/borrow(obj/machinery/r_n_d/donor)
	var/mob/living/npc = parent
	var/datum/weakref/into_ref = current_step["into"]
	var/obj/machinery/machine = into_ref?.resolve()
	var/material_id = current_step["material"]
	var/datum/material/material = donor?.materials?.materials[material_id]
	if(!machine || !material || !npc.Adjacent(donor) || !free_active_hand())
		return FALSE
	var/turf/spot = get_turf(npc)
	var/taken = donor.materials.retrieve_sheets(current_step["amount"], material_id, spot)
	var/obj/item/stack/sheets = taken && (locate(material.sheet_type) in spot)
	if(!sheets)
		return FALSE
	current_step["taken"] = taken
	plan.Insert(1, list(list("do" = "load", "target" = WEAKREF(machine), "item" = WEAKREF(sheets), "work" = TRUE)))
	return TRUE

/datum/component/llm_npc/scientist/proc/borrow_steps(obj/machinery/computer/rdconsole/console, datum/design/design, prints)
	var/obj/machinery/r_n_d/machine = design_machine(console, design)
	var/obj/machinery/r_n_d/donor = machine == console.linked_lathe ? console.linked_imprinter : console.linked_lathe
	if(!machine?.materials || !donor?.materials)
		return
	for(var/material_id in design.materials)
		var/cost = design.materials[material_id] * machine.efficiency_coeff
		if(cost <= 0 || machine.materials.amount(material_id) >= cost * prints || !machine.materials.materials[material_id])
			continue
		var/spare = round(donor.materials.amount(material_id) / MINERAL_MATERIAL_AMOUNT / 2)
		if(spare < 1 || !machine.materials.has_space(spare * MINERAL_MATERIAL_AMOUNT))
			continue
		log_llm("[parent]: moving [spare] sheets of [CallMaterialName(material_id)] from [donor] to [machine]")
		return list(list("do" = "borrow", "target" = WEAKREF(donor), "into" = WEAKREF(machine), "material" = material_id, "amount" = spare, "work" = TRUE))

/datum/component/llm_npc/scientist/proc/prints_left(obj/machinery/r_n_d/machine, datum/design/design)
	. = INFINITY
	for(var/material_id in design.materials)
		var/cost = design.materials[material_id] * machine.efficiency_coeff
		if(cost > 0)
			. = min(., round(machine.materials.amount(material_id) / cost))
	for(var/reagent in design.reagents_list)
		var/cost = design.reagents_list[reagent] * machine.efficiency_coeff
		if(cost > 0)
			. = min(., round(machine.reagents.get_reagent_amount(reagent) / cost))
	if(. == INFINITY)
		. = SCIENTIST_RESERVE_PRINTS

/datum/component/llm_npc/scientist/proc/planned(action)
	if(current_step?["do"] == action)
		return TRUE
	for(var/list/step in plan)
		if(step["do"] == action)
			return TRUE
	return FALSE

/datum/component/llm_npc/scientist/proc/collect(obj/machinery/r_n_d/machine)
	if(machine.busy)
		return wait_again()
	var/list/before = current_step["before"] || list()
	var/list/made = list()
	for(var/obj/item/thing in machine.loc)
		if(!(thing.UID() in before))
			made += thing
	if(!length(made))
		return FALSE
	var/obj/item/first = made[1]
	var/list/order = current_step["order"]
	var/list/steps = list()
	if(current_step["analyze"])
		steps = analyze_steps(first)
		for(var/list/step as anything in steps)
			step["work"] = TRUE
	else if(order)
		for(var/obj/item/thing as anything in made)
			steps += list(list("do" = "deliver", "item" = WEAKREF(thing), "order" = order))
	else
		steps += list(list("do" = "take", "target" = WEAKREF(first)))
	plan.Insert(1, steps)
	var/locked = current_step["locked"] ? ", locked in a lockbox only security can open" : ""
	remember("(you printed [length(made) > 1 ? "[length(made)] x " : ""][first.declent_ru(ACCUSATIVE)][locked])", own = TRUE)
	return TRUE

/datum/component/llm_npc/scientist/proc/deliver(obj/item/thing)
	var/mob/living/npc = parent
	var/list/order = current_step["order"]
	if(!thing || !npc.is_in_hands(thing))
		return FALSE
	var/datum/weakref/customer_ref = order?["customer"]
	var/mob/living/customer = customer_ref?.resolve()
	if(customer && customer.stat != DEAD && (!home_area || get_area(customer) == home_area) && (customer in view(SCIENTIST_LAB_RANGE, npc)))
		plan.Insert(1, list(list("do" = "give", "target" = customer_ref, "item" = WEAKREF(thing), "order" = order)))
		return TRUE
	var/obj/structure/table/desk = nearest_desk()
	var/who = order?["who"] || "the customer"
	if(!desk)
		remember("([thing.declent_ru(NOMINATIVE)] for [who] is ready, but they are not here and there is no front desk; you keep it in your hands)", own = TRUE)
		follow_up()
		return TRUE
	if(get_dist(npc, desk) > 1)
		var/turf/spot = desk_spot(desk)
		if(!spot || ++current_step["walks"] > SCIENTIST_DESK_WALKS)
			return FALSE
		plan.Insert(1, list(list("do" = "go", "target" = WEAKREF(spot), "place" = SCIENTIST_DESK, "order" = order, "quiet" = TRUE), current_step))
		return TRUE
	var/obj/machinery/door/window/window = open_desk_window(desk)
	if(!place_on_table(thing, desk, get_dir(npc, desk)))
		return FALSE
	npc.visible_message(span_notice("[npc] клад[PLUR_ET_UT(npc)] [thing.declent_ru(ACCUSATIVE)] на стойку."))
	if(window)
		addtimer(CALLBACK(src, PROC_REF(close_desk_window), window), SCIENTIST_WINDOW_OPEN_TIME)
	var/waiting = customer && get_dist(customer, desk) <= 1 && (customer in view(SCIENTIST_LAB_RANGE, npc))
	remember("(you left [thing.declent_ru(ACCUSATIVE)] on the front desk for [who][waiting ? ", they stand at the desk" : ""][order?["channel"] ? ", who ordered it over the radio [order["channel"]]" : ""]: tell them it is there)", own = TRUE)
	follow_up()
	return TRUE

/datum/component/llm_npc/scientist/proc/desk_spot(obj/structure/table/desk)
	var/mob/living/npc = parent
	var/list/desk_turfs = get_places()[SCIENTIST_DESK]
	var/turf/best
	for(var/direction in GLOB.cardinal)
		var/turf/side = get_step(desk, direction)
		if(desk_turfs?[side] && (!best || get_dist(npc, side) < get_dist(npc, best)))
			best = side
	return best

/datum/component/llm_npc/scientist/proc/open_desk_window(obj/structure/table/desk)
	var/mob/living/npc = parent
	var/facing = get_dir(desk, npc)
	for(var/obj/machinery/door/window/window in desk.loc)
		if(!window.density || window.dir != facing || !window.allowed(npc))
			continue
		npc.face_atom(window)
		INVOKE_ASYNC(window, TYPE_PROC_REF(/obj/machinery/door, try_to_activate_door), npc)
		return window

/datum/component/llm_npc/scientist/proc/close_desk_window(obj/machinery/door/window/window)
	var/mob/living/npc = parent
	if(QDELETED(window) || QDELETED(npc) || window.density || get_dist(npc, window) > 1)
		return
	INVOKE_ASYNC(window, TYPE_PROC_REF(/obj/machinery/door, try_to_activate_door), npc)

/datum/component/llm_npc/scientist/proc/deconstruct(obj/machinery/computer/rdconsole/console)
	var/mob/living/npc = parent
	var/datum/weakref/analyzer_ref = current_step["analyzer"]
	var/obj/machinery/r_n_d/destructive_analyzer/analyzer = analyzer_ref.resolve()
	if(!analyzer)
		return FALSE
	if(!current_step["started"])
		var/obj/item/thing = locateUID(current_step["item_uid"])
		if(QDELETED(thing) || thing.loc != analyzer || !console.allowed(npc))
			return FALSE
		if(analyzer.busy)
			return wait_again()
		current_step["levels"] = research_levels(console.files)
		current_step["name"] = thing.declent_ru(ACCUSATIVE)
		current_step["started"] = TRUE
		npc.face_atom(console)
		analyzer.processing_queue = list(thing)
		console.begin_destroyer_step(npc, analyzer)
		return wait_again()
	if(analyzer.busy)
		return wait_again()
	console.files.RefreshResearch()
	var/list/raised = raised_since(current_step["levels"], console.files)
	remember("(you analyzed [current_step["name"]]: [length(raised) ? "raised [raised.Join(", ")]" : "no research levels rose"])", own = TRUE)
	research_raised(console, raised)
	return TRUE

/datum/component/llm_npc/scientist/proc/experiment(obj/machinery/r_n_d/experimentor/experimentor, obj/item/thing)
	var/mob/living/npc = parent
	if(!experimentor.linked_console)
		return FALSE
	if(!COOLDOWN_FINISHED(experimentor, run_experiment))
		return wait_again()
	if(experimentor.loaded_item != thing)
		if(experimentor.loaded_item || !hold_in_active_hand(thing))
			return FALSE
		npc.ClickOn(experimentor)
		if(experimentor.loaded_item != thing)
			return FALSE
	var/type_key = "[thing.type]"
	var/scan = good_scans[type_key]
	if(!scan)
		var/list/options = experimentor.get_available_reactions() - tried_scans[type_key]
		if(!length(options))
			options = experimentor.get_available_reactions()
			tried_scans[type_key] = list()
		scan = pick(options)
	var/datum/research/files = experimentor.linked_console.files
	var/list/levels = research_levels(files)
	var/thing_name = thing.declent_ru(ACCUSATIVE)
	var/right = isrelic(thing) || experimentor.item_reactions[thing.type] == scan
	var/datum/experimentor_result_handler/handler = experimentor.experimentor_result_handlers[scan]
	npc.face_atom(experimentor)
	experimentor.try_perform_experiment(scan)
	if(right)
		good_scans[type_key] = scan
	else
		LAZYADD(tried_scans[type_key], scan)
	var/list/raised = raised_since(levels, files)
	remember("(you ran a [handler?.name || scan] scan on [thing_name]: [right ? "the right scan" : "a wrong scan, it failed"][length(raised) ? ", raised [raised.Join(", ")]" : ""])", own = TRUE)
	if(experimentor.loaded_item)
		var/obj/item/scanned = experimentor.loaded_item
		experimentor.item_eject()
		if(!QDELETED(scanned) && isturf(scanned.loc))
			plan.Insert(1, list(list("do" = "take", "target" = WEAKREF(scanned))))
	research_raised(experimentor.linked_console, raised)
	return TRUE

/datum/component/llm_npc/scientist/proc/feed(obj/machinery/computer/camera_advanced/xenobio/slime_console)
	var/mob/living/npc = parent
	var/datum/weakref/slime_ref = current_step["slime"]
	var/mob/living/simple_animal/slime/slime = slime_ref?.resolve()
	if(!slime || slime.stat == DEAD)
		return FALSE
	var/turf/spot = get_turf(slime)
	var/area/spot_area = get_area(spot)
	if(!spot_area?.xenobiology_compatible || !(slime in view(SCIENTIST_LAB_RANGE, npc)))
		remember("(the slime console cannot reach [slime.name])")
		return FALSE
	if(slime_console.monkeys < 1)
		remember("(the slime console has no monkeys left; load monkey cubes into it)")
		return FALSE
	if(LAZYLEN(SSmobs.cubemonkeys) >= CONFIG_GET(number/cubemonkey_cap))
		remember("(there are too many monkeys on the station already)")
		return FALSE
	npc.face_atom(slime_console)
	var/mob/living/carbon/human/lesser/monkey/food = new(spot)
	food.LAssailant = WEAKREF(npc)
	SSmobs.cubemonkeys += food
	slime_console.monkeys = round(slime_console.monkeys - 1, 0.1)
	remember("(you dropped a monkey to [slime.name], [round(slime_console.monkeys)] left)", own = TRUE)
	return TRUE

/datum/component/llm_npc/scientist/proc/use_disk(obj/machinery/computer/rdconsole/console, obj/item/disk/disk)
	var/mob/living/npc = parent
	if(!console.allowed(npc) || !hold_in_active_hand(disk))
		return FALSE
	if(console.t_disk || console.d_disk)
		remember("(the disk slot of [console.declent_ru(GENITIVE)] is taken)")
		return FALSE
	var/old_intent = npc.a_intent
	npc.a_intent = INTENT_HELP
	npc.ClickOn(console)
	npc.a_intent = old_intent
	if(console.t_disk != disk && console.d_disk != disk)
		return FALSE
	var/tech_disk = console.t_disk == disk
	npc.face_atom(console)
	if(current_step["do"] == "copy_disk")
		press(console, current_step["button"], list("id" = current_step["id"]))
		remember("(you wrote [current_step["what"]] onto [disk.declent_ru(ACCUSATIVE)])", own = TRUE)
	else
		var/list/levels = research_levels(console.files)
		var/designs = length(console.files.known_designs)
		console.griefProtection()
		console.update_from_disk()
		var/list/raised = raised_since(levels, console.files)
		var/new_designs = length(console.files.known_designs) - designs
		remember("(you uploaded [disk.declent_ru(ACCUSATIVE)] into the console: [length(raised) ? "raised [raised.Join(", ")]" : (new_designs > 0 ? "[new_designs] new designs" : "nothing new")])", own = TRUE)
		research_raised(console, raised)
	press(console, tech_disk ? "eject_tech" : "eject_design", list())
	if(!npc.is_in_hands(disk) && isturf(disk.loc))
		npc.put_in_hands(disk)
	return TRUE

/datum/component/llm_npc/scientist/proc/research_raised(obj/machinery/computer/rdconsole/console, list/raised)
	if(!length(raised) || !console)
		return
	if(console.sync)
		var/queued = FALSE
		for(var/list/step in plan)
			if(step["do"] == "sync")
				queued = TRUE
				break
		if(!queued)
			plan.Insert(1, list(list("do" = "sync", "target" = WEAKREF(console))))
	log_llm("[parent]: research rose: [raised.Join(", ")]")
	if(!COOLDOWN_FINISHED(src, announce_cooldown) || !(SCI_FREQ_NAME in headset_channels()))
		return
	COOLDOWN_START(src, announce_cooldown, SCIENTIST_ANNOUNCE_COOLDOWN)
	cue = "(Research rose: [raised.Join(", ")]. Tell the science department about it in one short line over the radio channel [SCI_FREQ_NAME], and mention what it lets you print, if you know.)"
	poke()

/datum/component/llm_npc/scientist/process(seconds_per_tick)
	if(research_run)
		run_research()
	else
		research_initiative()
	return ..()

/datum/component/llm_npc/scientist/stop_everything()
	if(research_run)
		if(QDELETED(src))
			research_run = null
		else
			finish_research_run("was stopped")
	return ..()

/datum/component/llm_npc/scientist/proc/run_research()
	var/mob/living/npc = parent
	if(!can_act() || acting || current_step || length(plan) || walk_loop)
		return
	var/obj/machinery/computer/rdconsole/console = find_console()
	if(!console?.linked_destroy || !console.allowed(npc))
		finish_research_run("stopped: there is no working R&D console with a destructive analyzer at hand")
		return
	if(world.time - research_run["since"] > SCIENTIST_RUN_TIME || research_run["rounds"] >= SCIENTIST_RUN_ROUNDS)
		finish_research_run("ended: it took long enough for now")
		return
	if(load_found_sheets(console))
		return
	var/goal = research_run["goal"]
	var/datum/research/files = console.files
	var/datum/design/starved
	var/busy = FALSE
	var/list/tried = research_run["tried"]
	for(var/datum/design/design as anything in research_candidates(console))
		if(tried[design.id] >= 3 || (goal && !below_goal(research_gain(design.build_path, files), files, goal)))
			continue
		var/obj/machinery/r_n_d/machine = design_machine(console, design)
		if(machine.busy)
			busy = TRUE
			continue
		if(console.get_max_build_amount(machine, design) < 1)
			starved = starved || design
			continue
		var/list/steps = print_steps(list(), console, design)
		if(!length(steps))
			finish_research_run("stopped: printing [design.build_object_name] failed")
			return
		research_run["rounds"]++
		tried[design.id]++
		log_llm("[npc]: research run: printing [design.build_object_name] to analyze")
		report_failures = TRUE
		accept_plan(steps)
		return
	if(busy)
		return
	if(starved)
		if(research_run["borrowed"] < SCIENTIST_MAX_BORROWS)
			var/list/borrow = borrow_steps(console, starved, 1)
			if(length(borrow))
				research_run["borrowed"]++
				accept_plan(borrow)
				return
		var/obj/machinery/r_n_d/machine = design_machine(console, starved)
		finish_research_run("stopped: not enough materials, [machine.declent_ru(NOMINATIVE)] needs [describe_cost(starved, machine)] for [starved.build_object_name] and holds [describe_materials(machine)]; ask for sheets")
		return
	finish_research_run(goal ? "finished: nothing printable raises the levels below [goal] any more" : "finished: nothing printable raises research any more, the rest needs items from other departments")

/datum/component/llm_npc/scientist/proc/below_goal(list/gain, datum/research/files, goal)
	for(var/tech_id in gain)
		var/datum/tech/tech = files.known_tech[tech_id]
		if(tech && tech.level < goal)
			return TRUE
	return FALSE

/datum/component/llm_npc/scientist/proc/load_found_sheets(obj/machinery/computer/rdconsole/console)
	var/mob/living/npc = parent
	var/list/found = list()
	for(var/obj/item/stack/sheet/sheets in list(npc.l_hand, npc.r_hand))
		found += sheets
	var/list/nearby = list()
	for(var/obj/item/stack/sheet/sheets in range(SCIENTIST_LAB_RANGE, console))
		if(isturf(sheets.loc))
			nearby += sheets
	for(var/obj/structure/closet/closet in range(SCIENTIST_LAB_RANGE, console))
		if(closet.opened || closet.locked || closet.welded)
			continue
		for(var/obj/item/stack/sheet/sheets in closet)
			nearby += sheets
	for(var/obj/item/stack/sheet/sheets as anything in nearby)
		if(!home_area || get_area(sheets) == home_area)
			found += sheets
	for(var/obj/item/stack/sheet/sheets as anything in found)
		var/uid = sheets.UID()
		if(bad_sheets[uid] == "done")
			continue
		var/obj/machinery/r_n_d/target_machine
		var/accepted = 0
		var/least
		for(var/obj/machinery/r_n_d/machine in list(console.linked_lathe, console.linked_imprinter))
			var/datum/component/material_container/materials = machine.materials
			if(!materials?.get_item_material_amount(sheets) || !materials.has_space(MINERAL_MATERIAL_AMOUNT) || !uses_sheets(machine, sheets, console.files))
				continue
			accepted++
			var/stored = 0
			for(var/material_id in sheets.materials)
				stored += materials.amount(material_id)
			if(isnull(least) || stored < least)
				least = stored
				target_machine = machine
		if(!target_machine)
			bad_sheets[uid] = "done"
			continue
		var/amount = !bad_sheets[uid] && accepted > 1 && sheets.amount > 1 ? round(sheets.amount / 2, 1) : null
		bad_sheets[uid] = amount ? "split" : "done"
		log_llm("[npc]: loading [sheets] ([sheets.amount]) into [target_machine]")
		accept_plan(list(list("do" = "load", "target" = WEAKREF(target_machine), "item" = WEAKREF(sheets), "amount" = amount, "work" = TRUE)))
		return TRUE
	return FALSE

/datum/component/llm_npc/scientist/proc/finish_research_run(outcome)
	var/list/run = research_run
	research_run = null
	bad_sheets = list()
	var/obj/machinery/computer/rdconsole/console = find_console()
	var/list/raised = console ? raised_since(run["levels"], console.files) : list()
	if(length(raised) && console?.sync)
		plan += list(list("do" = "sync", "target" = WEAKREF(console)))
		if(!acting && !current_step && !walk_loop)
			next_step()
	log_llm("[parent]: research run [outcome]; raised: [length(raised) ? raised.Join(", ") : "nothing"]")
	remember("(your research run [outcome]; [run["rounds"]] items analyzed[length(raised) ? ", raised [raised.Join(", ")]" : ", no levels rose"]; tell the one who asked how it went[run["channel"] ? " over the radio [run["channel"]]" : ""])", own = TRUE)
	poke()

/datum/component/llm_npc/scientist/proc/research_initiative()
	var/mob/living/npc = parent
	if(!can_act() || acting || current_step || length(plan) || walk_loop || leader_ref || waiting_reply)
		return
	if(!COOLDOWN_FINISHED(src, research_cooldown) || world.time - last_activity < SCIENTIST_IDLE_AFTER)
		return
	if(home_area && get_area(npc) != home_area)
		return
	var/obj/machinery/computer/rdconsole/console = find_console()
	if(restock_autolathe(console))
		return
	if(!console?.linked_destroy || !console.allowed(npc))
		return
	if(load_found_sheets(console))
		report_failures = FALSE
		return
	COOLDOWN_START(src, research_cooldown, SCIENTIST_RESEARCH_COOLDOWN)
	bad_sheets = list()
	var/list/candidates = research_candidates(console)
	var/datum/design/starved
	for(var/datum/design/design as anything in candidates)
		var/obj/machinery/r_n_d/machine = design_machine(console, design)
		if(machine.busy)
			continue
		if(prints_left(machine, design) < SCIENTIST_RESERVE_PRINTS)
			starved = starved || design
			continue
		var/list/steps = print_steps(list(), console, design)
		if(!length(steps))
			return
		log_llm("[npc]: researching on my own: printing [design.build_object_name] to analyze")
		report_failures = FALSE
		accept_plan(steps)
		return
	if(!starved)
		return
	var/list/borrow = COOLDOWN_FINISHED(src, borrow_cooldown) && borrow_steps(console, starved, SCIENTIST_RESERVE_PRINTS)
	if(length(borrow))
		COOLDOWN_START(src, borrow_cooldown, SCIENTIST_BORROW_COOLDOWN)
		report_failures = FALSE
		accept_plan(borrow)
		return
	if(!COOLDOWN_FINISHED(src, materials_cooldown) || !length(headset_channels()))
		return
	COOLDOWN_START(src, materials_cooldown, SCIENTIST_MATERIALS_COOLDOWN)
	var/obj/machinery/r_n_d/machine = design_machine(console, starved)
	cue = "(Research is stuck: [machine.declent_ru(NOMINATIVE)] lacks materials for [starved.build_object_name], it needs [describe_cost(starved, machine)] each and holds [describe_materials(machine)]. You may ask cargo or the miners for sheets over the radio, in one short line.)"
	unanswered = TRUE
	think()

/datum/component/llm_npc/scientist/describe_done(action, atom/target, obj/item/item)
	switch(action)
		if("load")
			return "loaded [current_step["loaded"]] sheets into [target?.declent_ru(ACCUSATIVE)]"
		if("borrow")
			return "took [current_step["taken"]] sheets out of [target?.declent_ru(GENITIVE)] to load them elsewhere"
		if("research_run")
			return "started the research run"
		if("sync")
			return "synced research with the servers"
	return ..()

#undef SCIENTIST_LAB_RANGE
#undef SCIENTIST_LISTED_DESIGNS
#undef SCIENTIST_LISTED_ITEMS
#undef SCIENTIST_LISTED_LOOKUPS
#undef SCIENTIST_LISTED_SLIMES
#undef SCIENTIST_MAX_WAITS
#undef SCIENTIST_MAX_PRINT
#undef SCIENTIST_PERSON_LIMIT
#undef SCIENTIST_PERSON_WINDOW
#undef SCIENTIST_IDLE_AFTER
#undef SCIENTIST_RESEARCH_COOLDOWN
#undef SCIENTIST_ANNOUNCE_COOLDOWN
#undef SCIENTIST_MATERIALS_COOLDOWN
#undef SCIENTIST_LOOKUP_TIME
#undef SCIENTIST_RESERVE_PRINTS
#undef SCIENTIST_LAB
#undef SCIENTIST_DESK
#undef SCIENTIST_RUN_TIME
#undef SCIENTIST_RUN_ROUNDS
#undef SCIENTIST_MAX_BORROWS
#undef SCIENTIST_BORROW_COOLDOWN
#undef SCIENTIST_MATCH_EXACT
#undef SCIENTIST_MATCH_START
#undef SCIENTIST_MATCH_PART
#undef SCIENTIST_MATCH_WORDS
#undef SCIENTIST_MATCH_SCALE
#undef SCIENTIST_LISTED_CHOICES
#undef SCIENTIST_DESIGN_REFS
#undef SCIENTIST_DESK_WALKS
#undef SCIENTIST_WINDOW_OPEN_TIME
#undef SCIENTIST_AUTOLATHE_LOW
#undef SCIENTIST_AUTOLATHE_FILL
#undef SCIENTIST_LATHE_RESERVE
#undef SCIENTIST_AUTOLATHE_COOLDOWN
#undef SCIENTIST_ASKED_RESERVE
