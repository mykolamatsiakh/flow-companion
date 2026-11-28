#!/usr/bin/env python3
"""Build Flow element JSON locally, ready for flow-element-push.sh. Makes no network calls.

Create new elements (written to active-development/new/<kind>-<name>.json):
  value   --name N --type string|number|boolean|datetime|object|list|password|content
          [--type-element-id ID] [--access private|input|output|input_output|public] [--default V] [--fixed]
  macro   --name N --code-file F.js
  page    --name N --spec SPEC.json        (see references/guides/building.md for the spec)
  map     --name N --kind input|step|decision|operator|message|return [--page-id ID] [--x X --y Y]

Link existing elements (edit a local JSON file in place):
  outcome    --file MAP.json --to TARGET_ID --label L [--save save|partial|none] [--order N]
             [--if-empty VALUE_ID[:PROPERTY_ID] --true-id ID]   (decision rule; --true-id = the tenant's $True value)
  clear      --file MAP.json --value-id ID [--value-id ID ...]  (operator: empty these values)
  bind-page  --file MAP.json --page-id ID
  bind-value --file PAGE.json --component NAME --value-id ID
  unlink     --file MAP.json --outcome LABEL_OR_NAME
"""
import argparse
import os
import json
import re
import sys
import uuid
from pathlib import Path

NEW_DIR = Path("active-development/new")

CONTENT_TYPES = {
    "string": "ContentString", "number": "ContentNumber", "boolean": "ContentBoolean",
    "datetime": "ContentDateTime", "object": "ContentObject", "list": "ContentList",
    "password": "ContentPassword", "content": "ContentContent",
}
ACCESS = {"private": "PRIVATE", "input": "INPUT", "output": "OUTPUT",
          "input_output": "INPUT_OUTPUT", "public": "PUBLIC"}
MAP_KINDS = {"input": "input", "step": "step", "decision": "decision", "operator": "operator",
             "message": "message", "return": "return"}
SAVE_TYPES = {"save": "SAVE", "partial": "PARTIAL_SAVE", "none": "NO_SAVE"}
COMPONENT_TYPES = {  # spec shorthand -> Flow componentType
    "input": "INPUT", "number": "INPUT_NUMBER", "textarea": "TEXTAREA", "select": "SELECT",
    "checkbox": "CHECKBOX", "date": "INPUT_DATETIME", "table": "TABLE", "presentation": "PRESENTATION",
    "radio": "RADIO", "toggle": "TOGGLE", "files": "FILES", "chart": "CHART",
}
FORBIDDEN_IN_NAMES = re.compile(r"\b(test123|todo|tmp)\b", re.I)


def die(msg):
    print(f"ERROR: {msg}", file=sys.stderr)
    sys.exit(1)


def slug(s):
    return re.sub(r"[^a-z0-9]+", "-", s.lower()).strip("-")


def name_denylist():
    """Words a team never wants in element names, from FLOW_NAME_DENYLIST (env or .env), comma-separated."""
    raw = os.environ.get("FLOW_NAME_DENYLIST", "")
    env = Path(".env")
    if not raw and env.is_file():
        for line in env.read_text().splitlines():
            if line.startswith("FLOW_NAME_DENYLIST="):
                raw = line.split("=", 1)[1].strip().strip('"\'')
    return [w.strip() for w in raw.split(",") if w.strip()]


def check_name(name):
    if not name.strip():
        die("name is empty")
    if FORBIDDEN_IN_NAMES.search(name):
        die(f"'{name}' looks like a placeholder name; use the name the team will see")
    for word in name_denylist():
        if word.lower() in name.lower():
            die(f"'{name}' contains '{word}', which FLOW_NAME_DENYLIST forbids in element names")


def write_new(kind, name, obj):
    NEW_DIR.mkdir(parents=True, exist_ok=True)
    path = NEW_DIR / f"{kind}-{slug(name)}.json"
    path.write_text(json.dumps(obj, indent=2) + "\n")
    print(f"Wrote {path}  (push with: flow-element-push.sh {kind} {path}{' --flow <flow-id>' if kind == 'map' else ''})")
    return path


def load(path):
    p = Path(path)
    if not p.is_file():
        die(f"no such file: {path}")
    return p, json.loads(p.read_text())


def save(p, obj, msg):
    p.write_text(json.dumps(obj, indent=2) + "\n")
    print(f"{msg}  -> {p}  (push it to apply)")


# ---- create ----

def cmd_value(a):
    check_name(a.name)
    ct = CONTENT_TYPES.get(a.type) or die(f"unknown type {a.type}")
    if a.fixed and a.default is None:
        die("a fixed value needs --default (its constant content)")
    if ct in ("ContentObject", "ContentList") and not a.type_element_id:
        die("object and list values need --type-element-id")
    write_new("value", a.name, {
        "id": None, "developerName": a.name, "developerSummary": a.summary or "",
        "elementType": "VARIABLE", "contentType": ct, "access": ACCESS[a.access],
        "typeElementId": a.type_element_id, "defaultContentValue": a.default,
        "defaultObjectData": None, "isFixed": bool(a.fixed), "isVersionless": False,
    })


