#!/bin/bash
# Keeps the kitty config the same on the Mac, the Bazzite PC and GitHub.
# The Mac is the hub (it can push to GitHub). A machine with a git remote named
# "mac" is a client: it hands its commits to the Mac, then takes the result.
# Only the files in FILES are ever committed. Never force-pushes; on a conflict
# it changes nothing, logs it and shows a notification.
# Log: ~/.cache/kitty-sync.log
set -u
export PATH="/usr/bin:/bin:/usr/sbin:/sbin:/opt/homebrew/bin:$HOME/.local/bin:$PATH"
export GIT_TERMINAL_PROMPT=0 GIT_MERGE_AUTOEDIT=no
export GIT_SSH_COMMAND="ssh -o BatchMode=yes -o ConnectTimeout=8"
FILES="kitty/kitty.conf kitty/linux.conf kitty/macos.conf kitty/sync.sh"
REPO=$(cd "$(dirname "$0")/.." && pwd -P) && cd "$REPO" || exit 1
mkdir -p "$HOME/.cache"; LOG="$HOME/.cache/kitty-sync.log"
log() { echo "$(date '+%F %T') $*" >> "$LOG"; echo "$*"; }
fail() {
  log "FAILED: $*"
  if command -v osascript >/dev/null; then osascript -e 'display notification "See ~/.cache/kitty-sync.log" with title "Kitty config sync failed"' >/dev/null 2>&1
  elif command -v notify-send >/dev/null; then notify-send "Kitty config sync failed" "$*" >/dev/null 2>&1; fi
  exit 1
}

LOCK="$REPO/.git/kitty-sync.lock"
[ -n "$(find "$LOCK" -maxdepth 0 -mmin +10 2>/dev/null)" ] && rmdir "$LOCK"
n=0; until mkdir "$LOCK" 2>/dev/null; do n=$((n+1)); [ $n -ge 30 ] && { log "busy, skipped"; exit 0; }; sleep 1; done
trap 'rmdir "$LOCK" 2>/dev/null' EXIT

[ "$(git symbolic-ref --short -q HEAD)" = master ] || fail "$REPO is not on master"
[ -e .git/MERGE_HEAD ] || [ -d .git/rebase-merge ] || [ -d .git/rebase-apply ] && fail "a merge or rebase is in progress in $REPO"
before=$(git rev-parse HEAD:kitty)

commit_local() {
  local f have=""
  for f in $FILES; do [ -e "$f" ] && have="$have $f"; done
  [ -z "$(git status --porcelain -- $have)" ] && return 0
  git add -- $have && git commit -q -m "kitty: config change from $(hostname -s)" -- $have || fail "commit"
  log "committed local kitty change"
}
merge_ref() { # <ref> <label>
  git merge-base --is-ancestor "$1" HEAD && return 0
  if ! out=$(git merge -q "$1" 2>&1); then git merge --abort 2>/dev/null; fail "merging $2: $out"; fi
  log "merged changes from $2"
}

commit_local
if git remote get-url mac >/dev/null 2>&1; then
  if git push -q mac +HEAD:refs/heads/kitty-from-pc 2>/dev/null; then
    ssh -o BatchMode=yes -o ConnectTimeout=8 mac 'bash "$HOME/Workspace/dotfiles/kitty/sync.sh"' >/dev/null 2>&1 || fail "sync on the Mac (see its ~/.cache/kitty-sync.log)"
    git fetch -q mac master || fail "fetch from the Mac"
    merge_ref FETCH_HEAD "the Mac"
  else
    log "Mac not reachable, checking GitHub only"
    git fetch -q origin master || fail "neither the Mac nor GitHub is reachable"
    merge_ref FETCH_HEAD GitHub
  fi
else
  git fetch -q github master || fail "fetch from GitHub"
  merge_ref FETCH_HEAD GitHub
  if git rev-parse -q --verify refs/heads/kitty-from-pc >/dev/null; then merge_ref kitty-from-pc "the PC"; fi
  if [ "$(git rev-parse HEAD)" != "$(git rev-parse github/master)" ]; then
    # Other unpushed work in this repo is not ours to publish.
    others=$(git log -m --name-only --format= github/master..HEAD | sort -u | grep -v '^kitty/' | grep .)
    if [ -n "$others" ]; then log "not pushed to GitHub: unpushed commits also touch: $(echo $others)"
    else git push -q github master 2>>"$LOG" && log "pushed to GitHub" || fail "push to GitHub"; fi
  fi
fi

if [ "$(git rev-parse HEAD:kitty)" != "$before" ]; then
  pkill -USR1 -x kitty 2>/dev/null   # running kitty windows reload their config
  log "kitty config updated"
fi
exit 0
