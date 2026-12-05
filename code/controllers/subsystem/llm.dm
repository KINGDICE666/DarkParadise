#define LLM_RATE_LIMIT_PAUSE (15 MINUTES)
#define LLM_BURST_LIMIT_PAUSE (30 SECONDS)
#define LLM_LAST_PROVIDER_TIMEOUT (45 SECONDS)
#define CLOUDFLARE_MODEL_PREFIX "@cf/"

SUBSYSTEM_DEF(llm)
	name = "LLM"
	ss_flags = SS_NO_INIT | SS_NO_FIRE
	var/requests_this_round = 0
	var/pending_requests = 0
	var/prompt_tokens_this_round = 0
	var/reply_tokens_this_round = 0
	var/list/paused_until = list()
	var/list/rate_strikes = list()

/datum/llm_request
	var/datum/weakref/requester_ref
	var/who
	var/list/messages
	var/list/providers
	var/index = 0
	var/timer
	var/finished = FALSE
	var/purpose

/datum/controller/subsystem/llm/get_stat_details()
	return "P: [pending_requests] | T: [requests_this_round]/[CONFIG_GET(number/llm_round_request_limit)] | Tok: [prompt_tokens_this_round]+[reply_tokens_this_round][pause_left() ? " | paused" : ""]"

/datum/controller/subsystem/llm/proc/providers()
	var/list/result = list()
	if(CONFIG_GET(string/llm_api_key))
		result += list(make_provider(CONFIG_GET(string/llm_api_url), CONFIG_GET(string/llm_model), CONFIG_GET(string/llm_api_key)))
	for(var/line in CONFIG_GET(str_list/llm_fallback))
		var/list/parts = splittext(line, " ")
		for(var/part in parts.Copy())
			if(!part)
				parts -= part
		if(length(parts) < 2)
			continue
		result += list(make_provider(parts[1], parts[2], length(parts) >= 3 ? parts[3] : null))
	for(var/i in 1 to length(result))
		var/list/provider = result[i]
		provider["name"] = "#[i] [provider["model"]]"
	return result

/datum/controller/subsystem/llm/proc/make_provider(url, model, key)
	return list("url" = url, "model" = model, "key" = key, "id" = "[url] [model]")

/datum/controller/subsystem/llm/proc/provider_paused(list/provider)
	return paused_until[provider["id"]] > world.time

/datum/controller/subsystem/llm/proc/pause_left()
	var/list/providers = providers()
	if(!length(providers))
		return 0
	var/shortest = INFINITY
	for(var/list/provider in providers)
		shortest = min(shortest, max(paused_until[provider["id"]] - world.time, 0))
	return shortest

/datum/controller/subsystem/llm/proc/pause_provider(list/provider, reason, pause = LLM_RATE_LIMIT_PAUSE)
	var/was_paused = provider_paused(provider)
	paused_until[provider["id"]] = max(paused_until[provider["id"]], world.time + pause)
	if(!was_paused)
		log_llm("[provider["name"]]: [reason], pausing it until [time2text(world.realtime + pause, "hh:mm:ss")]")

/datum/controller/subsystem/llm/proc/pause_for_429(list/provider)
	var/strikes = ++rate_strikes[provider["id"]]
	var/pause = min(LLM_BURST_LIMIT_PAUSE * (2 ** (strikes - 1)), LLM_RATE_LIMIT_PAUSE)
	pause_provider(provider, "answered 429 for the [strikes]\th time in a row", pause)

/datum/controller/subsystem/llm/proc/under_limits()
	if(pending_requests >= CONFIG_GET(number/llm_max_pending_requests))
		return FALSE
	return requests_this_round < CONFIG_GET(number/llm_round_request_limit)

/datum/controller/subsystem/llm/proc/can_request()
	if(!CONFIG_GET(flag/llm_enabled) || !under_limits())
		return FALSE
	for(var/list/provider in providers())
		if(!provider_paused(provider))
			return TRUE
	return FALSE

/datum/controller/subsystem/llm/proc/request_reply(list/messages, datum/component/llm_npc/requester, purpose)
	if(!can_request())
		return FALSE
	var/datum/llm_request/request = new
	request.requester_ref = WEAKREF(requester)
	request.who = "[requester.parent]"
	request.messages = messages
	request.purpose = purpose
	if(CONFIG_GET(flag/llm_log_prompts))
		log_llm("[request.who]: prompt[purpose ? " ([purpose])" : ""] [json_encode(messages)]")
	request.providers = providers()
	return try_next(request)

/datum/controller/subsystem/llm/proc/try_next(datum/llm_request/request, retry = FALSE)
	var/list/failed = request.index ? request.providers[request.index] : null
	while(request.index < length(request.providers))
		request.index++
		var/list/provider = request.providers[request.index]
		if(provider_paused(provider))
			continue
		if(!under_limits())
			break
		if(failed)
			log_llm("[request.who]: switching from [failed["name"]] to [provider["name"]]")
		send(request, provider)
		return TRUE
	finish(request, null, retry)
	return FALSE

