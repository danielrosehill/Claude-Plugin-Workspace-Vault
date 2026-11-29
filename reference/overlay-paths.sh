#!/usr/bin/env bash
# Reference implementation for the Public Plugin, Private Overlay standard:
#   https://github.com/danielrosehill/Public-Plugin-Private-Overlay
#
# Resolve a plugin's overlay (its user data folder) and look up templates
# overlay first. Copy to scripts/overlay-paths.sh and set the variables at the top.
#
#   overlay-paths.sh              data folder, the rule that picked it, profile state
#   overlay-paths.sh dir          data folder only
#   overlay-paths.sh templates    every template, overlay first: <name>\t<user|builtin>\t<path>
#   overlay-paths.sh template N   path of template N (user copy wins), exit 1 if none
#
# Resolution order (first match wins):
#   1. $<PLUGIN>_HOME                                    explicit, this plugin
#   2. $PLUGIN_DATA_OVERRIDE                             the plugin's userConfig data_dir, passed in
#   3. <PLUGIN>_DATA_DIR in the preference file          this plugin, recorded
#   4. $CLAUDE_USER_DATA/<plugin>                        shared root from the environment
#   5. PLUGIN_DATA_PATTERN in the preference file        the user's default pattern:
#        overlay   -> ${PLUGIN_DATA_ROOT:-~/.claude-user-data}/<plugin>
#        xdg       -> ${XDG_DATA_HOME:-~/.local/share}/claude-plugins/<plugin>
#        anthropic -> $CLAUDE_PLUGIN_DATA (falls through to 6 when not passed in)
#        custom    -> $PLUGIN_DATA_ROOT/<plugin>
#   6. no preference: ~/.claude-user-data/<plugin> if ~/.claude-user-data exists,
#      the XDG root if it exists, else ~/.claude-user-data/<plugin> (default)
#
# Preference file: ${XDG_CONFIG_HOME:-~/.config}/plugin-data.env (KEY=value, read, never sourced).
# Written once by the public-private-overlay `setup` skill; shared by every plugin and agent.
#
# Call it from skill text so Claude Code substitutes its values (they are not in the Bash env):
#   CLAUDE_PLUGIN_DATA="${CLAUDE_PLUGIN_DATA}" PLUGIN_DATA_OVERRIDE="${user_config.data_dir}" \
#     bash "${CLAUDE_PLUGIN_ROOT}/scripts/overlay-paths.sh" dir
# An unsubstituted or empty value (outside Claude Code) is ignored.
set -euo pipefail

NAME=my-plugin                   # the plugin's name
HOME_VAR=MY_PLUGIN_HOME          # its override variable
TEMPLATE_GLOB='*'                # e.g. '*.yaml'
BUILTIN_TEMPLATES=templates      # built-ins, relative to the plugin root
LEGACY="$HOME/.claude-plugins/$NAME"   # superseded location: reported, never read

PLUGIN_ROOT="${CLAUDE_PLUGIN_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
XDG_ROOT="${XDG_DATA_HOME:-$HOME/.local/share}/claude-plugins"

PREF_FILE="${XDG_CONFIG_HOME:-$HOME/.config}/plugin-data.env"
DATA_DIR_KEY="$(echo "$NAME" | tr 'a-z-' 'A-Z_')_DATA_DIR"

pref() {  # value of KEY in the preference file, ~ expanded; empty if unset
  [[ -f "$PREF_FILE" ]] || return 0
  local v
  v=$(grep -E "^[[:space:]]*$1=" "$PREF_FILE" | tail -1 | cut -d= -f2- | sed -e 's/[[:space:]]*#.*$//' -e 's/^["'\'']//' -e 's/["'\'']$//')
  echo "${v/#\~/$HOME}"
}
usable() { [[ -n "${1:-}" && "$1" != *'${'* ]]; }   # set, and actually substituted

PATTERN="$(pref PLUGIN_DATA_PATTERN)"
ROOT="$(pref PLUGIN_DATA_ROOT)"
WARN=""

if usable "${!HOME_VAR:-}"; then
  DIR="${!HOME_VAR}"; RULE="$HOME_VAR"
