/datum/config_entry/flag/llm_enabled
	protection = CONFIG_ENTRY_LOCKED

/datum/config_entry/string/llm_api_url
	default = "https://openrouter.ai/api/v1/chat/completions"
	protection = CONFIG_ENTRY_LOCKED

/datum/config_entry/string/llm_api_key
	protection = CONFIG_ENTRY_LOCKED | CONFIG_ENTRY_HIDDEN

/datum/config_entry/string/llm_model
	default = "openrouter/free"

/datum/config_entry/string/llm_provider_sort

/datum/config_entry/string/llm_provider_order

/datum/config_entry/str_list/llm_fallback
	protection = CONFIG_ENTRY_LOCKED | CONFIG_ENTRY_HIDDEN

/datum/config_entry/number/llm_provider_timeout
	default = 20
	min_val = 1

/datum/config_entry/number/llm_max_tokens
	default = 400
	min_val = 1

/datum/config_entry/number/llm_round_request_limit
	default = 2000
	min_val = 0

/datum/config_entry/number/llm_max_pending_requests
	default = 10
	min_val = 1

/datum/config_entry/flag/llm_log_prompts
