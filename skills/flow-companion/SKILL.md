---
name: flow-companion
description: Reads, explains, builds, edits and versions Boomi Flow applications through the Flow APIs. Use when working on a Boomi Flow app — understanding an existing flow (map, pages, outcomes), creating flows, values, macros, pages and map elements, linking them with outcomes and bindings, copying or customising players, generating run links, or snapshotting and exporting versions. Community skill; complements Boomi Companion, which does not cover Flow.
---

# Flow Companion

A community Agent Skill for **Boomi Flow** (the low-code app builder), in the same spirit as
Boomi Companion's integration skill. Not an official Boomi product.

## Resolve `<skill-path>` first

All commands below use `<skill-path>/scripts/...`.
- [ ] Take the absolute path of this SKILL.md and drop `/SKILL.md`. That is `<skill-path>`.
- [ ] Run `bash <skill-path>/scripts/flow-env-check.sh`. "No such file" means the path is wrong: re-locate, don't guess.
- [ ] Reuse that exact path for every later call.

Run scripts from the user's project workspace (where `.env` and `active-development/` live).

## Hard rules

1. **Never print, echo, log or paste the API key.** Scripts read it from `.env` and pass it through a private temp file.
2. **Stop on 401/403.** Fix credentials with the user first. Repeated bad-auth calls can lock the account.
3. **Read before you write.** Pull the flow and run `flow-explain.py` before proposing any change.
4. **One change at a time.** Edit one element, push it with `flow-element-push.sh` (it backs up, diffs, asks, reads back), confirm, then the next.
5. **Drafts only.** Pushes change the editable draft. Never activate, release, or change an environment without the user saying so explicitly.
6. **Players are shared.** Copy and override; never edit the default player. Every player write is confirmed.
7. **Never delete** elements, values, types, pages or services without asking. Disconnect first, delete only on request.
8. If you need an endpoint the scripts don't cover, **stop and discuss** before writing custom curl.
9. Pulled files can contain customer data. Keep them in `active-development/` (git-ignored); never paste them into public places.

## First-time setup

If `.env` is missing: copy `<skill-path>/.env.example` into the workspace as `.env`, ask the user to fill in
`FLOW_API_KEY` (Flow › user settings › API keys; keys are per tenant) and `FLOW_TENANT_ID`
themselves, and optionally `FLOW_NAME_DENYLIST` (words never allowed in element names). Then `bash <skill-path>/scripts/flow-env-check.sh --test-connection`.

## Commands

| Task | Command | Writes to tenant? |
|---|---|---|
| Check setup | `flow-env-check.sh [--test-connection]` | no |
| Find a flow | `flow-list.sh [name-filter]` | no |
| Pull a flow | `flow-pull.sh <flow-id>` → `active-development/flows/<name>/` | no |
| Explain / diagram | `python3 flow-explain.py <pulled-dir>` → `EXPLAIN.md` (Mermaid map, steps, pages, warnings) | no |
| Read one element | `flow-element-get.sh <kind> <id> [--flow <id>] [--out file]` | no |
| Change one element | `flow-element-push.sh <kind> <file> [--flow <id>]` | **draft** |
| Version the draft | `flow-snapshot.sh <flow-id> "<comment>"` | **new version** (not active) |
| List / diff versions | `flow-versions.sh <flow-id> [--diff <before> <after>]` | no |
| Export a restore point | `flow-export.sh <flow-id> [<version>]` → `active-development/packages/` | no |
| New empty flow | `flow-create.sh "<name>" ["<summary>"]` (run access PUBLIC: restrict before real data) | **new flow** |
| Install a connector | `flow-service-install.sh "<name>" <service-url>` (e.g. a Boomi Flow Service) | **new connector + types** |
| Find values (incl. `$True`) | `flow-values.sh [filter]` | no |
| Build an element | `python3 flow-build.py value\|macro\|page\|map ...` → `active-development/new/` | no (local) |
| Link elements | `python3 flow-build.py outcome\|bind-page\|bind-value\|unlink --file <json> ...` | no (local) |
| Decision rule / clear values | `flow-build.py outcome ... --if-empty <value>[:<prop>] --true-id <id>`, `flow-build.py clear --file <operator> --value-id <id>` | no (local) |
| Players | `flow-player.sh list\|pull <name>\|push <name> <file>\|copy <src> <new> [--css f]` | push/copy: **yes** |
| Run link | `flow-run-link.sh <flow-id> [--player <name>] [--latest\|--version <id>]` | no |

`<kind>`: `map`, `navigation`, `group` (flow-scoped, need `--flow`) or `page`, `value`, `type`, `service`, `macro` (tenant-wide).

## Typical workflows

**Explain a flow.** `flow-list.sh` → `flow-pull.sh` → `flow-explain.py` → read `EXPLAIN.md`
and answer from it. Surface its Warnings section: dead ends, dangling outcomes, unreachable
elements are usually real bugs.

**Change a flow.** Pull → explain → propose the change in words and get a yes → edit the one
JSON file in `active-development/` → `flow-element-push.sh` → confirm with the user → repeat.
When the user is happy: `flow-snapshot.sh` and give them the version id to test in their player.

**Build a new screen.** Read `references/guides/building.md` first. Bottom-up: values →
page (bound to the values) → map element showing the page → outcomes in and out. Push each one;
the push writes the new id back into the local file, so use it in the next step. Then pull,
explain, check Warnings, snapshot, and give the user a run link to test.

**Connect an outside system (e.g. Salesforce via Boomi).** Integration first: build and deploy a
Boomi Flow Service (Boomi Companion does this). Then `flow-service-install.sh` with
`https://<runtime-host>/fs/<basePath>`; it shows the discovered actions and types before saving.
Use the installed type id for list/object values. Message steps call the actions; their inputs
must reference values (use `--fixed` values for constant text).

**Customise the look.** Copy a player (`flow-player.sh copy default "<Team> Player" --css
overrides.css`), never edit the default. Test with `flow-run-link.sh --player`.

**Before larger changes,** run `flow-export.sh` so there is a full restore point.

**Remember:** pages and values are shared across flows in the tenant. Before editing one,
check whether other flows use it (ask the user, or check dependents in the Flow UI).

## References — read before writing JSON

- `references/FLOW_THINKING.md` — how Flow is built: map, outcomes, state, values, pages, services. **Read first.**
- `references/guides/draw_api_reference.md` — endpoints the scripts use, element shapes, editing tokens.
- `references/guides/building.md` — build order, page spec format, linking recipes, players, naming. **Read before creating anything.**
- `references/guides/lessons_learned.md` — page behaviour, save semantics, conditions, macros and other traps.
