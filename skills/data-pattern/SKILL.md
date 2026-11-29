---
name: data-pattern
description: Choose where agent plugins keep your data (overlay, XDG, Anthropic's plugin folder, custom) and record it as your default for every plugin. Use on "where should plugin data go", "change my data pattern".
---

# Choose your data pattern

One choice, made once, followed by every plugin that uses this standard. Recorded in
`${XDG_CONFIG_HOME:-~/.config}/plugin-data.env`. Rules and trade-offs:
`docs/overlay.md#choosing-a-pattern`.

## Steps

1. **Read** the preference file if it exists and show the current pattern, root and any
   per-plugin `<PLUGIN>_DATA_DIR` lines. Also list existing plugin data folders under
   `~/.claude-user-data/`, `${XDG_DATA_HOME:-~/.local/share}/claude-plugins/`,
   `~/.claude/plugins/data/` and `$CLAUDE_USER_DATA`, if set.
2. **Ask** with one question (AskUserQuestion where available), recommended option first:
   - **Overlay (recommended)**: `~/.claude-user-data/<plugin>/`, or another root. One folder
     for all plugins, outside any agent's directory, survives uninstall, easy to back up or
     put in a private git repo.
   - **XDG**: `~/.local/share/claude-plugins/<plugin>/`. The Linux convention.
   - **Anthropic's plugin folder**: `${CLAUDE_PLUGIN_DATA}`. No setup, but Claude Code deletes it
     when the plugin is uninstalled (unless `--keep-data`), it changes if the plugin moves
     marketplace, and other agents can't see it. Say this plainly if it's chosen.
   - **Custom**: any root folder the user names (a synced folder, a private repo clone).
   Also ask whether any plugin needs an exception (a different folder for one plugin).
3. **Write** the file, keeping existing comments and exception lines:
   ```sh
   # Where agent plugins keep my data: overlay | xdg | anthropic | custom
   PLUGIN_DATA_PATTERN=<pattern>
   PLUGIN_DATA_ROOT=<root, for overlay (optional) or custom (required)>
   # <PLUGIN>_DATA_DIR=<folder>   per-plugin exceptions, plugin name upper-cased, - -> _
   ```
   For `overlay` and `custom`, create the root.
4. **Offer to move existing data.** For each plugin folder found in step 1 that is not where the
   new pattern puts it: show `old -> new` and, on a yes, move it (`mv`, never overwrite an existing
   target; merge by hand if both exist). Leave `${CLAUDE_PLUGIN_DATA}` caches where they are.
5. **Report** the file path, the pattern, and one resolved example
   (`bash reference/overlay-paths.sh` with `NAME` set to a plugin of theirs).

## For plugin authors

A plugin's own `setup` skill checks for the preference file. Missing: offer this choice (run this
skill if installed, otherwise ask the same question and write the same file). Present: never ask
again; resolve with `reference/overlay-paths.sh`.

## Data storage

Writes only `${XDG_CONFIG_HOME:-~/.config}/plugin-data.env`; moves plugin data folders only on a yes.
