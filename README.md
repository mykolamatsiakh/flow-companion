# Flow Companion

[![Version](https://img.shields.io/badge/version-0.3.0-blue)](CHANGELOG.md)
[![License: BSD-2-Clause](https://img.shields.io/badge/license-BSD--2--Clause-green)](LICENSE)
[![Agent Skill](https://img.shields.io/badge/Agent%20Skill-Boomi%20Flow-6f42c1)](skills/flow-companion/SKILL.md)
[![Tests](https://img.shields.io/badge/offline%20tests-84%20passing-brightgreen)](tests/run.sh)

**An open-source Agent Skill that teaches AI agents to work with Boomi Flow.**

Ask your agent to explain a flow, add a step, connect Salesforce through Boomi, or test a snapshot.
It works through the Flow APIs with a backup, a diff and your confirmation before every change.

[Boomi Companion](https://github.com/OfficialBoomi/boomi-companion) gives agents deep knowledge of
Boomi Integration, EDI, Event Streams and Data Hub, but it doesn't cover Flow yet. Flow Companion
fills that gap in the same format, so it installs and behaves the same way.

> Community project. Not affiliated with or endorsed by Boomi.

## What it does (v0.3)

- **Explain any flow.** Pull a flow and get a Mermaid map, a step table, page contents, and
  warnings for dead ends, dangling outcomes and unreachable elements.
- **Edit safely.** Change one element at a time. Every push backs up the server copy, shows a
  diff, asks for confirmation, and reads the result back.
- **Build.** Create flows, values, macros, pages (from a short JSON spec) and map elements.
- **Link.** Add or remove outcomes, put a page on a step, bind components to values. Created
  elements get their server id written back, so the next link can use it.
- **Connect systems.** Install a connector such as a Boomi Integration Flow Service in one command:
  it shows the discovered actions and types first, then installs them. Tested end to end: Salesforce
  Accounts listed in a Flow table and reviews written back through Boomi.
- **Decisions.** "Is empty" rules and operators that clear values, the usual guard-and-reset pattern.
- **Players.** List, pull and update players, or copy one under a new name with your own CSS
  overrides. Generate run links to test a snapshot in a player before anyone activates it.
- **Version.** Snapshot the draft, list or diff versions, and export full packages as restore points.
- **Know the traps.** Reference docs cover how Flow really behaves: shared pages and values, save
  semantics, page rules, macros.

Activation, release and deletes are deliberately **not** automated. Those stay with a human.

## Proven on a real tenant

v0.3 was built and tested end to end on a live Flow tenant with a **Migration Review** app:
the agent installed a Boomi Flow Service, built the pages, table, decisions and save steps,
and the app lists Salesforce Accounts and writes "Verified" / "Needs fix" reviews back through
Boomi. Every problem it hit is now in [lessons learned](skills/flow-companion/references/guides/lessons_learned.md).

## Example

```text
You:   Add a review step after "Submit expense" with the amount and a notes field.
Agent: [flow-build.py value → push → flow-build.py page (bound) → push
        → flow-build.py map --kind input → push → flow-build.py outcome → push]
       Done in the draft: new "Review Expense" page and step, linked from "Submit".
       Snapshot v12 is ready to test: https://flow.boomi.com/<tenant>/play/default?flow-id=…
```

```text
You:   Explain the Expense Approval flow and tell me if anything looks broken.
Agent: [flow-list.sh → flow-pull.sh → flow-explain.py]
       It has 8 elements and 2 pages. Three problems:
       - The "Reject" button on Manager approval points to an element that no longer exists.
       - "Old confirmation" is never reached and has no outcomes, so it's safe to remove.
       ...
```

## Install

**As a plugin (Claude Code):**

```
/plugin marketplace add mykolamatsiakh/flow-companion
/plugin install flow-companion@flow-companion
```

**As a standalone skill (any Agent Skills-compatible agent: Codex, Copilot, Cursor and others):**
copy `skills/flow-companion/` into your agent's skills directory (for example `.agents/skills/`).

Requirements: `bash`, `curl`, `jq`, `python3`.

## Setup

In your project workspace:

```bash
cp .env.example .env     # then fill in FLOW_API_KEY and FLOW_TENANT_ID yourself
bash <skill-path>/scripts/flow-env-check.sh --test-connection
```

Create an API key in Flow under your user settings. Keys are per tenant. `.env` and pulled flows
(`active-development/`) are git-ignored, because pulled flows can contain customer data.

## Safety model

| Action | Behaviour |
|---|---|
| Read (list, pull, explain, get, versions) | Free |
| Change an element | One at a time: backup, diff, confirm, read back |
| Create (flow, element) | Built locally first; flows and players ask before creating |
| Player change | Backup, diff, confirm, read back. Copy-and-override instead of editing the default |
| Snapshot | Creates a version, never activates it |
| Activate, release, delete | Not automated. Done by a human in Flow |
| Auth failure (401/403) | Stops immediately, no retries |
| API key | Never printed, never on the command line |

## Tests

```bash
bash tests/run.sh
```

The tests run offline against a fake Flow API (`tests/mock-bin/curl`) and a sample flow
fixture: no tenant needed.

## Roadmap

See [docs/ROADMAP.md](docs/ROADMAP.md). Contributions and real-world lessons are welcome: open
an issue or PR.

## Need help?

I offer paid help with Flow Companion and Boomi Flow:

- **Setup** on your tenant, connected to your Boomi runtime and systems
- **Custom Flow apps** built with it, from a spec to a tested snapshot
- **Team training** on using AI agents safely with Boomi Flow and Integration

Contact me on [LinkedIn](https://www.linkedin.com/in/mykola-matsyakh-480343131/).

## Feedback

Using Boomi Flow? Open an issue with what you'd like an agent to do in your flows, or what broke.
A ⭐ helps other Flow developers find it.

## License

BSD-2-Clause, the same as Boomi Companion.
