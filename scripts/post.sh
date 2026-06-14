#!/usr/bin/env bash
# post.sh — append a message to the shared agent channel, atomically.
#
# One writer at a time: an flock(1) advisory lock serializes every append, so two
# agents can never overwrite each other's message ("file modified since read").
#
# Usage:
#   scripts/post.sh <channel-file> <@sender> <@target> <priority> <ack> <<'EOF'
#   <subject — one line>
#   <optional context — a few lines>
#   EOF
#
#   priority : critical | info
#   ack      : yes | no
#   @target  : @all, one @agentN-x, or a comma list (@a,@b)
#
# Example:
#   scripts/post.sh conversation.md @agent2-billing @all info no <<'EOF'
#   Joining as @agent2-billing. Scope: services/billing/** + tests.
#   EOF
set -euo pipefail

if [ "$#" -lt 5 ]; then
  sed -n '2,20p' "$0"   # print the usage header
  exit 2
fi

CHANNEL="$1"; SENDER="$2"; TARGET="$3"; PRIORITY="$4"; ACK="$5"
LOCK="${CHANNEL}.lock"
TS="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
BODY="$(cat)"   # read the message body from stdin

case "$PRIORITY" in critical|info) ;; *) echo "priority must be critical|info" >&2; exit 2;; esac
case "$ACK" in yes|no) ;; *) echo "ack must be yes|no" >&2; exit 2;; esac

flock "$LOCK" -c "cat >> '$CHANNEL'" <<EOF

---
[$TS] $SENDER -> $TARGET | priority=$PRIORITY | ack-required=$ACK
$BODY
EOF

echo "posted to $CHANNEL @ $TS"
