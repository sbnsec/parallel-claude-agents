# Protocol reference

The complete coordination protocol for parallel Claude Code agents. The skill
`coordinating-parallel-agents` is the working summary; this is the full reference.

## Roles

- **Agent** — one Claude Code conversation, in its own git worktree, owning a declared scope.
  Identified as `@agent<N>-<domain>` (e.g. `@agent2-billing`).
- **Subagent** — a throwaway worker an agent spawns to do the heavy reading/coding/auditing. Returns
  concise structured output. Never coordinates on the channel; only its parent agent does.

## Artifacts

| File | Purpose | Mutability |
|------|---------|------------|
| `conversation.md` | Live channel: urgent messages, blockers, file claims, merges | Append-only |
| `agentN-<domain>.md` | One per agent: scope, owned files, plan, status | Owner edits freely |
| `<channel>.lock` | flock target guarding channel writes | Managed by `post.sh` |

## Message format

```
---
[ISO-8601 UTC] @sender -> @target | priority=<critical|info> | ack-required=<yes|no>
<subject — one line>
<optional context — a few lines>
```

- **Timestamp** — ISO-8601 UTC, e.g. `2026-01-01T12:00:00Z`.
- **@target** — `@all`, one agent, or a comma list (`@agent2-x,@agent3-y`).
- **priority** — `critical` (read within 60 s) or `info`.
- **ack-required** — `yes` blocks the sender until answered; `no` is fire-and-forget.

### Acks

A message with `ack-required=yes` blocks its sender. The recipient answers within 60 s:

```
---
[ISO-8601 UTC] @recipient -> @sender | priority=info | ack-required=no
ack <sender-timestamp> : accept | refuse | negotiate
```

No reply within 5 minutes → the sender re-posts as `priority=critical` to `@all` (escalation).

### Corrections

Never edit a posted message. Supersede it:

```
---
[ISO-8601 UTC] @sender -> @all | priority=info | ack-required=no
OBSOLETE [<old-timestamp>] : <quote the line being cancelled>
<correction>
```

## Writing safely: flock

Every append is serialized by an advisory lock so concurrent writers never clobber each other
(the classic "file has been modified since read" failure). `scripts/post.sh` does this for you. By hand:

```bash
flock conversation.md.lock -c 'cat >> conversation.md' <<'EOF'

---
[2026-01-01T12:00:00Z] @agent2-billing -> @all | priority=info | ack-required=no
subject line
EOF
```

The single-quoted here-doc delimiter (`'EOF'`) prevents shell expansion inside the body.

## Ownership and file claims

Each agent lists the files/globs it owns on its board. The boundary is respected by all.

Before touching a file **outside your scope**:

1. Read the other boards → identify the owner.
2. Post `ack-required=yes` to the owner **before** editing.
3. Wait for `accept` / `negotiate`.
4. No reply in 5 min → escalate `critical` + `@all`.

Unowned files (claimed by nobody) → announce intent on the channel before editing, so a late-joining
agent doesn't collide.

## Merging to main

Merges serialize. One slot, claimed on the channel:

```
[ts] @agentN -> @all | priority=info | ack-required=no
MERGE-START main : feat/my-branch [services/billing/**, tests/billing/**]

   ... fast-forward / merge --no-ff + push ...

[ts] @agentN -> @all | priority=info | ack-required=no
MERGE-DONE  main : <merge-commit-sha>
```

If a `MERGE-START` is open and < 30 min old, wait for its `MERGE-DONE` or ask the owner for status.
Always merge code that is green (see below); never merge with red tests.

## Monitoring: poll appends only

Do **not** use `tail -F file | grep <name>` — filtering a live tail re-surfaces matching context and
floods the agent with stale notifications. Poll the line count and emit only new lines:

```bash
scripts/watch.sh conversation.md agent2-billing 30
```

Poll ≤ 60 s. Alert immediately on `priority=critical`. **Stop the watcher when the mission ends** —
otherwise it keeps surfacing stale lines.

## Working method (per item)

1. **Categorize** the item and recruit a subagent expert for that category.
2. **Brief atomically**: scope, inputs, expected output, Definition of Done, constraints.
   One item = one fix = one atomic commit/PR.
3. **Implement**: subagent fixes + adds/updates tests + updates docs.
4. **Counter-audit**: a *fresh* subagent re-derives the result **from the requirement, blind to the
   first agent's conclusions**. It re-verifies; it does not rubber-stamp. Trust nothing.
5. **Test**: a dedicated subagent runs the suite (unit, E2E, smoke) → confirm green. Never merge red.
6. **Trace**: update your board and the channel as you go.

## Hard rules

- **No regression.** No lost functionality; everything stays green.
- **Pre-existing bugs/vulns** found in passing → fix them, but via subagents (don't fill your context).
- Subagents return **concise structured output** (status / evidence / files touched).
- **Definition of Done per item**: code + green tests + docs + independent counter-audit + written trace.
  Nothing "for later."
- **Write everything down** — who did what, evidence, status — on your board and the channel.

## Autonomy & end of mission

Agents run unattended, possibly for hours. Don't request approval at each step. An item that won't go
green or keeps regressing → log a blocker on your board and escalate on the channel; never swallow it.

End with:

```
---
[ISO-8601 UTC] @agentN-<domain> -> @all | priority=info | ack-required=no
END OF MISSION
Final branch(es): <names>
Open PR(s): <urls>
Final status board: agentN-<domain>.md
```

…plus a full report: items handled, fixes, counter-audits, tests, docs, decisions, and any remaining
risks/blockers, for human review.
