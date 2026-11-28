#!/usr/bin/env bash
# Players are the HTML pages that render flows in the browser.
# Usage:
#   flow-player.sh list
#   flow-player.sh pull <name>                    -> active-development/players/<name>.html
#   flow-player.sh push <name> <file.html> [--yes] (backs up the server copy, shows a diff, asks)
#   flow-player.sh copy <source> <new-name> [--css <file.css>] [--yes]
#        copies a player under a new name, optionally injecting extra CSS before </head>.
#        Prefer copy + small CSS overrides over editing the default player.
source "$(dirname "$0")/flow-common.sh"
require_tools curl jq diff; load_env
cmd="${1:?list|pull|push|copy}"; shift
PDIR="$WORK_DIR/players"
ppath() { echo "/$FLOW_TENANT_ID/play/$(jq -rn --arg n "$1" '$n|@uri')"; }

get_player() { # prints HTML; unwraps a JSON string response if the API returns one
  local raw; raw="$(flow_api GET "$(ppath "$1")")"
  if jq -e 'type == "string"' <<<"$raw" >/dev/null 2>&1; then jq -r '.' <<<"$raw"; else printf '%s' "$raw"; fi
}

exists() { flow_api GET "/$FLOW_TENANT_ID/player" | jq -e --arg n "$1" 'any(.[]; . == $n or .name? == $n)' >/dev/null; }

# Compare two HTML texts ignoring trailing newlines (command substitution strips them).
same_html() { [[ "$(cat "$1")" == "$(cat "$2")" ]]; }

confirm() { (( yes )) && return 0; read -r -p "$1 [y/N] " ans; [[ "$ans" == [yY] ]]; }

put_player() { # name file
  local name="$1" file="$2"
  if exists "$name"; then
    local bdir="$WORK_DIR/.backups/$(date -u +%Y%m%dT%H%M%SZ)"; mkdir -p "$bdir"
    get_player "$name" > "$bdir/player-$name.html"
    echo "Backup of current player: $bdir/player-$name.html"
    if same_html "$bdir/player-$name.html" "$file"; then echo "No changes. Nothing to push."; return 0; fi
    diff -u "$bdir/player-$name.html" "$file" | sed -n '3,120p' || true
    confirm "Overwrite player '$name'? Every flow run with this player changes." || { echo "Cancelled."; exit 1; }
  else
    confirm "Create new player '$name'?" || { echo "Cancelled."; exit 1; }
  fi
  flow_api POST "$(ppath "$name")" "$file" "text/plain" >/dev/null
  if same_html <(get_player "$name") "$file"; then echo "OK: player '$name' saved and read back identical."
  else echo "WARNING: player '$name' saved, but the read-back differs. Check it in the browser."; fi
}

yes=0
case "$cmd" in
  list) flow_api GET "/$FLOW_TENANT_ID/player" | jq -r '.[] | (.name? // .)' ;;
  pull)
    name="${1:?player name}"; mkdir -p "$PDIR"; get_player "$name" > "$PDIR/$name.html"
    echo "Pulled player '$name' -> $PDIR/$name.html" ;;
  push)
    name="${1:?player name}"; file="${2:?html file}"; [[ "${3:-}" == "--yes" ]] && yes=1
    [[ -f "$file" ]] || die "no such file: $file"; put_player "$name" "$file" ;;
  copy)
    src="${1:?source player}"; new="${2:?new player name}"; shift 2; css=""
    while [[ $# -gt 0 ]]; do case "$1" in --css) css="$2"; shift 2;; --yes) yes=1; shift;; *) die "unknown arg $1";; esac; done
    [[ "$src" != "$new" ]] || die "new name must differ from the source"
    exists "$new" && die "player '$new' already exists; use push to change it"
    mkdir -p "$PDIR"; get_player "$src" > "$PDIR/$new.html"
    if [[ -n "$css" ]]; then
      [[ -f "$css" ]] || die "no such css file: $css"
      grep -qi '</head>' "$PDIR/$new.html" || die "source player has no </head> to inject CSS before"
      python3 - "$PDIR/$new.html" "$css" <<'PY'
import sys, re
html_path, css_path = sys.argv[1], sys.argv[2]
html = open(html_path).read(); css = open(css_path).read()
block = f'<style id="player-overrides">\n{css}\n</style>\n'
html = re.sub(r'</head>', lambda m: block + m.group(0), html, count=1, flags=re.I)
open(html_path, 'w').write(html)
PY
      echo "Injected $(wc -l < "$css") lines of CSS from $css"
    fi
    put_player "$new" "$PDIR/$new.html" ;;
  *) die "unknown command $cmd (list|pull|push|copy)";;
esac
