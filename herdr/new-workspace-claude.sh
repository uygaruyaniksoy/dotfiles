#!/bin/bash
# Create a new herdr workspace and auto-launch claude (the `c` alias:
# `claude --dangerously-skip-permissions`) in its root pane.
# Bound to ctrl+b n via config.toml.
set -e
pid(){ python3 -c "import sys,json;print(json.load(sys.stdin)['result']['root_pane']['pane_id'])"; }
# Open in ~/workspace (not ~): Claude Code only persists folder-trust per
# project subdirectory, never for the home dir — launching here means you
# accept the trust prompt once and never again.
P=$(herdr workspace create --focus --cwd ~/workspace | pid)
herdr pane run "$P" claude --dangerously-skip-permissions