def cmd_macro(a):
    check_name(a.name)
    code = Path(a.code_file).read_text()
    write_new("macro", a.name, {"id": None, "developerName": a.name, "developerSummary": a.summary or "",
                                "elementType": "MACRO", "code": code})


def cmd_page(a):
    check_name(a.name)
    spec = json.loads(Path(a.spec).read_text())
    containers, components = [], []

    def add_container(c, parent_list, order):
        name = c.get("name") or die("every container needs a name")
        cont = {"id": str(uuid.uuid4()), "developerName": name, "label": c.get("label", ""),
                "containerType": {"vertical": "VERTICAL_FLOW", "horizontal": "HORIZONTAL_FLOW",
                                  "inline": "INLINE_FLOW", "group": "GROUP"}.get(c.get("layout", "vertical"), "VERTICAL_FLOW"),
                "order": order, "pageContainers": []}
        parent_list.append(cont)
        for i, child in enumerate(c.get("containers", [])):
            add_container(child, cont["pageContainers"], i)
        for i, comp in enumerate(c.get("components", [])):
            ctype = COMPONENT_TYPES.get(comp.get("type", "input")) or die(f"unknown component type {comp.get('type')}")
            entry = {
                "id": str(uuid.uuid4()), "developerName": comp.get("name") or die("every component needs a name"),
                "label": comp.get("label", "" if ctype == "PRESENTATION" else comp.get("name")), "componentType": ctype,
                "pageContainerDeveloperName": name, "pageContainerId": cont["id"],
                "order": len(c.get("containers", [])) + i,  # containers and components share order numbers
                "isRequired": bool(comp.get("required", False)), "isEditable": comp.get("editable", True),
                "isEnabled": True, "isVisible": True, "hintValue": comp.get("hint", ""),
                "helpInfo": comp.get("help", ""), "content": comp.get("content"),
                "valueElementValueBindingReferenceId": ({"id": comp["value_id"], "typeElementPropertyId": comp.get("property_id"), "command": None}
                                                         if comp.get("value_id") else None),
            }
            if comp.get("data_value_id"):  # tables, selects, radios: the list they show
                entry["valueElementDataBindingReferenceId"] = {"id": comp["data_value_id"], "typeElementPropertyId": None, "command": None}
                entry["isMultiSelect"] = bool(comp.get("multi_select", False))
                entry["isSearchable"] = bool(comp.get("searchable", True))
            if comp.get("columns"):
                entry["columns"] = [{"typeElementPropertyId": col["property_id"], "label": col.get("label", ""),
                                     "order": i, "isDisplayValue": True, "isEditable": False,
                                     "typeElementPropertyToDisplayId": None, "componentType": None}
                                    for i, col in enumerate(comp["columns"])]
            if ctype in ("TABLE", "SELECT", "RADIO") and not comp.get("data_value_id"):
                die(f"component '{entry['developerName']}' ({ctype}) needs data_value_id: the list it shows")
            components.append(entry)

    tops = spec.get("containers") or die("spec needs a 'containers' list")
    if len(tops) > 1:
        # The player renders only the first root container: wrap several in one root, as the Flow editor does.
        tops = [{"name": "Page", "layout": "vertical", "containers": tops}]
    for i, c in enumerate(tops):
        add_container(c, containers, i)
    write_new("page", a.name, {"id": None, "developerName": a.name, "developerSummary": a.summary or "",
                               "elementType": "PAGE_LAYOUT", "label": spec.get("label", ""),
                               "pageContainers": containers, "pageComponents": components,
                               "pageConditions": []})


def cmd_map(a):
    check_name(a.name)
    kind = MAP_KINDS.get(a.kind) or die(f"unknown map kind {a.kind}")
    if kind in ("input", "step") and not a.page_id:
        die(f"{kind} elements show a page: pass --page-id")
    write_new("map", a.name, {"id": None, "developerName": a.name, "elementType": kind,
                              "x": a.x, "y": a.y, "pageElementId": a.page_id, "outcomes": [],
                              "operations": [], "messageActions": [], "dataActions": []})


# ---- link ----

def cmd_outcome(a):
    p, el = load(a.file)
    outs = el.setdefault("outcomes", []) or []
    el["outcomes"] = outs
    if any((o.get("label") or o.get("developerName")) == a.label for o in outs):
        die(f"'{el.get('developerName')}' already has an outcome '{a.label}'")
    if a.to == el.get("id"):
        print("Note: outcome loops back to the same element.")
    comparison = None
    if a.if_empty:
        if (el.get("elementType") or "").lower() != "decision":
            die("--if-empty rules belong on decision elements")
        if not a.true_id:
            die("--if-empty needs --true-id: the id of the tenant's $True value (flow-values.sh True)")
        vid, _, prop = a.if_empty.partition(":")
        comparison = {"comparisonType": "AND", "comparisons": [], "order": 0, "rules": [{
            "leftValueElementToReferenceId": {"id": vid, "typeElementPropertyId": prop or None, "command": None},
            "criteriaType": "IS_EMPTY",
            "rightValueElementToReferenceId": {"id": a.true_id, "typeElementPropertyId": None, "command": None}}]}
    outs.append({"id": str(uuid.uuid4()), "developerName": a.label, "label": a.label,
                 "nextMapElementId": a.to, "pageActionBindingType": SAVE_TYPES[a.save],
                 "order": a.order if a.order is not None else len(outs), "isBulkAction": False,
                 "comparison": comparison})
    if (el.get("elementType") or "").lower() == "decision":
        # Rules are checked in order; an outcome without a rule is the default and must come last.
        el["outcomes"] = sorted(outs, key=lambda o: o.get("comparison") is None)
        for i, o in enumerate(el["outcomes"]):
            o["order"] = i
    save(p, el, f"Added outcome '{a.label}' ({SAVE_TYPES[a.save]}) on '{el.get('developerName')}' -> {a.to}")


