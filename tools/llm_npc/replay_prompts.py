import argparse
import json
import os
import re
import statistics
import sys
import time
import urllib.error
import urllib.request

PROMPT_LINE = re.compile(r"^\[([^\]]+)\] (.+?): prompt(?: \((\w+)\))? (\[.*\])\s*$")
DECISION_KEYS = {"thought", "say", "emote", "radio", "note", "actions"}


def read_prompts(path, who, purpose, limit):
    prompts = []
    with open(path, encoding="utf-8", errors="replace") as log:
        for line in log:
            match = PROMPT_LINE.match(line)
            if not match:
                continue
            stamp, speaker, line_purpose, raw = match.groups()
            if who and who.lower() not in speaker.lower():
                continue
            if purpose is not None and (line_purpose or "") != purpose:
                continue
            try:
                messages = json.loads(raw)
            except json.JSONDecodeError:
                continue
            prompts.append({"stamp": stamp, "who": speaker, "purpose": line_purpose, "messages": messages})
    return prompts[-limit:] if limit else prompts


def request_body(model, messages, max_tokens):
    body = {
        "model": model,
        "messages": messages,
        "max_tokens": max_tokens,
        "response_format": {"type": "json_object"},
    }
    if model.startswith("@cf/"):
        body["chat_template_kwargs"] = {"enable_thinking": False}
    else:
        body["reasoning"] = {"enabled": False}
    return json.dumps(body).encode("utf-8")


def ask(url, key, model, messages, max_tokens, timeout):
    headers = {"Content-Type": "application/json"}
    if key:
        headers["Authorization"] = f"Bearer {key}"
    request = urllib.request.Request(url, data=request_body(model, messages, max_tokens), headers=headers, method="POST")
    started = time.monotonic()
    try:
        with urllib.request.urlopen(request, timeout=timeout) as response:
            payload = json.loads(response.read().decode("utf-8"))
    except urllib.error.HTTPError as error:
        return None, time.monotonic() - started, f"HTTP {error.code}: {error.read()[:200].decode('utf-8', 'replace')}"
    except (urllib.error.URLError, TimeoutError, json.JSONDecodeError) as error:
        return None, time.monotonic() - started, str(error)
    elapsed = time.monotonic() - started
    try:
        content = payload["choices"][0]["message"]["content"]
    except (KeyError, IndexError, TypeError):
        return None, elapsed, f"unexpected answer: {json.dumps(payload)[:200]}"
    return content, elapsed, None


def check_reply(content, purpose):
    start = content.find("{")
    end = content.rfind("}")
    if start < 0 or end < start:
        return "no JSON object"
    try:
        decision = json.loads(content[start:end + 1])
    except json.JSONDecodeError:
        return "broken JSON"
    if not isinstance(decision, dict):
        return "not an object"
    if purpose == "summary":
        return None if isinstance(decision.get("summary"), str) and decision["summary"].strip() else "no summary"
    if not DECISION_KEYS & decision.keys():
        return "no known keys"
    actions = decision.get("actions")
    if actions is not None and (not isinstance(actions, list) or any(not isinstance(step, dict) or not isinstance(step.get("do"), str) for step in actions)):
        return "bad actions"
    return None


def main():
    parser = argparse.ArgumentParser(description="Replay NPC prompts from llm.log (written with LLM_LOG_PROMPTS) against a model and check the answers.")
    parser.add_argument("log", help="path to llm.log")
    parser.add_argument("--url", required=True, help="OpenAI-compatible chat completions URL")
    parser.add_argument("--model", required=True)
    parser.add_argument("--key-env", default="LLM_API_KEY", help="environment variable with the API key")
    parser.add_argument("--who", help="replay only prompts of NPCs whose name contains this")
    parser.add_argument("--purpose", help="replay only side requests of this purpose, empty for decisions only")
    parser.add_argument("--limit", type=int, default=20, help="replay the last N prompts, 0 for all")
    parser.add_argument("--max-tokens", type=int, default=600)
    parser.add_argument("--timeout", type=float, default=60)
    parser.add_argument("--show", action="store_true", help="print every answer")
    args = parser.parse_args()

    prompts = read_prompts(args.log, args.who, args.purpose, args.limit)
    if not prompts:
        print("No prompts found. Enable LLM_LOG_PROMPTS in config.txt and play a bit first.")
        return 1
    key = os.environ.get(args.key_env)
    latencies = []
    failures = 0
    for number, prompt in enumerate(prompts, 1):
        content, elapsed, error = ask(args.url, key, args.model, prompt["messages"], args.max_tokens, args.timeout)
        problem = error or check_reply(content, prompt["purpose"])
        label = f"{prompt['stamp']} {prompt['who']}{' (' + prompt['purpose'] + ')' if prompt['purpose'] else ''}"
        if problem:
            failures += 1
            print(f"[{number}/{len(prompts)}] FAIL {elapsed:5.1f} s {label}: {problem}")
        else:
            latencies.append(elapsed)
            print(f"[{number}/{len(prompts)}] ok   {elapsed:5.1f} s {label}")
        if args.show and content:
            print("    " + content.replace("\n", " ")[:500])
    print()
    print(f"{len(prompts) - failures}/{len(prompts)} valid answers")
    if latencies:
        print(f"latency: median {statistics.median(latencies):.1f} s, max {max(latencies):.1f} s")
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
