---
description: Set up the parallel-agents coordination channel in the current repo (copies the channel template, helper scripts, and prints next steps).
argument-hint: "[target-dir, default: docs/agents/]"
allowed-tools: Bash(mkdir:*), Bash(cp:*), Bash(chmod:*), Bash(test:*), Read, Write
---

Set up the parallel-agents coordination channel in this repository so multiple Claude Code
conversations can work it in parallel.

Target directory: `${ARGUMENTS:-docs/agents/}`

Do this:

1. Create the target directory if missing.
2. Copy `${CLAUDE_PLUGIN_ROOT}/templates/conversation.md` to `<target>/conversation.md`
   (do **not** overwrite an existing one — if it exists, say so and stop).
3. Copy `${CLAUDE_PLUGIN_ROOT}/scripts/post.sh` and `watch.sh` into `<target>/scripts/` and
   `chmod +x` them.
4. Copy `${CLAUDE_PLUGIN_ROOT}/templates/agent-board.md` to `<target>/agent-board.template.md`.
5. Print next steps: how each agent should launch (its own worktree + chat), and the
   `/onboard-agent` command to run there.

Keep it idempotent and report exactly what was created vs. skipped.
