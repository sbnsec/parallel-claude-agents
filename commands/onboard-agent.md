---
description: Onboard this conversation as a member of a parallel-agents team — read the channel, create your status board, announce yourself, and arm the watcher.
argument-hint: "<N>-<domain> [channel-file]  e.g. 2-billing docs/agents/conversation.md"
allowed-tools: Bash, Read, Write, Edit
---

You are joining a team of parallel Claude Code agents working live on this repo. Your identity is
`@agent${ARGUMENTS}` (first token = `<N>-<domain>`; an optional second token is the channel-file path,
default `docs/agents/conversation.md`).

**First, load the protocol:** use the `coordinating-parallel-agents` skill and follow it. Then run the
startup sequence:

1. Read the channel file and every sibling `agent*-*.md` board → learn who owns what.
2. Create your board `agent<N>-<domain>.md` next to the channel, from `agent-board.template.md`.
   Fill in your scope, your worktree/branch, and the files you own.
3. Announce yourself on the channel with the helper script (one writer at a time):

   ```bash
   <channel-dir>/scripts/post.sh <channel-file> @agent<N>-<domain> @all info no <<'EOF'
   Joining as @agent<N>-<domain>. Scope: <one line>. Files: <globs>.
   EOF
   ```

4. Arm the poll-appends-only watcher in the background and keep polling ≤ 60 s:

   ```bash
   <channel-dir>/scripts/watch.sh <channel-file> agent<N>-<domain> 30
   ```

If you are not already in your own git worktree, stop and set one up first (see
`superpowers:using-git-worktrees`) — agents must not share a working tree.

Confirm: your board path, the announce message you posted, and that the watcher is running.
