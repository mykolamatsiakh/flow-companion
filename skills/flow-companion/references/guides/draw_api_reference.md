# Draw API reference (what the scripts use)

Base: `https://flow.boomi.com` (or your regional host, set `FLOW_BASE_URL`).
Full public reference: https://manywho.github.io/docs-api/

## Authentication

Every request sends two headers:

| Header | Value |
|---|---|
| `x-boomi-flow-api-key` | the API key (used instead of an `Authorization` header) |
| `ManyWhoTenant` | the tenant id |

API keys belong to one tenant. Create them in Flow under user settings. The scripts write
these headers to a private temp file and never pass the key on the command line.

## Editing token

Flow-scoped elements (map, navigation, group) live under
`/api/draw/1/flow/{flow}/{editingToken}/element/...`. The token comes from
`GET /api/draw/1/flow/{flow}` (field `editingToken`). Fetch it fresh for each session;
`flow-common.sh` does this for you. It is session state, so `flow-pull.sh` strips it from
saved files.

## Endpoints used

| Script | Method + path |
|---|---|
| list | `GET /api/draw/1/flow` |
| pull | `GET /api/draw/1/flow/{flow}` |
| pull | `GET /api/draw/1/flow/{flow}/{token}/element/map` |
| pull | `GET /api/draw/1/flow/{flow}/{token}/element/navigation` |
| pull, get | `GET /api/draw/1/element/page/{id}` (also `value`, `type`, `service`, `macro`) |
| get | `GET /api/draw/1/flow/{flow}/{token}/element/{map\|navigation\|group}/{id}` |
| push | `POST /api/draw/1/flow/{flow}/{token}/element/{kind}` or `POST /api/draw/1/element/{kind}` — create or update; send the full element with its `id` to update |
| snapshot | `POST /api/draw/1/flow/snap/{flow}` — body is a JSON string (the comment) |
| versions | `GET /api/draw/1/flow/snap/{flow}`, `GET /api/draw/1/flow/snap/{flow}/diff/{before}/{after}` |
| create flow | `POST /api/draw/1/flow` (no id) |
| build: value, page, macro | `POST /api/draw/1/element/{kind}` — null `id` creates, an `id` updates |
| build: map element | `POST /api/draw/1/flow/{flow}/{token}/element/map` |
| export | `GET /api/package/1/flow/{flow}[/{version}]` |
| players | `GET /{tenant}/player` (list), `GET /{tenant}/play/{name}`, `POST /{tenant}/play/{name}` |
| run link | `{host}/{tenant}/play/{player}?flow-id=…&flow-version-id=…&environment-id=…` (no API call) |

## Not wrapped yet (on purpose)

These change what users see, so they stay manual until the safety story is designed:

- Activate a version: `POST /api/draw/1/flow/activation/{flow}/{version}/{isDefault}/{isActivated}`
- Deactivate: `POST /api/draw/1/flow/deactivate/{flow}`
- Revert draft to a version: `POST /api/draw/1/flow/revert/{flow}/{version}`
- Deletes of any kind.

## Verified on a live tenant (v0.3)

| Purpose | Call |
|---|---|
| Discover a connector (no save) | `POST /api/draw/1/element/service/typesAndActions` (service element as body) |
| Save a connector | `POST /api/draw/1/element/service` |
| Install it (types + actions) | `POST /api/draw/1/element/service/install` (saved element, credentials included) |
| Values incl. system ones (`$True`) | `GET /api/draw/1/element/value` |
| Run a snapshot | `{tenant host}/{tenant}/play/theme/{player}?flow-id=…&flow-version-id=…&environment-id=…` |

## Verify on first live run

The offline tests cover the scripts' logic, not Flow's exact payloads. On a sandbox tenant,
confirm these once and note any differences in an issue:

- The player `POST` body format (raw HTML is sent as `text/plain`).
- Page container and component ids: the builder generates UUIDs client-side.
- The minimal body `POST /api/draw/1/flow` accepts for a new flow.

## Element shapes (fields you will touch most)

**Map element:** `id`, `elementType`, `developerName`, `x`, `y`, `pageElementId` (input/step),
`outcomes[]` (`id`, `developerName`, `label`, `nextMapElementId`, `pageActionBindingType`,
`comparison`), `operations[]` (operator), `messageActions[]` (message → service action),
`dataActions[]` (database elements).

**Page:** `id`, `developerName`, `pageContainers[]` (nested), `pageComponents[]`
(`developerName`, `componentType`, `pageContainerDeveloperName`, `order`, `isRequired`,
`isEditable`, `valueElementValueBindingReferenceId`), `pageConditions[]` (rules).

Field names can vary between Flow releases. When unsure, `flow-element-get.sh` the element
and copy its exact shape; never build one from memory.