def cmd_clear(a):
    p, el = load(a.file)
    if (el.get("elementType") or "").lower() != "operator":
        die("clear operations belong on operator elements")
    ops = el.get("operations") or []
    for vid in a.value_id:
        ops.append({"valueElementToApplyId": {"id": vid, "typeElementPropertyId": None, "command": "EMPTY"},
                    "valueElementToReferenceId": None, "macroElementToExecuteId": None, "order": len(ops)})
    el["operations"] = ops
    save(p, el, f"'{el.get('developerName')}' now empties {len(a.value_id)} value(s)")


def cmd_unlink(a):
    p, el = load(a.file)
    before = len(el.get("outcomes") or [])
    el["outcomes"] = [o for o in (el.get("outcomes") or []) if (o.get("label") or o.get("developerName")) != a.outcome
                      and o.get("developerName") != a.outcome]
    if len(el["outcomes"]) == before:
        die(f"no outcome '{a.outcome}' on '{el.get('developerName')}'")
    save(p, el, f"Removed outcome '{a.outcome}' from '{el.get('developerName')}'")


def cmd_bind_page(a):
    p, el = load(a.file)
    if (el.get("elementType") or "").lower() not in ("input", "step"):
        die("only input and step map elements show pages")
    el["pageElementId"] = a.page_id
    save(p, el, f"'{el.get('developerName')}' now shows page {a.page_id}")


def cmd_bind_value(a):
    p, page = load(a.file)
    comps = [c for c in page.get("pageComponents") or [] if c.get("developerName") == a.component]
    if not comps:
        die(f"no component '{a.component}' on page '{page.get('developerName')}'")
    comps[0]["valueElementValueBindingReferenceId"] = {"id": a.value_id, "typeElementPropertyId": None, "command": None}
    save(p, page, f"Component '{a.component}' now bound to value {a.value_id}")


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sp = ap.add_subparsers(dest="cmd", required=True)

    s = sp.add_parser("value"); s.add_argument("--name", required=True); s.add_argument("--type", required=True, choices=CONTENT_TYPES)
    s.add_argument("--type-element-id"); s.add_argument("--access", default="private", choices=ACCESS)
    s.add_argument("--default"); s.add_argument("--summary")
    s.add_argument("--fixed", action="store_true", help="constant value; message action inputs need these for literal text")
    s.set_defaults(fn=cmd_value)

    s = sp.add_parser("macro"); s.add_argument("--name", required=True); s.add_argument("--code-file", required=True)
    s.add_argument("--summary"); s.set_defaults(fn=cmd_macro)

    s = sp.add_parser("page"); s.add_argument("--name", required=True); s.add_argument("--spec", required=True)
    s.add_argument("--summary"); s.set_defaults(fn=cmd_page)

    s = sp.add_parser("map"); s.add_argument("--name", required=True); s.add_argument("--kind", required=True, choices=MAP_KINDS)
    s.add_argument("--page-id"); s.add_argument("--x", type=int, default=100); s.add_argument("--y", type=int, default=100)
    s.set_defaults(fn=cmd_map)

    s = sp.add_parser("outcome"); s.add_argument("--file", required=True); s.add_argument("--to", required=True)
    s.add_argument("--label", required=True); s.add_argument("--save", default="save", choices=SAVE_TYPES)
    s.add_argument("--order", type=int); s.add_argument("--if-empty"); s.add_argument("--true-id")
    s.set_defaults(fn=cmd_outcome)

    s = sp.add_parser("clear"); s.add_argument("--file", required=True)
    s.add_argument("--value-id", required=True, action="append"); s.set_defaults(fn=cmd_clear)

    s = sp.add_parser("unlink"); s.add_argument("--file", required=True); s.add_argument("--outcome", required=True)
    s.set_defaults(fn=cmd_unlink)

    s = sp.add_parser("bind-page"); s.add_argument("--file", required=True); s.add_argument("--page-id", required=True)
    s.set_defaults(fn=cmd_bind_page)

    s = sp.add_parser("bind-value"); s.add_argument("--file", required=True); s.add_argument("--component", required=True)
    s.add_argument("--value-id", required=True); s.set_defaults(fn=cmd_bind_value)

    a = ap.parse_args()
    a.fn(a)


if __name__ == "__main__":
    main()
