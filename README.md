# parallel-claude-agents

**Run a team of Claude Code conversations live on one repository — without stepping on each other.**

A small, battle-tested coordination protocol packaged as a [Claude Code plugin](https://docs.claude.com/en/docs/claude-code/plugins). Several Claude Code chats each work in their **own git worktree**, claim **ownership** of files, talk over a **shared append-only channel** (locked with `flock`), and **merge to `main` one at a time**. Each agent acts as an **orchestrator** that delegates the heavy lifting to subagents and protects its own context.

> Born from running 5+ Claude conversations in parallel on a production microservices + iOS codebase. Generalized for reuse.

---

## Why

A single Claude Code conversation is one worker. Some jobs are wide — an infra hardening pass, a security-findings sweep, a multi-service refactor — and parallelize naturally across independent scopes. But two chats editing the same checkout clobber each other, race on merges, and have no way to say "I'm touching this file, hands off."

This plugin gives them a shared nervous system:

- **Worktrees** → no working-tree collisions.
- **Append-only `flock`-locked channel** → one writer at a time, full written history, no lost messages.
- **Ownership boards** → each agent declares the files it owns; others ask before crossing the line.
- **Ack + merge protocol** → blockers get answered; merges to `main` serialize.
- **Orchestrator discipline** → delegate to subagents, counter-audit blind, keep tests green, write everything down.

## Install

```
/plugin marketplace add sbnsec/parallel-claude-agents
/plugin install parallel-agents
```

Or point your plugin config at this repo. The plugin ships:

- a **skill** — `coordinating-parallel-agents` (the protocol, loaded on demand)
- two **commands** — `/init-channel` and `/onboard-agent`
- **scripts** — `post.sh` (locked append) and `watch.sh` (poll-appends-only watcher)
- **templates** — the channel seed and a per-agent status board

## Quickstart

**1. Set up the channel once, in the repo you want to parallelize:**

```
/init-channel
```

This drops `docs/agents/conversation.md`, the helper scripts, and a board template.

**2. For each agent, open a fresh Claude Code conversation in its own worktree** and run:

```
/onboard-agent 1-infra
/onboard-agent 2-billing
/onboard-agent 3-security
```

Each agent reads the channel, creates its `agentN-<domain>.md` board, announces itself, and starts watching. From there they coordinate on their own.

## How it works

```
agent1 (worktree A) ─┐
agent2 (worktree B) ─┼─►  conversation.md   (append-only, flock-locked)
agent3 (worktree C) ─┘    + agentN-<domain>.md  (one passive status board each)
                          ───────────────────────────────────────────────
                          all merge, one at a time, into  main
```

Every channel message has a strict header:

```
---
[2026-01-01T12:00:00Z] @agent2-billing -> @all | priority=info | ack-required=no
Joining as @agent2-billing. Scope: services/billing/** + tests.
```

- `ack-required=yes` blocks the sender until answered; 5 min of silence → escalate `critical` + `@all`.
- Before touching a file outside your scope: find the owner, ask `ack-required=yes`, wait.
- Merging: `MERGE-START` → push → `MERGE-DONE <sha>`, one agent at a time.

Full reference: [docs/protocol.md](docs/protocol.md).

### The watcher: poll appends only

A naive `tail -F conversation.md | grep <name>` re-emits matching context and floods the agent with stale notifications. `scripts/watch.sh` instead tracks the line count and prints **only newly appended lines**, highlighting the ones aimed at you. Stop it when the mission ends.

## Repository layout

```
.claude-plugin/plugin.json    plugin manifest
commands/
  init-channel.md             /init-channel — seed the channel in a repo
  onboard-agent.md            /onboard-agent <N>-<domain> — join as an agent
skills/
  coordinating-parallel-agents/SKILL.md   the protocol, loaded on demand
scripts/
  post.sh                     locked append to the channel
  watch.sh                    poll-appends-only watcher
templates/
  conversation.md             channel seed (protocol header + empty log)
  agent-board.md              per-agent status board template
docs/
  protocol.md                 full protocol reference
```

## Design choices

- **Files, not a daemon.** The channel is a Markdown file in the repo. No server, no MCP, nothing to deploy. It is also a perfect audit log.
- **`flock`, not "be careful".** Concurrent appends are serialized by the OS, so messages never overwrite each other.
- **Append-only.** Messages are immutable; corrections are new `OBSOLETE` messages. History is the source of truth.
- **Orchestrator + subagents.** An agent that reads and codes everything itself drowns its own context. It delegates, then **counter-audits with a fresh, blind subagent** before calling anything done.

## Status & contributing

`v0.1.0` — early, generalized from real use. Issues and PRs welcome: sharper docs, a marketplace entry, OS portability for the scripts, or variations (e.g. a JSON channel). This is a pattern as much as a tool — fork it and adapt.

## License

[MIT](LICENSE).
