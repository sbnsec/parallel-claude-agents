#!/usr/bin/env bash
# watch.sh — poll the agent channel for NEWLY APPENDED lines only.
#
# Why not `tail -F file | grep <name>`? Filtering a live tail by an agent name
# re-emits matching context repeatedly and floods the conversation with stale
# notifications. Instead we track the line count and print only the lines added
# since the last poll, then highlight the ones aimed at you.
#
# Usage:
#   scripts/watch.sh <channel-file> <your-agent-id> [poll-seconds]
#
# Example:
#   scripts/watch.sh conversation.md agent2-billing 30
#
# Lines mentioning @<you>, @all, or priority=critical are prefixed with ">> ".
# Stop the watcher (Ctrl-C / kill) when your mission ends — otherwise it keeps
# surfacing stale lines for a while.
set -euo pipefail

CHANNEL="${1:?channel file required}"
ME="${2:?your agent id required, e.g. agent2-billing}"
POLL="${3:-30}"

[ -f "$CHANNEL" ] || { echo "no such channel file: $CHANNEL" >&2; exit 1; }

LAST="$(wc -l < "$CHANNEL" | tr -d ' ')"
echo "watching $CHANNEL as @$ME (poll ${POLL}s, baseline ${LAST} lines)"

while true; do
  CUR="$(wc -l < "$CHANNEL" | tr -d ' ')"
  if [ "$CUR" -gt "$LAST" ]; then
    while IFS= read -r line; do
      if printf '%s' "$line" | grep -qE "@${ME}([,| ]|\$)|@all|priority=critical"; then
        printf '>> %s\n' "$line"
      else
        printf '   %s\n' "$line"
      fi
    done < <(sed -n "$((LAST + 1)),${CUR}p" "$CHANNEL")
    LAST="$CUR"
  fi
  sleep "$POLL"
done
