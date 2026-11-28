# Building and linking

How to create elements and wire them together with `flow-build.py` and the push script.
The pattern never changes: **build JSON locally → push → the new id is written back into the
file → use that id in the next link.**

## Build order for a new screen

Dependencies flow one way, so build bottom-up:

1. **Values** the page will show or collect (`value`). Lists and objects need a type first.
2. **Macros**, if values need computing (`macro`).
3. **Page** with components bound to those values (`page`).
4. **Map element** that shows the page (`map --kind input --page-id ...`), pushed with `--flow`.
5. **Outcomes** that connect it to the rest of the flow (`outcome`), on both the new element
   and whatever leads into it.
6. Pull and explain again: the Warnings section should not list your new element.
7. Snapshot, then test with a run link before anything is activated.

## Page spec

`flow-build.py page --name "Review Expense" --spec spec.json`

```json
{
  "containers": [
    {
      "name": "Main",
      "layout": "vertical",
      "components": [
        {"name": "Amount", "type": "number", "label": "Amount", "required": true, "value_id": "<value id>"},
        {"name": "Notes", "type": "textarea", "hint": "Optional"}
      ],
      "containers": [
        {"name": "Details", "layout": "horizontal", "components": []}
      ]
    },
    {"name": "Actions", "layout": "horizontal"}
  ]
}
```

- `layout`: `vertical`, `horizontal`, `inline`, `group`.
- Component `type`: `input`, `number`, `textarea`, `select`, `checkbox`, `date`, `table`,
  `presentation`, `radio`, `toggle`, `files`, `chart`.
- Child containers come before components in a parent, because they share order numbers.
- Leave `value_id` out to bind later with `bind-value`.
- Selects and tables also need a data source (a list value or service). Set that in the Flow UI
  or by editing the pulled page JSON; the builder does not guess it.

## Connectors, tables and details

1. Install the connector: `flow-service-install.sh "Salesforce Accounts" https://<host>/fs/<basePath>`.
   Note the type id it prints.
2. A list value of that type (`value --type list --type-element-id <type>`) and an object value for
   the picked row (`value --type object --type-element-id <type>`).
3. A message step with the action that fills the list (output → list value).
4. A table: `{"type":"table","data_value_id":"<list>","value_id":"<row>","columns":[{"property_id":"<prop>","label":"Name"}]}`.
   Property ids: GET the type (`flow-element-get.sh type <id>`).
5. Detail fields: `{"type":"input","value_id":"<row>","property_id":"<prop>","editable":false}`.

## Decisions and clearing

- Guard a step: decision with `outcome --if-empty <row value>:<id property> --true-id <$True id>`
  back to the list, and a plain outcome (the default) forward. Rule outcomes are sorted first.
- After a save, an operator built with `clear --value-id <row> --value-id <note>` resets the form.

## Linking recipes

| Goal | Command |
|---|---|
| Button on a page that saves and moves on | `outcome --file A.json --to <B id> --label "Submit" --save save` |
| "Check"/"Look up" button before the form is complete | `outcome ... --save partial` (then a decision) |
| Back/Cancel without validating | `outcome ... --save none` |
| Show a different page at a step | `bind-page --file step.json --page-id <id>` |
| Bind a component to a value | `bind-value --file page.json --component Amount --value-id <id>` |
| Remove a wrong arrow | `unlink --file A.json --outcome "Old label"` |

Each one changes a **local file**. Push it with `flow-element-push.sh` to apply it, and push the
map element **that owns the outcome** (the source), not the target.

## Players

The player is the HTML page that renders flows. Treat it like shared infrastructure.

- **Don't edit the default player.** Copy it and override:
  `flow-player.sh copy default "Team Player" --css overrides.css`
- Keep overrides small and scoped. A classic fix: some custom themes make `.flow` or
  `.container` transparent, which also makes modal dialogs see-through. Give dialogs a solid
  background in the override CSS.
- Changing a player changes every flow opened with it. The push script backs up and asks first.
- Test with a run link: `flow-run-link.sh <flow-id> --player "Team Player" --latest`

## Naming

Use the names the team will see and search for: "Review Expense", not "page2" or "test".
`flow-build.py` refuses obvious placeholders, and anything listed in `FLOW_NAME_DENYLIST` (set it
in `.env`, comma-separated) for words a team never wants in element names.

## Not built by the builder (yet)

Operators (value assignments), decision comparisons, message actions (service calls) and page
conditions have rich, version-specific shapes. Copy one that works from a pulled flow, change it,
and push. Never write them from memory.
