#define SCIENTIST_LAB_RANGE 7
#define SCIENTIST_LISTED_DESIGNS 8
#define SCIENTIST_LISTED_ITEMS 5
#define SCIENTIST_MAX_WAITS 90
#define SCIENTIST_MAX_PRINT 10

/datum/component/llm_npc/scientist
	var/list/known_designs = list()

/datum/component/llm_npc/scientist/Initialize(persona)
	return ..(persona, get_area(parent))

/datum/component/llm_npc/scientist/role_instructions()
	return {"

You are a scientist of the research lab: you run the R&D console, the protolathe, the circuit imprinter and the destructive analyzer. Help the crew with what they ask from science, and when you are free, push research forward: print items that raise research levels, analyze them, then sync.
print target=design id or name item=person amount=number: print the design on the protolathe or the circuit imprinter (the right machine is picked for you), wait for it and take it; with item set, hand it to that person. Every known design can be printed by its Russian name, not only the listed ones.
load target=protolathe or imprinter item=sheets amount=number: load material sheets into the machine; without amount the whole stack goes in.
analyze target=item: put the item into the destructive analyzer and deconstruct it at the console to raise research levels. The item is destroyed: never analyze other people's things without their consent.
sync: sync research with the servers, so the whole station gets it.
A research level rises when you analyze an item whose level in that field is equal to or higher than yours."}

/datum/component/llm_npc/scientist/role_names()
	return list("учен", "учён")

/datum/component/llm_npc/scientist/proc/find_console()
	var/mob/living/npc = parent
	var/obj/machinery/computer/rdconsole/best
	for(var/obj/machinery/computer/rdconsole/console in range(SCIENTIST_LAB_RANGE, work_origin()))
		if(!console.is_operational() || !(console.linked_lathe || console.linked_imprinter || console.linked_destroy))
			continue
		if(!best || get_dist(npc, console) < get_dist(npc, best))
			best = console
	return best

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

/datum/component/llm_npc/scientist/proc/describe_materials(obj/machinery/r_n_d/machine)
	var/list/parts = list()
	for(var/material_id in machine.materials.materials)
		var/amount = machine.materials.amount(material_id)
		if(amount)
			parts += "[CallMaterialName(material_id)] [round(amount / MINERAL_MATERIAL_AMOUNT, 0.1)]"
	return length(parts) ? "[parts.Join(", ")] sheets" : "no materials"

/datum/component/llm_npc/scientist/proc/design_machine(obj/machinery/computer/rdconsole/console, datum/design/design)
	if((design.build_type & PROTOLATHE) && console.linked_lathe)
		return console.linked_lathe
	if((design.build_type & IMPRINTER) && console.linked_imprinter)
		return console.linked_imprinter

/datum/component/llm_npc/scientist/describe_role(list/situation)
	known_designs = list()
	var/obj/machinery/computer/rdconsole/console = find_console()
	if(!console)
		situation += "There is no working R&D console with linked machines at your lab, you cannot do research now."
		return
	var/datum/research/files = console.files
	var/list/levels = list()
	for(var/tech_id in files.known_tech)
		var/datum/tech/tech = files.known_tech[tech_id]
		levels += "[tech.name] [tech.level]"
	situation += "Research levels on [id_of(console) || list_atom(console, "o")]: [levels.Join(", ")]."
	for(var/obj/machinery/r_n_d/machine in list(console.linked_lathe, console.linked_imprinter))
		situation += "[id_of(machine) || list_atom(machine, "o")][machine.busy ? " (working)" : ""] holds [describe_materials(machine)]."
	var/obj/machinery/r_n_d/destructive_analyzer/analyzer = console.linked_destroy
	if(analyzer)
		situation += "[id_of(analyzer) || list_atom(analyzer, "o")][analyzer.busy ? " (working)" : ""]: [analyzer.loaded_item ? "holds [analyzer.loaded_item.declent_ru(ACCUSATIVE)]" : "empty"]."

	var/list/candidates = list()
	for(var/design_id in files.known_designs)
		var/datum/design/design = files.known_designs[design_id]
		if(length(design.make_reagents) || !design_machine(console, design))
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
	var/list/lines = list()
	for(var/datum/design/design as anything in candidates)
		var/obj/machinery/r_n_d/machine = design_machine(console, design)
		var/id = "b[length(known_designs) + 1]"
		known_designs[id] = design
		var/list/costs = list()
		for(var/material_id in design.materials)
			costs += "[CallMaterialName(material_id)] [round(design.materials[material_id] * machine.efficiency_coeff / MINERAL_MATERIAL_AMOUNT, 0.01)]"
		var/affordable = console.get_max_build_amount(machine, design) >= 1
		lines += "[id] [design.build_object_name] ([describe_gain(research_gain(design.build_path, files), files)]; [machine.declent_ru(NOMINATIVE)]; [costs.Join(", ")] sheets[affordable ? "" : ", not enough materials"])"
		if(length(lines) >= SCIENTIST_LISTED_DESIGNS)
			break
	situation += "Designs that raise research when printed and analyzed: [length(lines) ? lines.Join("; ") : "none, research needs items from other departments now"]."

	lines = list()
	for(var/id in known_atoms)
		if(copytext(id, 1, 2) != "i")
			continue
		var/datum/weakref/thing_ref = known_atoms[id]
		var/obj/item/thing = thing_ref.resolve()
		if(!thing)
			continue
		var/list/gain = research_gain(thing.type, files)
		if(length(gain))
			lines += "[id] ([describe_gain(gain, files)])"
		if(length(lines) >= SCIENTIST_LISTED_ITEMS)
			break
	if(length(lines))
		situation += "Items here that would raise research: [lines.Join(", ")]."

/datum/component/llm_npc/scientist/proc/find_design(text, obj/machinery/computer/rdconsole/console)
	if(!istext(text) || !text)
		return
	var/datum/design/design = known_designs[short_id(text)]
	if(design)
		return design
	text = lowertext(trim(text))
	var/datum/design/best
	for(var/design_id in console.files.known_designs)
		var/datum/design/candidate = console.files.known_designs[design_id]
		if(!design_machine(console, candidate) || length(candidate.make_reagents))
			continue
		var/candidate_name = lowertext(candidate.build_object_name)
		if(candidate_name == text || lowertext(candidate.name) == text)
			return candidate
		if(!findtext(candidate_name, text) && !findtext(lowertext(candidate.name), text))
			continue
		if(!best || length_char(candidate.build_object_name) < length_char(best.build_object_name))
			best = candidate
	return best

/datum/component/llm_npc/scientist/make_steps(list/raw_step)
	var/action = raw_step["do"]
	if(action in list("put", "use"))
		var/atom/machine = find_atom(raw_step["target"])
		var/obj/item/item = find_atom(raw_step["item"])
		if(istype(machine, /obj/machinery/r_n_d/destructive_analyzer) && isitem(item))
			return analyze_steps(item)
		if(istype(machine, /obj/machinery/r_n_d) && isstack(item))
			action = "load"
	if(!(action in list("print", "load", "analyze", "sync")))
		return ..()
	var/obj/machinery/computer/rdconsole/console = find_console()
	if(!console)
		fail_plan("(there is no working R&D console at your lab)")
		return list()
	switch(action)
		if("print")
			return print_steps(raw_step, console)
		if("load")
			var/obj/machinery/r_n_d/machine = find_atom(raw_step["target"])
			var/obj/item/stack/sheets = find_atom(raw_step["item"])
			if(!isstack(sheets))
				fail_plan("(you can load only material sheets)")
				return list()
			if(!istype(machine) || istype(machine, /obj/machinery/r_n_d/destructive_analyzer))
				machine = console.linked_lathe || console.linked_imprinter
			if(!machine)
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

/datum/component/llm_npc/scientist/proc/print_steps(list/raw_step, obj/machinery/computer/rdconsole/console)
	var/datum/design/design = find_design(raw_step["target"], console)
	var/mob/living/customer = find_atom(raw_step["item"])
	if(!design)
		design = find_design(raw_step["item"], console)
		customer = find_atom(raw_step["target"])
	if(!design)
		fail_plan("(there is no design called [raw_step["target"]] in your R&D database)")
		return list()
	if(!isliving(customer) || customer == parent)
		customer = null
	var/obj/machinery/r_n_d/machine = design_machine(console, design)
	if(!machine)
		fail_plan("(no linked machine can print [design.build_object_name])")
		return list()
	if(console.get_max_build_amount(machine, design) < 1)
		fail_plan("(not enough materials in [machine.declent_ru(PREPOSITIONAL)] to print [design.build_object_name])")
		return list()
	var/amount = clamp(round(text2num("[raw_step["amount"]]")) || 1, 1, SCIENTIST_MAX_PRINT)
	return list(
		list("do" = "print", "target" = WEAKREF(console), "machine" = WEAKREF(machine), "design" = design.id, "amount" = amount),
		list("do" = "collect", "target" = WEAKREF(machine), "design" = design.id, "customer" = WEAKREF(customer)),
	)

/datum/component/llm_npc/scientist/proc/analyze_steps(obj/item/thing)
	var/obj/machinery/computer/rdconsole/console = find_console()
	var/obj/machinery/r_n_d/destructive_analyzer/analyzer = console?.linked_destroy
	if(!analyzer)
		fail_plan("(there is no destructive analyzer linked to the R&D console)")
		return list()
	if(!thing.origin_tech)
		fail_plan("([thing.declent_ru(NOMINATIVE)] cannot be analyzed, it has no research value)")
		return list()
	return list(
		list("do" = "analyze", "target" = WEAKREF(analyzer), "item" = WEAKREF(thing)),
		list("do" = "deconstruct", "target" = WEAKREF(console), "analyzer" = WEAKREF(analyzer), "item_uid" = thing.UID()),
	)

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
			var/obj/machinery/r_n_d/machine = target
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
			var/list/steps = list(list("do" = "take", "target" = WEAKREF(first)))
			var/datum/weakref/customer_ref = current_step["customer"]
			if(customer_ref?.resolve())
				steps += list(list("do" = "give", "target" = customer_ref, "item" = WEAKREF(first)))
			plan.Insert(1, steps)
			remember("(you printed [length(made) > 1 ? "[length(made)] x " : ""][first.declent_ru(ACCUSATIVE)], it is at [machine.declent_ru(NOMINATIVE)])", own = TRUE)
			return TRUE
		if("load")
			var/obj/machinery/r_n_d/machine = target
			var/obj/item/stack/sheets = item
			if(!istype(machine) || !isstack(sheets) || !hold_in_active_hand(sheets) || !machine.is_insertion_ready(npc))
				return FALSE
			var/sheet_type = sheets.type
			var/inserted = machine.materials.insert_stack(sheets, current_step["amount"] || sheets.amount)
			if(!inserted)
				return FALSE
			machine.AfterMaterialInsert(sheet_type, machine.materials.last_inserted_id, inserted)
			current_step["loaded"] = inserted
			return TRUE
		if("analyze")
			if(!hold_in_active_hand(item))
				return FALSE
			npc.ClickOn(target)
			return item.loc == target
		if("deconstruct")
			return deconstruct(target)
		if("sync")
			var/obj/machinery/computer/rdconsole/console = target
			if(!console.sync || !console.allowed(npc))
				return FALSE
			npc.face_atom(console)
			console.griefProtection()
			console.sync_research()
			return TRUE
	return ..()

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
		var/list/levels = list()
		for(var/tech_id in console.files.known_tech)
			var/datum/tech/tech = console.files.known_tech[tech_id]
			levels[tech_id] = tech.level
		current_step["levels"] = levels
		current_step["name"] = thing.declent_ru(ACCUSATIVE)
		current_step["started"] = TRUE
		npc.face_atom(console)
		analyzer.processing_queue = list(thing)
		console.begin_destroyer_step(npc, analyzer)
		return wait_again()
	if(analyzer.busy)
		return wait_again()
	console.files.RefreshResearch()
	var/list/levels = current_step["levels"]
	var/list/raised = list()
	for(var/tech_id in console.files.known_tech)
		var/datum/tech/tech = console.files.known_tech[tech_id]
		if(tech.level > levels[tech_id])
			raised += "[tech.name] [levels[tech_id]]→[tech.level]"
	remember("(you analyzed [current_step["name"]]: [length(raised) ? "raised [raised.Join(", ")]" : "no research levels rose"])", own = TRUE)
	return TRUE

/datum/component/llm_npc/scientist/describe_done(action, atom/target, obj/item/item)
	switch(action)
		if("load")
			return "loaded [current_step["loaded"]] sheets into [target?.declent_ru(ACCUSATIVE)]"
		if("sync")
			return "synced research with the servers"
	return ..()

#undef SCIENTIST_LAB_RANGE
#undef SCIENTIST_LISTED_DESIGNS
#undef SCIENTIST_LISTED_ITEMS
#undef SCIENTIST_MAX_WAITS
#undef SCIENTIST_MAX_PRINT