/datum/controller/subsystem/llm/proc/send(datum/llm_request/request, list/provider)
	var/model = provider["model"]
	var/extra_options = {","reasoning":{"enabled":false}"}
	if(findtext(model, CLOUDFLARE_MODEL_PREFIX) == 1)
		extra_options = {","chat_template_kwargs":{"enable_thinking":false}"}
	else
		var/list/routing = list()
		if(CONFIG_GET(string/llm_provider_order))
			routing["order"] = splittext(CONFIG_GET(string/llm_provider_order), ",")
		if(CONFIG_GET(string/llm_provider_sort))
			routing["sort"] = CONFIG_GET(string/llm_provider_sort)
		if(length(routing))
			extra_options += {","provider":[json_encode(routing)]"}
	var/body = {"{
		"model": [json_encode(model)],
		"messages": [json_encode(request.messages)],
		"max_tokens": [CONFIG_GET(number/llm_max_tokens)],
		"response_format": {"type": "json_object" }[extra_options]
	}"}
	var/list/headers = list("Content-Type" = "application/json")
	if(provider["key"])
		headers["Authorization"] = "Bearer [provider["key"]]"

	requests_this_round++
	pending_requests++
	var/last = request.index >= length(request.providers)
	var/timeout = last ? LLM_LAST_PROVIDER_TIMEOUT : (CONFIG_GET(number/llm_provider_timeout) SECONDS)
	request.timer = addtimer(CALLBACK(src, PROC_REF(on_timeout), request, request.index), timeout, TIMER_STOPPABLE)
	SShttp.create_async_request(RUSTG_HTTP_METHOD_POST, provider["url"], body, headers, CALLBACK(src, PROC_REF(on_response), request, request.index), sensitive = TRUE)

/datum/controller/subsystem/llm/proc/on_timeout(datum/llm_request/request, index)
	if(request.finished || request.index != index)
		return
	var/list/provider = request.providers[index]
	log_llm("[request.who]: no answer from [provider["name"]] in time")
	try_next(request, retry = TRUE)

/datum/controller/subsystem/llm/proc/on_response(datum/llm_request/request, index, datum/http_response/response)
	pending_requests--
	if(request.finished || request.index != index)
		return
	deltimer(request.timer)
	var/list/provider = request.providers[index]
	var/datum/component/llm_npc/requester = request.requester_ref.resolve()
	if(!requester)
		request.finished = TRUE
		return
	var/reply = extract_reply(response, request, provider, requester)
	if(reply)
		finish(request, reply)
	else
		try_next(request)

/datum/controller/subsystem/llm/proc/finish(datum/llm_request/request, reply, retry = FALSE)
	request.finished = TRUE
	var/datum/component/llm_npc/requester = request.requester_ref.resolve()
	if(request.purpose)
		requester?.on_side_reply(request.purpose, reply)
		return
	requester?.on_reply(reply, retry)

/datum/controller/subsystem/llm/proc/extract_reply(datum/http_response/response, datum/llm_request/request, list/provider, datum/component/llm_npc/requester)
	var/source = "[request.who] via [provider["name"]]"
	if(response.errored)
		log_llm("[source]: request failed: [response.error]")
		if(findtext(response.error, "status code 429"))
			pause_for_429(provider)
		return
	if(response.status_code != 200)
		log_llm("[source]: HTTP [response.status_code]: [copytext(response.body, 1, 500)]")
		if(response.status_code == 429)
			pause_for_429(provider)
		return

	var/list/data
	try
		data = json_decode(response.body)
	catch
		log_llm("[source]: malformed JSON: [copytext(response.body, 1, 500)]")
		return

	rate_strikes -= provider["id"]
	var/source_info = provider["name"]
	var/list/usage = data["usage"]
	if(islist(usage))
		source_info += ", [usage["prompt_tokens"]]+[usage["completion_tokens"]] tokens"
		prompt_tokens_this_round += text2num("[usage["prompt_tokens"]]") || 0
		reply_tokens_this_round += text2num("[usage["completion_tokens"]]") || 0
	if(istext(data["id"]))
		source_info += ", [data["id"]]"

	var/list/choices = data["choices"]
	if(!length(choices))
		log_llm("[source]: no choices: [copytext(response.body, 1, 500)]")
		return
	var/list/message = choices[1]["message"]
	var/content = message?["content"]
	if(!istext(content) || !length(trim(content)))
		log_llm("[source]: empty reply")
		return
	if(!request.purpose)
		requester.last_tokens = source_info
	return content

#undef LLM_RATE_LIMIT_PAUSE
#undef LLM_BURST_LIMIT_PAUSE
#undef LLM_LAST_PROVIDER_TIMEOUT
#undef CLOUDFLARE_MODEL_PREFIX
