#!/bin/bash
# Move all EXISTING herdr claude-agent panes into one new workspace (keeps live sessions).
# Usage: gather-agents.sh [label]   (default label: "agents")
set -e
LABEL=${1:-agents}

# collect all pane ids whose detected agent is claude
PANES=()
while IFS= read -r line; do PANES+=("$line"); done < <(herdr pane list | python3 -c "
import sys,json
for p in json.load(sys.stdin)['result']['panes']:
    if p.get('agent')=='claude': print(p['pane_id'])
")
[ ${#PANES[@]} -eq 0 ] && { echo "no claude panes found"; exit 0; }

# first pane creates the new workspace; capture its id
WS=$(herdr pane move "${PANES[0]}" --new-workspace --label "$LABEL" --focus \
     | python3 -c "import sys,json;print(json.load(sys.stdin)['result']['move_result']['created_workspace']['workspace_id'])")

# rest move in as new tabs
for p in "${PANES[@]:1}"; do
  herdr pane move "$p" --new-tab --workspace "$WS" --no-focus >/dev/null
done
echo "moved ${#PANES[@]} claude agents into workspace $WS"
