#!/bin/sh
# Smart Terminal agent-state emitter (Claude Code plugin, #48/#669).
#
# Appends ONE JSON line per lifecycle event to ~/.smartterm/agent-state.jsonl,
# matching the schema Smart Terminal's #17 transport tails and parses
# (ssh/agent_state.rs): { ts, tab, pane?, agent, agent_session_id?, state?,
# event, lifecycle? }.
#
# Args:
#   $1 = run state  (running | blocked | ready | "" for a lifecycle:end line
#        that carries no coarse state of its own)
#   $2 = event name (UserPromptSubmit | PreToolUse | Notification | Stop |
#        SessionStart | SessionEnd)
#   $3 = lifecycle  (start | end | "" — additive terminal-edge marker, #669
#        phases 2-3. Omitted/empty for the pre-existing four events, which stay
#        plain `update`s; only SessionStart/SessionEnd carry one.)
#
# TRANSPARENCY (load-bearing — this is a hook, #376): the whole side-effect is
# wrapped in a group whose stdout/stderr are discarded and that ALWAYS ends
# `exit 0`. Claude Code reads a PreToolUse hook's non-zero exit as a DENY of the
# tool call, so a failed write or any other error must never escape to the
# agent. Fire-and-report, never disrupt. This same transparency contract
# applies to SessionStart/SessionEnd: a failed write must never surface to the
# agent or block session start/teardown.
#
# `jq` is NOT required: it's the preferred encoder, but on hosts without it we
# fall back to a POSIX-only encoder so the badge signal (#17) still flows. The
# tab and pane are the only fields that can carry environment text, so the
# fallback JSON-escapes them (backslash + double-quote) AND strips any C0 control
# characters (incl. newline/CR/tab) so the result is always one valid JSON line.
# state/event/lifecycle come from our own hooks.json — fixed tokens.
#
# $SMARTTERM_TAB_ID is exported into the user's shell at PTY init by the app;
# hooks inherit it. When unset (e.g. a bare `claude` outside the app) we emit an
# empty tab and the app simply ignores the line.

state="$1"
event="$2"
lifecycle="$3"

# POSIX JSON string-escape: strip C0 control chars (0x00-0x1F: NUL, newline,
# CR, tab, …), then escape backslash and double-quote. Guarantees a single
# valid JSON line regardless of the input (the tab id is the only free field).
json_escape() {
  printf '%s' "$1" | tr -d '\000-\037' | sed -e 's/\\/\\\\/g' -e 's/"/\\"/g'
}

{
  mkdir -p "$HOME/.smartterm" &&
    {
      ts="$(date -u +%FT%TZ)"
      tid="${SMARTTERM_TAB_ID:-}"
      pane="${TMUX_PANE:-}"
      if command -v jq >/dev/null 2>&1; then
        jq -nc --rawfile raw /dev/stdin \
          --arg ts "$ts" \
          --arg tid "$tid" \
          --arg pane "$pane" \
          --arg state "$state" \
          --arg event "$event" \
          --arg lifecycle "$lifecycle" \
          '($raw | fromjson? // {}) as $p
           | (if ($p|type) == "object" then $p else {} end) as $i
           | {ts:$ts, tab:$tid, agent:"claude", event:$event}
           + (if $state != "" then {state:$state} else {} end)
           + (if $lifecycle != "" then {lifecycle:$lifecycle} else {} end)
           + (if $pane != "" then {pane:$pane} else {} end)
           + (if ($i.session_id // "") != "" then {agent_session_id:$i.session_id} else {} end)'
      else
        # Optional fields are spliced in only when non-empty, so an absent
        # lifecycle/state never writes a stray `"lifecycle":""`/`"state":""`
        # key (matches the jq branch's conditional-add behavior above).
        state_field=""
        [ -n "$state" ] && state_field=$(printf ',"state":"%s"' "$(json_escape "$state")")
        lifecycle_field=""
        [ -n "$lifecycle" ] && lifecycle_field=$(printf ',"lifecycle":"%s"' "$(json_escape "$lifecycle")")
        pane_field=""
        [ -n "$pane" ] && pane_field=$(printf ',"pane":"%s"' "$(json_escape "$pane")")
        printf '{"ts":"%s","tab":"%s","agent":"claude","event":"%s"%s%s%s}\n' \
          "$(json_escape "$ts")" \
          "$(json_escape "$tid")" \
          "$(json_escape "$event")" \
          "$state_field" \
          "$lifecycle_field" \
          "$pane_field"
      fi
    } >>"$HOME/.smartterm/agent-state.jsonl"
} >/dev/null 2>&1

exit 0
