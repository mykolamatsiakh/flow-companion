#!/usr/bin/env bash
# Offline test suite: no tenant needed. Uses tests/mock-bin/curl and the expense-approval fixture.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
S="$ROOT/skills/flow-companion/scripts"
FX_SRC="$ROOT/tests/fixtures/expense-approval"
pass=0; fail=0
ok()  { echo "  PASS $1"; pass=$((pass+1)); }
bad() { echo "  FAIL $1"; fail=$((fail+1)); }
check() { if eval "$2"; then ok "$1"; else bad "$1"; fi; }

echo "1. Script syntax"
for f in "$S"/*.sh; do check "bash -n $(basename "$f")" "bash -n '$f'"; done
check "python compiles" "python3 -m py_compile '$S/flow-explain.py'"

WS="$(mktemp -d)"; trap 'rm -rf "$WS"' EXIT
cp -r "$FX_SRC" "$WS/fx"; rm -f "$WS/fx/EXPLAIN.md"
export PATH="$ROOT/tests/mock-bin:$PATH" MOCK_FIXTURE="$WS/fx" MOCK_LOG="$WS/calls.log"
cd "$WS"; : > calls.log

echo "2. Env handling"
check "missing .env is refused" "! bash '$S/flow-env-check.sh' 2>/dev/null"
printf 'FLOW_API_KEY=wrong\nFLOW_TENANT_ID=t1\nFLOW_BASE_URL=https://flow.example.test\n' > .env
badout="$(bash "$S/flow-env-check.sh" --test-connection 2>&1 || true)"
check "bad key stops with an auth error" "grep -q 'Stop and fix credentials' <<<\"\$badout\""
check "bad key: no retries after 401" "[[ \$(wc -l < calls.log) -eq 0 ]]"
printf 'FLOW_API_KEY=test-key\nFLOW_TENANT_ID=t1\nFLOW_BASE_URL=https://flow.example.test\n' > .env
check "connection test lists 1 flow" "bash '$S/flow-env-check.sh' --test-connection | grep -q '1 flow'"
check "key never echoed" "! bash '$S/flow-env-check.sh' --test-connection 2>&1 | grep -q test-key"

echo "3. List and pull"
check "list finds the flow" "bash '$S/flow-list.sh' expense | grep -q 'Expense Approval'"
bash "$S/flow-pull.sh" f0000000-0000-0000-0000-000000000001 >/dev/null
D="active-development/flows/expense-approval"
check "pull wrote 8 map elements" "[[ \$(ls $D/map | wc -l) -eq 8 ]]"
check "pull wrote 2 pages" "[[ \$(ls $D/page | wc -l) -eq 2 ]]"
check "editing token not saved" "! grep -q tok123 $D/flow.json"

echo "4. Explain"
python3 "$S/flow-explain.py" "$D" >/dev/null
check "mermaid diagram present" "grep -q 'flowchart TD' $D/EXPLAIN.md"
check "dangling outcome flagged" "grep -q 'points to a missing element' $D/EXPLAIN.md"
check "dead end flagged" "grep -q 'Old confirmation.*no outcomes' $D/EXPLAIN.md"
check "unreachable flagged" "grep -q 'not reachable from the start' $D/EXPLAIN.md"
check "steps in flow order (Start first)" "grep -A2 '^|---|---|---|---|' $D/EXPLAIN.md | sed -n 2p | grep -q '^| Start '"

echo "5. Safe push"
F="$D/map/m-auto.json"
check "unchanged element is not pushed" "bash '$S/flow-element-push.sh' map $F --flow f0000000-0000-0000-0000-000000000001 --yes | grep -q 'Nothing to push'"
check "no POST was made" "! grep -q '^POST .*/element/map' calls.log"
jq '.developerName = "Auto approve (under 1000)"' "$F" > tmp && mv tmp "$F"
out="$(bash "$S/flow-element-push.sh" map "$F" --flow f0000000-0000-0000-0000-000000000001 --yes)"
check "change shown in diff" "grep -q 'Auto approve (under 1000)' <<<\"\$out\""
check "push read back identical" "grep -q 'read back identical' <<<\"\$out\""
check "backup written" "ls active-development/.backups/*/map-m-auto.json >/dev/null 2>&1"
jq '.developerName = "Begin"' "$D/map/m-start.json" > tmp && mv tmp "$D/map/m-start.json"
posts_before="$(grep -c '^POST .*/element/map' calls.log || true)"
check "declined confirmation exits non-zero" "! bash '$S/flow-element-push.sh' map $D/map/m-start.json --flow f0000000-0000-0000-0000-000000000001 <<<'n' >/dev/null 2>&1"
check "declined confirmation makes no POST" "[[ \$(grep -c '^POST .*/element/map' calls.log || true) -eq $posts_before ]]"

echo "6. Snapshot"
check "snapshot returns version" "bash '$S/flow-snapshot.sh' f0000000-0000-0000-0000-000000000001 'test' | grep -q 'version v2'"

