# Lessons learned on real Flow projects

Generic behaviour of Boomi Flow found while building production apps. Each one cost real
time to discover. Check these before you blame your own JSON.

## Pages and components

- **Disabled or hidden inputs post blank on save and wipe their bound values.** Never disable a
  container that holds data the user already entered. Disable only the action row (buttons).
- **Editable select bound to the real value causes surprises.** Bind the select to a separate
  input value, then copy it to the real value in an operator at the "check" step.
- **Components and containers in one parent share order numbers.** On a tie, the container comes
  first. Renumber deliberately when you add components.
- **The player ignores `autocomplete` attributes.** Popups on entry fields are usually the
  browser's own autofill, not your page.
- **Custom player CSS can make dialogs transparent** (e.g. CSS that sets `.flow` / `.container`
  backgrounds to transparent). Use a player copy with solid dialog backgrounds.

## Page rules (conditions)

- **A page condition applies the inverse of its operations when it is false.** Don't add mirror
  conditions for the "else" case; you will fight yourself.
- **To re-evaluate live while the user types,** the rule must reference the page component
  (page object reference, metadata type VALUE), not only the bound value.
- **A condition's VALUE operation does not fill text inputs.** Set the value in an operator instead.

## Saving and outcomes

- **SAVE validates required fields; PARTIAL_SAVE doesn't.** Use PARTIAL_SAVE plus a decision for
  "check"/"lookup" buttons that must work before the form is complete.
- An outcome on a page with no `nextMapElementId` breaks the run when clicked. Explain flags it.

## Values, state and macros

- **`$State` has no "now".** Use the state's date-modified property for "today".
- In macros use `getPropertyNumberValue` for numbers and `getPropertyStringValue` for strings;
  `state.setArray` and `setContentValue` work for writing back.
- Pages and values are shared across the tenant. Renaming one renames it everywhere.

## Working through the API

- **GET → edit → POST → read back.** Always post the full element you got back, changed in one
  place. Read it back: Flow can normalise or drop fields silently.
- **Snapshot before risky changes,** so you can revert the draft to a known version.
- Keep a dump of every element you change (the push script saves backups automatically).
