# Roadmap

## v0.1 — read, explain, edit safely
- [x] Env check and connection test
- [x] List and pull flows (map, navigation, pages)
- [x] Explain: Mermaid map, steps, pages, structural warnings
- [x] Get and push single elements with backup, diff, confirmation and read-back
- [x] Snapshot, list and diff versions
- [x] Offline test suite with a mock API

## v0.2 — build and link (this release)
- [x] Create flows, values, macros, pages (from a spec) and map elements
- [x] Link: outcomes (save / partial / no-save), page on a step, component bindings, unlink
- [x] Players: list, pull, push, copy with CSS overrides
- [x] Run links for testing snapshots; package export as restore points
- [x] Name checks: placeholders and a team denylist

## v0.3 — deeper building
- [ ] Operators, decision comparisons and page conditions from small specs
- [ ] Pull values and types referenced by pages and operators
- [ ] Dependents check before editing shared pages, values and types
- [ ] Types and list/object values end to end

## v0.4 — integrate
- [ ] Wire a flow to a Boomi Integration flow service (types and actions)
- [ ] Work alongside Boomi Companion's `bc-integration` for end-to-end app + integration builds

## v0.5 — run and release (with explicit human gates)
- [ ] Start a run and read its state, for testing
- [ ] Activate a snapshot and release to an environment, each behind an explicit confirmation
- [ ] Optional thin MCP server for runtime tools