echo "7. Build and link"
B="python3 $S/flow-build.py"
FID=f0000000-0000-0000-0000-000000000001
$B value --name "Expense Amount" --type number >/dev/null
VF=active-development/new/value-expense-amount.json
check "value JSON built" "jq -e '.contentType == \"ContentNumber\" and .id == null' $VF >/dev/null"
bash "$S/flow-element-push.sh" value $VF --yes >/dev/null
VID="$(jq -r .id $VF)"
check "created value id written back" "[[ -n '$VID' && '$VID' != null ]]"
check "object value without type is refused" "! $B value --name 'Expense Lines' --type list 2>/dev/null"
cat > spec.json <<EOF
{"containers":[{"name":"Main","components":[
  {"name":"Amount","type":"number","label":"Amount","required":true,"value_id":"$VID"},
  {"name":"Notes","type":"textarea"}]},
 {"name":"Actions","layout":"horizontal"}]}
EOF
$B page --name "Review Expense" --spec spec.json >/dev/null
PF=active-development/new/page-review-expense.json
check "page has 2 containers, 2 components" "jq -e '(.pageContainers|length)==2 and (.pageComponents|length)==2' $PF >/dev/null"
check "component bound to the value" "jq -e --arg v '$VID' '.pageComponents[0].valueElementValueBindingReferenceId.id == \$v' $PF >/dev/null"
bash "$S/flow-element-push.sh" page $PF --yes >/dev/null
PID="$(jq -r .id $PF)"
$B bind-value --file $PF --component Notes --value-id "$VID" >/dev/null
check "bind-value sets the binding" "jq -e '.pageComponents[1].valueElementValueBindingReferenceId.id != null' $PF >/dev/null"
check "input map element needs a page" "! $B map --name 'Review' --kind input 2>/dev/null"
$B map --name "Review expense" --kind input --page-id "$PID" --x 400 --y 200 >/dev/null
MF=active-development/new/map-review-expense.json
bash "$S/flow-element-push.sh" map $MF --flow $FID --yes >/dev/null
MID="$(jq -r .id $MF)"
check "map element created" "[[ -n '$MID' && '$MID' != null ]]"
SUB="$D/map/m-submit.json"
$B outcome --file $SUB --to "$MID" --label "Review" --save partial >/dev/null
check "outcome added with PARTIAL_SAVE" "jq -e --arg m '$MID' 'any(.outcomes[]; .nextMapElementId==\$m and .pageActionBindingType==\"PARTIAL_SAVE\")' $SUB >/dev/null"
check "duplicate outcome label refused" "! $B outcome --file $SUB --to '$MID' --label Review 2>/dev/null"
out="$(bash "$S/flow-element-push.sh" map $SUB --flow $FID --yes)"
check "linked element pushed" "grep -q 'read back identical' <<<\"\$out\""
$B unlink --file $SUB --outcome Review >/dev/null
check "unlink removes the outcome" "! jq -e 'any(.outcomes[]; .label==\"Review\")' $SUB >/dev/null"
echo 'return "ok";' > m.js; $B macro --name "Format Amount" --code-file m.js >/dev/null
check "macro built" "jq -e '.code | contains(\"ok\")' active-development/new/macro-format-amount.json >/dev/null"
check "placeholder name refused" "! $B value --name 'tmp' --type string 2>/dev/null"
check "denylisted word refused" "! FLOW_NAME_DENYLIST=Robot $B value --name 'Robot Amount' --type string 2>/dev/null"

echo "8. Create flow"
check "duplicate flow name refused" "! bash '$S/flow-create.sh' 'Expense Approval' --yes >/dev/null 2>&1"
check "new flow created" "bash '$S/flow-create.sh' 'Travel Request' 'Trips' --yes | grep -q \"Created flow 'Travel Request'\""

echo "9. Players, run links, export"
check "player list has default" "bash '$S/flow-player.sh' list | grep -qx default"
printf '.modal-content { background: #fff; }\n' > solid.css
out="$(bash "$S/flow-player.sh" copy default TeamPlayer --css solid.css --yes)"
check "player copied with CSS" "grep -q 'read back identical' <<<\"\$out\""
bash "$S/flow-player.sh" pull TeamPlayer >/dev/null
check "CSS injected before </head>" "grep -B1 -i '</head>' active-development/players/TeamPlayer.html | grep -q '</style>'"
check "copy onto existing player refused" "! bash '$S/flow-player.sh' copy default TeamPlayer --yes >/dev/null 2>&1"
check "unchanged player not pushed" "bash '$S/flow-player.sh' push TeamPlayer active-development/players/TeamPlayer.html --yes | grep -q 'Nothing to push'"
check "declined player overwrite cancels" "! (sed 's/Flow/App/' active-development/players/TeamPlayer.html > p2.html; bash '$S/flow-player.sh' push TeamPlayer p2.html <<<'n' >/dev/null 2>&1)"
link="$(bash "$S/flow-run-link.sh" $FID --player TeamPlayer --latest)"
check "run link uses latest snapshot" "grep -q 'flow-version-id=v2' <<<\"\$link\" && grep -q '/t1/play/TeamPlayer?flow-id=' <<<\"\$link\""
bash "$S/flow-export.sh" $FID >/dev/null
check "package exported" "ls active-development/packages/expense-approval-latest-*.json >/dev/null 2>&1"

echo; echo "$pass passed, $fail failed"
(( fail == 0 ))
