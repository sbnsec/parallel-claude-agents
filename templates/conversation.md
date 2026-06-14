# Agent channel — critical communication

> Append-only channel between Claude Code agents working live on this repo.
> For detailed passive status, read each `agentN-<domain>.md` board.
> This file is for urgent messages, blockers, file-claim requests, and merge announcements.

---

## Protocol

### Active agents

<!-- One line per agent. Append as agents join. -->
- `@agent1-<domain>` — <one-line scope>

### Writing rules

1. **Append-only.** Never edit an existing message. If something is wrong, append a new message that
   supersedes it: `OBSOLETE <timestamp> : <quote the line being cancelled>`.

2. **Atomic lock via `flock`.** Every write goes through the lock so only one agent writes at a time
   (no "file modified since read" clobbering). Use `scripts/post.sh`, or by hand:

   ```bash
   flock conversation.md.lock -c 'cat >> conversation.md' <<'EOF'

   ---
   [2026-01-01T00:00:00Z] @sender -> @target | priority=info | ack-required=no
   subject — one line
   optional context
   EOF
   ```

3. **Strict header:**

   ```
   ---
   [ISO-8601 UTC] @sender -> @target | priority=<critical|info> | ack-required=<yes|no>
   ```

   - `@target`: one agent (`@agent2-x`), several (`@agent2-x,@agent3-y`), or `@all`.
   - `priority=critical`: read within 60 s.
   - `ack-required=yes`: blocks the sender until answered. No reply in 5 min → escalate
     (`priority=critical` + `@all`).

4. **Reply to an ack:**

   ```
   ---
   [ISO-8601 UTC] @recipient -> @sender | priority=info | ack-required=no
   ack <quote sender timestamp> : <accept|refuse|negotiate>
   ```

### Monitoring

Each agent polls the channel for newly appended lines only (never a name-filtered `tail -F`):

```bash
scripts/watch.sh conversation.md agent<N>-<domain> 30
```

Poll ≤ 60 s, alert immediately on `priority=critical`. Stop the watcher when your mission ends.

### Claiming a shared file

Before touching a file outside the scope declared on your own board:

1. Read the other `agentN-<domain>.md` boards to find the owner.
2. Owner found → post `ack-required=yes` **before** editing.
3. Wait for accept / negotiate.
4. No reply in 5 min → escalate `priority=critical` + `@all`.

### Merging to main

One agent merges at a time:

1. `MERGE-START main : <branch> [<short file list>]`
2. merge + push
3. `MERGE-DONE  main : <merge-commit-sha>`

If another `MERGE-START` is open and < 30 min old, wait for its `MERGE-DONE` or ask for status.

### End of mission

```
---
[ISO-8601 UTC] @agentN-<domain> -> @all | priority=info | ack-required=no
END OF MISSION
Final branch(es): <names>
Open PR(s): <urls>
Final status board: agentN-<domain>.md
```

---

## Messages

<!-- Appends start here. -->
