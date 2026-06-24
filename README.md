# smart-terminal-plugins

The Claude Code **plugin marketplace** for [Smart Terminal](https://github.com/rhdeck/smart-terminal) (the State Change org's tmux-native AI terminal).

This repo is the marketplace surface — the place where Smart Terminal's agent
integrations live as proper Claude Code plugins instead of being spliced into
the user's `~/.claude/settings.json`. It mirrors Warp's org + plugins-repo
model (issue [#48](https://github.com/rhdeck/smart-terminal/issues/48)).

> **Provenance:** these files are scaffolded inside the smart-terminal repo's
> migration PR (under `plugins-repo/`) and are intended to be pushed here, to
> `statechange/smart-terminal-plugins`, as the marketplace root. Do **not**
> force-push `main`.

## Layout

```
.claude-plugin/
  marketplace.json          # the marketplace manifest (one entry → ./smart-terminal)
smart-terminal/             # the plugin itself
  .claude-plugin/
    plugin.json             # plugin manifest; points hooks at ./hooks/hooks.json
  hooks/
    hooks.json              # wires UserPromptSubmit / PreToolUse / Notification / Stop
    emit-state.sh           # exit-0-transparent emitter → ~/.smartterm/agent-state.jsonl
```

## What the plugin does

It appends one JSON line per Claude Code lifecycle event to
`~/.smartterm/agent-state.jsonl`:

| Event             | state     |
| ----------------- | --------- |
| `UserPromptSubmit`| `running` |
| `PreToolUse`      | `running` |
| `Notification`    | `blocked` |
| `Stop`            | `ready`   |

The Smart Terminal app tails that file over SSH (issue #17 transport) and
renders a live per-tab agent badge. Each line carries the tab id from
`$SMARTTERM_TAB_ID` (exported into the shell by the app) so the app can route
state to the right tab.

**Transparency:** every hook command is wrapped so its output is discarded and
it always `exit 0` — a missing `jq` or a failed write can never disrupt the
agent (a non-zero `PreToolUse` exit would otherwise *deny* the tool call). See
issue #376.

## Install (manual)

```bash
claude plugin marketplace add statechange/smart-terminal-plugins
claude plugin install smart-terminal-agent-state@smart-terminal
```

Smart Terminal automates this over the existing SSH channel (detect-and-guide):
on connect it checks whether the plugin is enabled (`enabledPlugins` in the
remote's `~/.claude/settings.json`) and offers a one-click install if not.

## Codex

Codex has no plugin contract yet, so Smart Terminal keeps Codex on its
TOML `notify`-program splice. When Codex ships a plugin mechanism, its plugin
will live here too.
