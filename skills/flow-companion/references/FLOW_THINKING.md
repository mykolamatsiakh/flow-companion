# Thinking in Boomi Flow

Read this before changing anything. Flow looks like a diagram tool, but it is a state machine
with a shared data model, and most mistakes come from treating it like a page builder.

## The pieces

| Piece | What it is | Scope |
|---|---|---|
| **Flow** | The app. Has a draft (editable) and snapshots (immutable versions). | tenant |
| **Map element** | A box on the canvas: start, input/step (shows a page), decision, operator, message (calls a service), database load/save/delete, subflow, return. | one flow |
| **Outcome** | An arrow out of a map element. On a page it is usually a button; on a decision it is a branch with comparison rules. | one map element |
| **Page** | The layout a user sees at an input/step element: containers and components, with rules (conditions). | **tenant-wide, shared** |
| **Value** | A variable: string, number, boolean, datetime, object or list of a **type**. | **tenant-wide, shared** |
| **Type** | A data structure (properties), often bound to a service. | tenant-wide |
| **Service** | A connector to the outside world, e.g. a Boomi Integration flow service. Provides actions (called by message elements) and types. | tenant-wide |
| **Macro** | JavaScript run inside the flow to compute values. | tenant-wide |
| **Navigation** | Menu shown by the player across pages. | one flow |
| **Player / theme** | The HTML shell that renders the flow in a browser. | tenant |

## How a run works

1. A user starts the flow in a player. Flow creates a **state** for the run.
2. Execution moves from map element to map element along outcomes.
3. At an input/step element Flow renders the page and **waits** for the user to pick an outcome.
4. Operators set values, decisions choose a branch, message elements call services. All of them read and write **state values**.
5. Values are the only memory. A page component is just a window onto a value.

So: **to change what the app does, change the map and its operations; to change what it shows, change the page; to change the data, change values and types.**

## Rules of thumb

- **Shared means shared.** Editing a page, value or type changes every flow that uses it. Check dependents first.
- **Outcomes are the control flow.** An element with no outcomes ends the run there. An outcome without a target breaks the flow when clicked. `flow-explain.py` flags both.
- **Drafts vs versions.** Every edit goes to the draft. Users only see a version once it is snapshotted *and* activated (or released to an environment). Test a snapshot in the player before activating.
- **Bind, don't hardcode.** Dropdown and list data should come from values filled by services, not literal options, unless the list is truly fixed.
- **One element, one change, one read-back.** The Draw API accepts large JSON documents, and a small mistake in one field can silently reset another. Push small, verify, repeat.
