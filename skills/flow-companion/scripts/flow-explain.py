#!/usr/bin/env python3
"""Explain a pulled flow: summary, Mermaid diagram, pages, and structural warnings.

Usage: python3 flow-explain.py <pulled-flow-dir> [--out EXPLAIN.md]
Reads the files written by flow-pull.sh; makes no network calls.
"""
import json
import re
import sys
from collections import deque
from pathlib import Path

SHAPES = {  # mermaid node shape per map element type
    "start": ('(["', '"])'),
    "decision": ('{"', '"}'),
    "input": ('[/"', '"/]'),
    "step": ('[/"', '"/]'),
    "operator": ('[["', '"]]'),
    "message": ('(("', '"))'),
    "databaseload": ('[("', '")]'),
    "databasesave": ('[("', '")]'),
    "databasedelete": ('[("', '")]'),
    "return": ('(["', '"])'),
    "subflow": ('[["', '"]]'),
}
END_TYPES = {"return", "end"}
NO_OUTCOME_OK = END_TYPES | {"note", "group", "swimlane"}


def load_dir(path):
    def read_all(sub):
        d = path / sub
        return [json.loads(p.read_text()) for p in sorted(d.glob("*.json"))] if d.is_dir() else []
    flow = json.loads((path / "flow.json").read_text())
    return flow, read_all("map"), read_all("page"), read_all("navigation")


def etype(el):
    return re.sub(r"[^a-z]", "", (el.get("elementType") or "").lower())


def label(el):
    return (el.get("developerName") or el.get("id", "")[:8]).replace('"', "'")


def node_id(el_id):
    return "n" + re.sub(r"[^A-Za-z0-9]", "", el_id)[:12]


def flow_start_id(flow, maps):
    sid = flow.get("startMapElementId")
    if sid:
        return sid
    for el in maps:
        if etype(el) == "start":
            return el.get("id")
    return None


def analyse(flow, maps, pages, navs):
    by_id = {el["id"]: el for el in maps if el.get("id")}
    page_by_id = {p["id"]: p for p in pages if p.get("id")}
    edges, warnings = [], []

    for el in maps:
        t = etype(el)
        outs = el.get("outcomes") or []
        if not outs and t not in NO_OUTCOME_OK:
            warnings.append(f"**{label(el)}** ({t or 'unknown'}) has no outcomes: the flow stops here.")
        for o in outs:
            nxt = o.get("nextMapElementId")
            name = o.get("label") or o.get("developerName") or ""
            if not nxt:
                warnings.append(f"Outcome **{name}** on **{label(el)}** has no target.")
            elif nxt not in by_id:
                warnings.append(f"Outcome **{name}** on **{label(el)}** points to a missing element `{nxt}`.")
            else:
                edges.append((el["id"], nxt, name))
        pid = el.get("pageElementId")
        if pid and pid not in page_by_id:
            warnings.append(f"**{label(el)}** uses page `{pid}`, which was not pulled.")

    start = flow_start_id(flow, maps)
    reachable = set()
    if start in by_id:
        q = deque([start])
        while q:
            cur = q.popleft()
            if cur in reachable:
                continue
            reachable.add(cur)
            q.extend(dst for src, dst, _ in edges if src == cur)
        for el in maps:
            if el["id"] not in reachable and etype(el) not in {"note", "group", "swimlane"}:
                warnings.append(f"**{label(el)}** is not reachable from the start.")
    else:
        warnings.append("No start element found.")
    # Order elements as a reader walks the flow: breadth-first from start, unreachable last.
    order = {}
    if start in by_id:
        q, seen = deque([start]), set()
        while q:
            cur = q.popleft()
            if cur in seen:
                continue
            seen.add(cur)
            order[cur] = len(order)
            q.extend(dst for src, dst, _ in edges if src == cur)
    maps.sort(key=lambda el: (order.get(el["id"], len(order) + 1), label(el)))
    return by_id, page_by_id, edges, start, warnings


def mermaid(maps, edges):
    lines = ["```mermaid", "flowchart TD"]
    for el in maps:
        t = etype(el)
        if t in {"note", "group", "swimlane"}:
            continue
        a, b = SHAPES.get(t, ('["', '"]'))
        lines.append(f"  {node_id(el['id'])}{a}{label(el)}{b}")
    for src, dst, name in edges:
        txt = name.replace('"', "'").replace("|", "/")
        arrow = f' -->|"{txt}"| ' if txt else " --> "
        lines.append(f"  {node_id(src)}{arrow}{node_id(dst)}")
    lines.append("```")
    return "\n".join(lines)


def page_summary(page):
    comps = page.get("pageComponents") or []
    rows = []
    for c in sorted(comps, key=lambda c: (c.get("pageContainerDeveloperName") or "", c.get("order", 0))):
        ctype = c.get("componentType") or c.get("type") or ""
        bound = (c.get("valueElementValueBindingReferenceId") or {}).get("developerName", "") \
            if isinstance(c.get("valueElementValueBindingReferenceId"), dict) else ""
        req = "required" if c.get("isRequired") else ""
        rows.append(f"| {c.get('developerName', '')} | {ctype} | {bound} | {req} |")
    head = f"### {page.get('developerName', page.get('id'))}\n\n"
    if not rows:
        return head + "_No components._\n"
    return head + "| Component | Type | Bound value | |\n|---|---|---|---|\n" + "\n".join(rows) + "\n"


def render(flow, maps, pages, navs):
    by_id, page_by_id, edges, start, warnings = analyse(flow, maps, pages, navs)
    counts = {}
    for el in maps:
        counts[etype(el) or "unknown"] = counts.get(etype(el) or "unknown", 0) + 1
    name = flow.get("developerName", "Flow")
    out = [f"# {name}", ""]
    if flow.get("developerSummary"):
        out += [flow["developerSummary"], ""]
    out += ["## At a glance", "",
            f"- Map elements: {len(maps)} ({', '.join(f'{k} {v}' for k, v in sorted(counts.items()))})",
            f"- Pages: {len(pages)}",
            f"- Navigation elements: {len(navs)}",
            f"- Start: {label(by_id[start]) if start in by_id else 'not found'}",
            "", "## Map", "", mermaid(maps, edges), ""]
    out += ["## Steps", "", "| Element | Type | Page | Outcomes |", "|---|---|---|---|"]
    for el in maps:
        if etype(el) in {"note", "group", "swimlane"}:
            continue
        page = page_by_id.get(el.get("pageElementId"), {}).get("developerName", "")
        outs = ", ".join(
            f"{o.get('label') or o.get('developerName')} → {label(by_id[o['nextMapElementId']]) if o.get('nextMapElementId') in by_id else '?'}"
            for o in (el.get("outcomes") or []))
        out.append(f"| {label(el)} | {etype(el)} | {page} | {outs} |")
    out.append("")
    if pages:
        out += ["## Pages", ""] + [page_summary(p) for p in pages]
    out += ["## Warnings", ""]
    out += [f"- {w}" for w in warnings] if warnings else ["- None found."]
    out.append("")
    return "\n".join(out)


def main(argv):
    if len(argv) < 2:
        print(__doc__)
        return 2
    path = Path(argv[1])
    out_file = path / "EXPLAIN.md"
    if "--out" in argv:
        out_file = Path(argv[argv.index("--out") + 1])
    flow, maps, pages, navs = load_dir(path)
    text = render(flow, maps, pages, navs)
    out_file.write_text(text)
    print(f"Wrote {out_file}")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
