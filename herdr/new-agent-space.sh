#!/bin/bash
# New herdr workspace with N tabs, each running `claude`.
# Usage: new-agent-space.sh [N] [label]   (defaults: 4, "agents")
set -e
N=${1:-4}; LABEL=${2:-agents}
pid(){ python3 -c "import sys,json;print(json.load(sys.stdin)['result']['root_pane']['pane_id'])"; }

P=$(herdr workspace create --label "$LABEL" --focus | pid)
WS=${P%%:*}
herdr pane run "$P" claude
for i in $(seq 2 "$N"); do
  P=$(herdr tab create --workspace "$WS" --no-focus | pid)
  herdr pane run "$P" claude
done
echo "created workspace $WS with $N claude tabs"