elif usable "${PLUGIN_DATA_OVERRIDE:-}"; then
  DIR="$PLUGIN_DATA_OVERRIDE"; RULE="userConfig data_dir"
elif [[ -n "$(pref "$DATA_DIR_KEY")" ]]; then
  DIR="$(pref "$DATA_DIR_KEY")"; RULE="$DATA_DIR_KEY in $PREF_FILE"
elif [[ -n "${CLAUDE_USER_DATA:-}" ]]; then
  DIR="$CLAUDE_USER_DATA/$NAME"; RULE="CLAUDE_USER_DATA"
elif [[ "$PATTERN" == overlay ]]; then
  DIR="${ROOT:-$HOME/.claude-user-data}/$NAME"; RULE="pattern overlay ($PREF_FILE)"
elif [[ "$PATTERN" == xdg ]]; then
  DIR="$XDG_ROOT/$NAME"; RULE="pattern xdg ($PREF_FILE)"
elif [[ "$PATTERN" == custom && -n "$ROOT" ]]; then
  DIR="$ROOT/$NAME"; RULE="pattern custom ($PREF_FILE)"
elif [[ "$PATTERN" == anthropic ]] && usable "${CLAUDE_PLUGIN_DATA:-}"; then
  DIR="$CLAUDE_PLUGIN_DATA"; RULE="pattern anthropic (CLAUDE_PLUGIN_DATA; deleted on uninstall)"
else
  [[ "$PATTERN" == anthropic ]] && WARN="pattern anthropic but CLAUDE_PLUGIN_DATA was not passed in; using the fallback"
  [[ -n "$PATTERN" && "$PATTERN" != anthropic && -z "$WARN" ]] && WARN="unrecognised PLUGIN_DATA_PATTERN '$PATTERN'; using the fallback"
  if [[ -d "$HOME/.claude-user-data" ]]; then
    DIR="$HOME/.claude-user-data/$NAME"; RULE="existing ~/.claude-user-data"
  elif [[ -d "$XDG_ROOT" ]]; then
    DIR="$XDG_ROOT/$NAME"; RULE="existing $XDG_ROOT"
  else
    DIR="$HOME/.claude-user-data/$NAME"; RULE="default"
  fi
fi

list_templates() {
  declare -A seen=()
  if [[ -d "$DIR/templates" ]]; then
    for f in "$DIR/templates"/$TEMPLATE_GLOB; do
      [[ -e "$f" ]] || continue
      b=$(basename "$f"); seen[$b]=1
      printf '%s\tuser\t%s\n' "$b" "$f"
    done
  fi
  for f in "$PLUGIN_ROOT/$BUILTIN_TEMPLATES"/$TEMPLATE_GLOB; do
    [[ -e "$f" ]] || continue
    b=$(basename "$f")
    [[ -n "${seen[$b]:-}" ]] && continue
    printf '%s\tbuiltin\t%s\n' "$b" "$f"
  done
}

case "${1:-}" in
  dir) echo "$DIR" ;;
  templates) list_templates ;;
  template)
    n="${2:?template name}"
    if [[ -e "$DIR/templates/$n" ]]; then echo "$DIR/templates/$n"
    elif [[ -e "$PLUGIN_ROOT/$BUILTIN_TEMPLATES/$n" ]]; then echo "$PLUGIN_ROOT/$BUILTIN_TEMPLATES/$n"
    else echo "no template named '$n'" >&2; exit 1; fi ;;
  "")
    echo "data_dir: $DIR"
    echo "rule: $RULE"
    echo "preference_file: $PREF_FILE ($([[ -f "$PREF_FILE" ]] && echo "pattern ${PATTERN:-unset}" || echo missing))"
    if [[ -n "$WARN" ]]; then echo "warning: $WARN"; fi
    echo "plugin_root: $PLUGIN_ROOT"
    echo "profile: $([[ -f "$DIR/profile.env" ]] && echo present || echo missing)"
    if [[ -d "$LEGACY" ]]; then echo "legacy_dir: $LEGACY (superseded; offer to move it)"; fi
    ;;
  *) echo "usage: $0 [dir|templates|template NAME]" >&2; exit 2 ;;
esac
