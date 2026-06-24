#!/bin/sh
# Smart Terminal agent-state emitter (Claude Code plugin, #48).
#
# Appends ONE JSON line per lifecycle event to ~/.smartterm/agent-state.jsonl,
# matching the schema Smart Terminal's #17 transport tails and parses
# (ssh/agent_state.rs): { ts, tab, agent, state, event }.
#
# Args:
#   $1 = run state  (running | blocked | ready)
#   $2 = event name (UserPromptSubmit | PreToolUse | Notification | Stop)
#
# TRANSPARENCY (load-bearing — this is a hook, #376): the whole side-effect is
# wrapped in a group whose stdout/stderr are discarded and that ALWAYS ends
# `exit 0`. Claude Code reads a PreToolUse hook's non-zero exit as a DENY of the
# tool call, so a missing `jq`, a failed write, or any other error must never
# escape to the agent. Fire-and-report, never disrupt.
#
# $SMARTTERM_TAB_ID is exported into the user's shell at PTY init by the app;
# hooks inherit it. When unset (e.g. a bare `claude` outside the app) we emit an
# empty tab and the app simply ignores the line.

state="$1"
event="$2"

{
  command -v jq >/dev/null 2>&1 &&
    mkdir -p "$HOME/.smartterm" &&
    jq -nc \
      --arg ts "$(date -u +%FT%TZ)" \
      --arg tid "${SMARTTERM_TAB_ID:-}" \
      --arg state "$state" \
      --arg event "$event" \
      '{ts:$ts, tab:$tid, agent:"claude", state:$state, event:$event}' \
      >>"$HOME/.smartterm/agent-state.jsonl"
} >/dev/null 2>&1

exit 0
