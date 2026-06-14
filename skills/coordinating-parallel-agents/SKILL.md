---
name: coordinating-parallel-agents
description: Use when running two or more Claude Code conversations on the same repository at once and they need to coordinate — claiming ownership of files, avoiding merge clashes, signalling blockers, and merging to the main branch one at a time. Symptoms include parallel agents, worktrees, "another agent is editing this file", append-only channel, flock, ack-required, merge collisions.
---

# Coordinating Parallel Agents

## Overview

Several Claude Code conversations work the **same repository at the same time**, each in its own
git worktree and its own chat. They coordinate through one shared file — an **append-only channel**
locked with `flock` — instead of stepping on each other.

Core principle: **one writer at a time, everything in writing, one merge to main at a time.**
You are an **orchestrator** of your scope, not the laborer — you delegate the heavy reading,
coding, and auditing to subagents and keep your own context as a clean tracking register.

## When to Use

- You are told you are `@agent<N>-<domain>` (e.g. `@agent2-billing`) on a team of parallel chats.
- Two+ Claude sessions edit one repo and you need to avoid clobbering each other.
- You need a lightweight protocol for ownership, blockers, acks, and serialized merges.

**Not for:** a single conversation, or independent repos that never share files. For one chat
fanning out throwaway helpers, use plain subagents instead.

## The Model

```
agent1 (worktree A) ─┐
agent2 (worktree B) ─┼─►  conversation.md   (append-only, flock-locked)
agent3 (worktree C) ─┘    + agentN-<domain>.md  (one passive status board each)
                          ───────────────────────────────────────────────
                          all merge, one at a time, into  main
```

- **One worktree per agent** — isolated checkout, no working-tree collisions. See
  `superpowers:using-git-worktrees`.
- **`conversation.md`** — the live channel. Urgent messages, blockers, file-claim requests,
  merge announcements. Append-only, never edited.
- **`agentN-<domain>.md`** — your passive board: your scope, the files you own, your plan, status.
  Others read it to learn what you own before touching a shared file.

## Startup (in order)

1. Read `conversation.md` and every other `agent*-*.md` → learn who owns what.
2. Create/update your board `agent<N>-<domain>.md`: scope, owned files, plan, status.
3. Announce yourself on the channel (`@all`, `priority=info`): who you are, your scope.
4. Arm the channel watcher (poll-appends-only — see below). Poll ≤ 60 s.

## Channel Protocol (conversation.md)

**Append-only + `flock`.** Never edit an existing message; if something is wrong, append a new
message that supersedes it (`OBSOLETE <timestamp> : <quote the line>`). Every write goes through
the lock so two agents never overwrite each other:

```bash
scripts/post.sh conversation.md @agent2-billing @all info no <<'EOF'
Joining as @agent2-billing. Scope: services/billing/** + its tests.
EOF
```

**Strict header** (the script writes it for you):

```
---
[ISO-8601 UTC] @sender -> @target | priority=<critical|info> | ack-required=<yes|no>
<subject — one line>
<optional context — 3-5 lines>
```

- `@target`: one agent, a comma list, or `@all`.
- `priority=critical`: read within 60 s.
- `ack-required=yes`: **you block until answered.** No reply in 5 min → escalate (`critical` + `@all`).
  Answer acks aimed at you within 60 s.

**Reply to an ack:**

```
[ISO-8601 UTC] @recipient -> @sender | priority=info | ack-required=no
ack <quote sender timestamp> : <accept|refuse|negotiate>
```

## Claiming Files Outside Your Scope

Before touching a file not listed on your own board:

1. Read the other boards → find the owner.
2. Post `ack-required=yes` to that owner **before** editing.
3. Wait for accept / negotiate.
4. No reply in 5 min → escalate `critical` + `@all`.

## Merging to main (one at a time)

```
MERGE-START main : <branch> [<short file list>]   ← claim the merge slot
   ... merge + push ...
MERGE-DONE  main : <merge-commit-sha>              ← release it
```

If another `MERGE-START` is open and < 30 min old, wait for its `MERGE-DONE` or ask for status.

## The Watcher: poll appends only

Do **not** rely on `tail -F` filtered by a name — it re-emits noise and floods you. Poll the line
count and print only newly appended lines that target you:

```bash
scripts/watch.sh conversation.md agent2-billing 30
```

When your mission ends, **stop the watcher** (it keeps notifying ~20 min of stale lines otherwise).

## Working Method (per item)

1. Categorize the item; recruit a **subagent expert** for that category.
2. Brief it **atomically and self-contained**: scope, inputs, expected output, Definition of Done,
   constraints. **One item = one fix = one atomic commit/PR.**
3. Subagent: fix + add/update tests + update docs.
4. **Counter-audit**: a **fresh** subagent re-derives the result **from the requirement, blind to
   the first agent's conclusions**. It re-verifies; it does not rubber-stamp. **Trust nothing.**
5. A dedicated subagent runs the **test suite** (unit, E2E, smoke) → confirm **green**. Never merge red.
6. Update your board and the register as you go.

## Hard Rules

- **No regression.** No lost functionality; everything stays green.
- **Pre-existing bugs/vulns** you find → fix them, but **via subagents** (don't fill your own context).
- Subagents return **concise structured output** (status / evidence / files touched) to protect your context.
- **DoD per item**: code + green tests + docs + independent counter-audit + written trace. Nothing "for later."
- **Write everything down** (who did what, evidence, status) on your board and the channel.

## Autonomy

You run unattended, possibly for hours. Don't ask for approval at each step. An item that won't go
green or keeps regressing → don't swallow it: log a blocker and escalate on the channel. End with an
`END OF MISSION` message (final branches, PRs, board) plus a full report.

## Common Mistakes

| Mistake | Fix |
|---------|-----|
| Editing a past channel message | Append-only. Post an `OBSOLETE` line instead. |
| Two agents merging at once | Claim `MERGE-START`, wait for the prior `MERGE-DONE`. |
| `tail -F \| grep name` watcher floods you | Use poll-appends-only (`scripts/watch.sh`). |
| Touching a shared file without asking | Find the owner, `ack-required=yes`, wait. |
| Doing the heavy work yourself | Delegate to subagents; keep your context a clean register. |
| Trusting the first subagent's result | Fresh blind counter-audit before DoD. |
| Watcher left running after the mission | Stop it — stale lines notify for ~20 min. |
