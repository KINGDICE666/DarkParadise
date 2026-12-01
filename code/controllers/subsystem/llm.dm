SUBSYSTEM_DEF(llm)
	name = "LLM"
	ss_flags = SS_NO_INIT | SS_NO_FIRE
	var/requests_this_round = 0
	var/pending_requests = 0

/datum/controller/subsystem/llm/get_stat_details()
	return "P: [pending_requests] | T: [requests_this_round]/[CONFIG_GET(number/llm_round_request_limit)]"

/datum/controller/subsystem/llm/proc/can_request()
	if(!CONFIG_GET(flag/llm_enabled) || !CONFIG_GET(string/llm_api_key))
		return FALSE
	if(pending_requests >= CONFIG_GET(number/llm_max_pending_requests))
		return FALSE
	return requests_this_round < CONFIG_GET(number/llm_round_request_limit)

#define CLOUDFLARE_MODEL_PREFIX "@cf/"

/datum/controller/subsystem/llm/proc/request_reply(list/messages, datum/component/llm_npc/requester)
	if(!can_request())
		return FALSE

	var/model = CONFIG_GET(string/llm_model)
	var/reasoning_options = {""reasoning":{"enabled":false}"}
	if(findtext(model, CLOUDFLARE_MODEL_PREFIX) == 1)
		reasoning_options = {""chat_template_kwargs":{"enable_thinking":false}"}
	var/body = {"{
		"model": [json_encode(model)],
		"messages": [json_encode(messages)],
		"max_tokens": [CONFIG_GET(number/llm_max_tokens)],
		"response_format": {"type": "json_object" },
		[reasoning_options]
	}"}
	var/list/headers = list(
		"Authorization" = "Bearer [CONFIG_GET(string/llm_api_key)]",
		"Content-Type" = "application/json",
	)

	requests_this_round++
	pending_requests++
	SShttp.create_async_request(RUSTG_HTTP_METHOD_POST, CONFIG_GET(string/llm_api_url), body, headers, CALLBACK(src, PROC_REF(on_response), WEAKREF(requester)), sensitive = TRUE)
	return TRUE

#undef CLOUDFLARE_MODEL_PREFIX

/datum/controller/subsystem/llm/proc/on_response(datum/weakref/requester_ref, datum/http_response/response)
	pending_requests--
	var/datum/component/llm_npc/requester = requester_ref.resolve()
	if(!requester)
		return
	requester.on_reply(extract_reply(response, requester))

/datum/controller/subsystem/llm/proc/extract_reply(datum/http_response/response, datum/component/llm_npc/requester)
	if(response.errored)
		log_llm("[requester.parent]: request failed: [response.error]")
		return
	if(response.status_code != 200)
		log_llm("[requester.parent]: HTTP [response.status_code]: [copytext(response.body, 1, 500)]")
		return

	var/list/data
	try
		data = json_decode(response.body)
	catch
		log_llm("[requester.parent]: malformed JSON: [copytext(response.body, 1, 500)]")
		return

	var/list/choices = data["choices"]
	if(!length(choices))
		log_llm("[requester.parent]: no choices: [copytext(response.body, 1, 500)]")
		return
	var/list/message = choices[1]["message"]
	return message?["content"]
