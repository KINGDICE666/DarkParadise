import json
import os
import re
import sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUTPUT = os.path.join(ROOT, "strings", "llm_npc_ui_actions.json")

PROC_HEADER = re.compile(r"^(/[\w/]+?)/(ui_act|proc/[\w]+)\(([^)]*)\)")
CASE_LABEL = re.compile(r'"([^"\\]+)"')
CALL_WITH_PARAMS = re.compile(r"(\w+)\(\s*params\b")


def indent_of(line):
    return len(line) - len(line.lstrip("\t"))


def read_procs():
    procs = {}
    for folder, _, files in os.walk(os.path.join(ROOT, "code")):
        for file_name in files:
            if not file_name.endswith(".dm"):
                continue
            with open(os.path.join(folder, file_name), encoding="utf-8", errors="replace") as source:
                lines = source.read().split("\n")
            index = 0
            while index < len(lines):
                match = PROC_HEADER.match(lines[index])
                if not match:
                    index += 1
                    continue
                body = []
                index += 1
                while index < len(lines) and (not lines[index].strip() or lines[index].startswith("\t")):
                    body.append(lines[index])
                    index += 1
                kind = match.group(2)
                name = "ui_act" if kind == "ui_act" else kind[len("proc/"):]
                arguments = [argument.strip().split("/")[-1].split("=")[0].strip() for argument in match.group(3).split(",")]
                procs.setdefault(name, []).append((match.group(1), arguments, body))
    return procs


def param_keys(lines, params_name):
    pattern = re.compile(re.escape(params_name) + r'\["([^"]+)"\]')
    keys = []
    for line in lines:
        for key in pattern.findall(line):
            if key not in keys:
                keys.append(key)
    return keys


def helper_keys(lines, procs):
    keys = []
    for line in lines:
        for called in CALL_WITH_PARAMS.findall(line):
            for _, arguments, body in procs.get(called, []):
                params_name = next((argument for argument in arguments if "param" in argument), None)
                if params_name:
                    for key in param_keys(body, params_name):
                        if key not in keys:
                            keys.append(key)
    return keys


def parse_actions(arguments, body, procs):
    if len(arguments) < 2:
        return {}
    action_name = arguments[0]
    params_name = arguments[1]
    actions = {}
    switch_indent = None
    current = None
    case_lines = []

    def close_case():
        if current:
            keys = param_keys(case_lines, params_name)
            for key in helper_keys(case_lines, procs):
                if key not in keys:
                    keys.append(key)
            for label in current:
                actions[label] = keys

    for line in body:
        stripped = line.strip()
        if not stripped:
            continue
        indent = indent_of(line)
        if switch_indent is not None and indent <= switch_indent:
            close_case()
            current = None
            switch_indent = None
        if stripped.startswith("switch(") and action_name in stripped:
            switch_indent = indent
            continue
        if switch_indent is not None and indent == switch_indent + 1:
            close_case()
            current = CASE_LABEL.findall(stripped) if stripped.startswith("if(") else None
            case_lines = []
            continue
        if current is not None:
            case_lines.append(line)
        equality = re.findall(re.escape(action_name) + r'\s*==\s*"([^"]+)"', stripped)
        for label in equality:
            actions.setdefault(label, [])
    close_case()
    return actions


def main():
    procs = read_procs()
    catalog = {}
    for type_path, arguments, body in procs.get("ui_act", []):
        actions = parse_actions(arguments, body, procs)
        if actions:
            catalog.setdefault(type_path, {}).update(actions)
    with open(OUTPUT, "w", encoding="utf-8", newline="\n") as output:
        json.dump(dict(sorted(catalog.items())), output, ensure_ascii=False, indent="\t", sort_keys=True)
        output.write("\n")
    print(f"{len(catalog)} types, {sum(len(actions) for actions in catalog.values())} actions -> {os.path.relpath(OUTPUT, ROOT)}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
