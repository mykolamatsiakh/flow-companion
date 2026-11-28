# Changelog

## 0.3.0 — 2026-11-28
First live run, on a real tenant: a migration review app reading Salesforce through Boomi.
- New: `flow-service-install.sh` (discover, confirm, save, install a connector; credentials from .env).
- New: `flow-values.sh` (find values, including `$True` for rules).
- Builder: tables with data source and columns, fields bound to a property, fixed values,
  decision rules (`--if-empty`), clear operations, one root container per page, unlabeled text blocks.
- `flow-create.sh` sends run authorization (required by the API).
- `flow-run-link.sh`: tenant host (`FLOW_PLAYER_HOST`), theme player path, `FLOW_ENVIRONMENT_ID`.
- Push read-back compares only what was sent (Flow adds audit fields and its own nested ids).
- Lessons learned and building guide updated; tests: 84 checks.

## 0.2.0 — 2026-11-28
- Build: `flow-build.py` creates values, macros, pages (from a JSON spec) and map elements.
- Link: outcomes with save/partial/no-save, page on a step, component-to-value bindings, unlink.
- `flow-create.sh` for new flows (refuses duplicate names).
- `flow-player.sh`: list, pull, push, and copy players with injected CSS overrides.
- `flow-run-link.sh` (incl. latest snapshot) and `flow-export.sh` restore points.
- Push writes the server id back into newly created elements.
- Name checks: placeholders and `FLOW_NAME_DENYLIST`.
- Docs: `building.md`; tests now cover build, link, players, run links and export (60 checks).

## 0.1.0 — 2026-11-28
First public draft.
- Scripts: env check, list, pull, explain, element get/push, snapshot, versions.
- Safe push: server backup, diff, confirmation, read-back verification.
- References: Flow mental model, Draw API reference, lessons learned.
- Offline test suite with a mock Flow API and a sample flow.
