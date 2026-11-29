# Changelog

## 1.1.0 (2026-11-29)

- **User-chosen data pattern.** A per-user preference file, `${XDG_CONFIG_HOME:-~/.config}/plugin-data.env`,
  records the default pattern every plugin follows: `overlay` (recommended), `xdg`, `anthropic`
  (`${CLAUDE_PLUGIN_DATA}`, deleted on uninstall) or `custom`, plus per-plugin exceptions
  (`<PLUGIN>_DATA_DIR`). New skill `data-pattern` writes it and offers to move existing folders.
- Resolution order is now six steps: `$<PLUGIN>_HOME`, `userConfig` `data_dir`, `<PLUGIN>_DATA_DIR`,
  `$CLAUDE_USER_DATA`, the pattern, then the old no-preference fallback (unchanged behaviour for
  users without the file).
- `reference/overlay-paths.sh` implements it; skills pass `${CLAUDE_PLUGIN_DATA}` and
  `${user_config.data_dir}` in from their text, since plugin variables aren't in the Bash environment.
  Unsubstituted values are ignored.
- `userConfig` `data_dir` (type `directory`, optional) is now the standard way to show and move a
  plugin's data folder in Claude Code's install dialog.
- Audit: warns when a resolver ignores `plugin-data.env`, and on `${WORKSPACE:...}` placeholders,
  which Claude Code doesn't substitute.

## 1.0.0 (2026-11-13)

- Renamed from Claude-Plugin-Workspace-Vault and rewritten as the Public Plugin, Private Overlay
  standard. The vault became the overlay at `~/.claude-user-data/<plugin>/`.
- Aligned with Anthropic's plugin and skill docs (`docs/anthropic-alignment.md`):
  - `${CLAUDE_PLUGIN_DATA}` is used for caches.
  - `userConfig` with `sensitive: true` is used for secrets.
  - The overlay stays outside `~/.claude`, so user content survives uninstall.
  - Skill limits are now checked.
- `sources/anthropic/`: verbatim extracts of seven doc pages, plus `scripts/anthropic-guidance.py`
  to detect drift.
- The repository is now a plugin (`public-private-overlay`) with three skills:
  - `audit-plugins`, backed by `scripts/audit-plugins.py`
  - `check-guidance`
  - `setup`
