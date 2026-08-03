#!/bin/bash
# Agent -> herdr labels bridge: renames herdr tab/workspace to the session title.
# Supports both Claude Code (UserPromptSubmit hook via stdin) and OpenCode (auto-detected).
#
# Claude Code mode (existing):
#   Wired as a UserPromptSubmit hook in ~/.claude/settings.json.
#   Reads aiTitle from the transcript file, falls back to keyword extraction.
#
# OpenCode mode (new):
#   Auto-detected when OPENCODE=1 env var is present.
#   Polls `opencode session list` for the current session title.
#
# MUST print nothing to stdout (hook stdout is injected into context).

command -v herdr >/dev/null 2>&1 || exit 0
[ -z "$HERDR_ENV$HERDR_PANE_ID" ] && exit 0

pane_json=$(herdr pane current 2>/dev/null)
[ -z "$pane_json" ] && exit 0

{ IFS= read -r pane_id; IFS= read -r tab_id; IFS= read -r ws_id; } < <(
  python3 - "$pane_json" <<'PY'
import sys, json
p = json.loads(sys.argv[1])["result"]["pane"]
print(p.get("pane_id", "")); print(p.get("tab_id", "")); print(p.get("workspace_id", ""))
PY
)

summary=""

if [ -n "$OPENCODE" ] && command -v opencode >/dev/null 2>&1; then
  # --- OpenCode mode ---
  cwd=$(echo "$pane_json" | python3 -c "import sys,json;print(json.load(sys.stdin)['result']['pane'].get('cwd',''))")
  oc_sessions=$(opencode session list --format json 2>/dev/null)
  if [ -n "$oc_sessions" ]; then
    summary=$(python3 - "$cwd" "$oc_sessions" <<'PY'
import sys, json
cwd = sys.argv[1]
sessions = json.loads(sys.argv[2])
for s in sessions:
    d = s.get("directory", "")
    if d and (cwd == d or cwd.startswith(d.rstrip("/") + "/")):
        title = s.get("title", "").strip()
        if title and not title.startswith("New session"):
            print(title[:48] if len(title) <= 48 else title[:47].rstrip() + "…")
            sys.exit(0)
if sessions:
    title = sessions[0].get("title", "").strip()
    if title:
        print(title[:48] if len(title) <= 48 else title[:47].rstrip() + "…")
PY
)
  fi
else
  # --- Claude Code mode (stdin hook) ---
  input=$(cat)
  [ -z "$input" ] && exit 0

  { IFS= read -r summary; } < <(
  python3 - "$pane_json" "$input" <<'PY'
import sys, json, re
pane = json.loads(sys.argv[1])["result"]["pane"]

try:
    hook = json.loads(sys.argv[2])
except Exception:
    hook = {}
prompt = " ".join((hook.get("prompt") or "").strip().split())

low = prompt.lower()
skip = (
    not prompt
    or prompt.startswith("<")
    or low.startswith(("caveat:", "[request interrupted"))
    or bool(re.fullmatch(r"[0-9a-f-]{6,}", low))
)
if skip:
    print(""); sys.exit(0)

ai_title = ""
tp = hook.get("transcript_path") or ""
if tp:
    try:
        with open(tp) as fh:
            for line in fh:
                if '"aiTitle"' not in line:
                    continue
                try:
                    o = json.loads(line)
                except Exception:
                    continue
                t = (o.get("aiTitle") or "").strip()
                if t:
                    ai_title = t
    except Exception:
        ai_title = ""

if ai_title:
    summary = ai_title if len(ai_title) <= 48 else ai_title[:47].rstrip() + "…"
else:
    STOP = set("""a an the to of and or but in on at for with is are was were be been am do does did
can could would should will shall may might must i we you he she it they them us my me our your
his her its this that these those there here so just okay ok maybe please all some any about into
from as if then than not no yes get got make made lets let want need also very really uh um like""".split())
    words = re.findall(r"[A-Za-z0-9]+", prompt)
    keys = [w for w in words if w.lower() not in STOP and len(w) > 1][:3] or words[:3]
    summary = " ".join(w.capitalize() for w in keys)

print(summary)
PY
  )
fi

[ -z "$summary" ] && exit 0

[ -n "$tab_id" ] && herdr tab rename "$tab_id" "$summary" >/dev/null 2>&1

if [ -n "$ws_id" ]; then
  tabs=$(herdr tab list --workspace "$ws_id" 2>/dev/null | python3 -c "import sys,json;print(len(json.load(sys.stdin)['result']['tabs']))" 2>/dev/null)
  [ "$tabs" = "1" ] && herdr workspace rename "$ws_id" "$summary" >/dev/null 2>&1
fi

exit 0
