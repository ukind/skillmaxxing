#!/usr/bin/env sh
set -eu

usage() {
  cat >&2 <<'EOF'
Usage:
  ./scripts/install.sh [all|codex|opencode|claude|cursor|windsurf|gemini|continue|aider] /path/to/project
  ./scripts/install.sh codex-global
  ./scripts/install.sh --check [all|codex|opencode|claude|cursor|windsurf|gemini|continue|aider] /path/to/project
  ./scripts/install.sh --update [all|codex|opencode|claude|cursor|windsurf|gemini|continue|aider] /path/to/project
  ./scripts/install.sh --check codex-global
  ./scripts/install.sh --update codex-global

Examples:
  ./scripts/install.sh all .
  ./scripts/install.sh claude /path/to/project
  ./scripts/install.sh cursor /path/to/project
  ./scripts/install.sh codex-global
  ./scripts/install.sh --check all /path/to/project
  ./scripts/install.sh --update codex /path/to/project
EOF
  exit 1
}

[ "${1-}" ] || usage

ACTION="install"
case "$1" in
  --check)
    ACTION="check"
    shift
    ;;
  --update)
    ACTION="update"
    shift
    ;;
esac

[ "${1-}" ] || usage

TOOL="$1"
case "$ACTION" in
  install) RESULT_VERB="Installed" ;;
  check) RESULT_VERB="Checked" ;;
  update) RESULT_VERB="Updated" ;;
esac
ROOT_DIR=$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)
ABS_TARGET=""

if [ "$TOOL" != "codex-global" ]; then
  [ "${2-}" ] || usage
  TARGET_DIR="$2"
  ABS_TARGET=$(CDPATH= cd -- "$TARGET_DIR" 2>/dev/null && pwd || true)

  if [ -z "$ABS_TARGET" ]; then
    echo "Target directory does not exist: $TARGET_DIR" >&2
    exit 1
  fi
fi

copy_dir_once() {
  src="$1"
  dest="$2"

  if [ -e "$dest" ]; then
    return
  fi

  mkdir -p "$(dirname "$dest")"
  cp -R "$src" "$dest"
}

backup_path() {
  dest="$1"
  backup_root="$2"

  mkdir -p "$backup_root"
  backup_base="$backup_root/$(basename "$dest").bak.$(date +%Y%m%d%H%M%S)"
  backup="$backup_base"
  counter=1
  while [ -e "$backup" ]; do
    backup="$backup_base.$counter"
    counter=$((counter + 1))
  done
  mv "$dest" "$backup"
  echo "Existing install moved to $backup"
}

backup_copy() {
  src="$1"
  backup_root="$2"

  mkdir -p "$backup_root"
  backup_base="$backup_root/$(basename "$src").bak.$(date +%Y%m%d%H%M%S)"
  backup="$backup_base"
  counter=1
  while [ -e "$backup" ]; do
    backup="$backup_base.$counter"
    counter=$((counter + 1))
  done
  cp "$src" "$backup"
  echo "Existing file copied to $backup"
}

manage_dir() {
  src="$1"
  dest="$2"
  backup_root="$3"

  case "$ACTION" in
    install)
      copy_dir_once "$src" "$dest"
      ;;
    check)
      if [ ! -d "$dest" ] || ! diff -qr "$src" "$dest" >/dev/null 2>&1; then
        echo "Managed directory is missing or stale: $dest" >&2
        return 1
      fi
      ;;
    update)
      mkdir -p "$(dirname "$dest")"
      if [ -e "$dest" ]; then
        backup_path "$dest" "$backup_root"
      fi
      cp -R "$src" "$dest"
      ;;
  esac
}

copy_file_once() {
  src="$1"
  dest="$2"

  if [ -e "$dest" ]; then
    return
  fi

  mkdir -p "$(dirname "$dest")"
  cp "$src" "$dest"
}

manage_file() {
  src="$1"
  dest="$2"
  backup_root="$3"

  case "$ACTION" in
    install)
      copy_file_once "$src" "$dest"
      ;;
    check)
      if [ ! -f "$dest" ] || ! cmp -s "$src" "$dest"; then
        echo "Managed file is missing or stale: $dest" >&2
        return 1
      fi
      ;;
    update)
      mkdir -p "$(dirname "$dest")"
      if [ -e "$dest" ]; then
        backup_path "$dest" "$backup_root"
      fi
      cp "$src" "$dest"
      ;;
  esac
}

replace_dir_with_backup() {
  src="$1"
  dest="$2"
  backup_root="$3"

  mkdir -p "$(dirname "$dest")"

  if [ -e "$dest" ]; then
    backup_path "$dest" "$backup_root"
  fi

  cp -R "$src" "$dest"
}

manage_block() {
  dest="$1"
  marker="$2"
  block="$3"

  mkdir -p "$(dirname "$dest")"

  if [ -e "$dest" ] && grep -Fq "$marker" "$dest"; then
    current=$(awk -v start="$marker" '
      $0 == start { capture = 1 }
      capture { print }
      capture && $0 == "<!-- agent-skills-system:end -->" { exit }
    ' "$dest")
    if [ "$current" = "$block" ]; then
      return 0
    fi
    case "$ACTION" in
      install)
        return 0
        ;;
      check)
        echo "Managed adapter block is stale: $dest" >&2
        return 1
        ;;
      update)
        backup_copy "$dest" "$ABS_TARGET/.skillmaxxing-backups"
        block_file=$(mktemp)
        output_file=$(mktemp)
        printf '%s\n' "$block" > "$block_file"
        awk -v start="$marker" -v replacement="$block_file" '
          $0 == start {
            while ((getline line < replacement) > 0) print line
            close(replacement)
            replacing = 1
            next
          }
          replacing && $0 == "<!-- agent-skills-system:end -->" {
            replacing = 0
            next
          }
          !replacing { print }
        ' "$dest" > "$output_file"
        mv "$output_file" "$dest"
        rm -f "$block_file"
        return 0
        ;;
    esac
  fi

  if [ "$ACTION" = "check" ]; then
    echo "Managed adapter block is missing: $dest" >&2
    return 1
  fi

  if [ -e "$dest" ]; then
    printf '\n\n%s\n' "$block" >> "$dest"
  else
    printf '%s\n' "$block" > "$dest"
  fi
}

install_canonical_dir() {
  manage_dir \
    "$ROOT_DIR/agent-skills-system" \
    "$ABS_TARGET/agent-skills-system" \
    "$ABS_TARGET/.skillmaxxing-backups"
}

install_generic_skill_dir() {
  manage_dir \
    "$ROOT_DIR/agent-skills-system" \
    "$ABS_TARGET/.agents/skills/agent-skills-system" \
    "$ABS_TARGET/.skillmaxxing-backups"
}

install_claude_skill_dir() {
  manage_dir \
    "$ROOT_DIR/agent-skills-system" \
    "$ABS_TARGET/.claude/skills/agent-skills-system" \
    "$ABS_TARGET/.skillmaxxing-backups"
}

install_codex_global_skill() {
  codex_home="${CODEX_HOME:-$HOME/.codex}"
  if [ "$ACTION" = "install" ]; then
    replace_dir_with_backup \
      "$ROOT_DIR/agent-skills-system" \
      "$codex_home/skills/agent-skills-system" \
      "$codex_home/skill-backups"
    return
  fi
  manage_dir \
    "$ROOT_DIR/agent-skills-system" \
    "$codex_home/skills/agent-skills-system" \
    "$codex_home/skill-backups"
}

install_agents_adapter() {
  block=$(cat <<'EOF'
<!-- agent-skills-system:start -->
## Agent Skills System

CRITICAL: For agent design, routing, mode selection, or skills work, read `agent-skills-system/SKILL.md` before proceeding.

- Keep one active mode per phase
- Treat the skill file as the source of truth
- If local project rules and the skill disagree, project-specific constraints win
<!-- agent-skills-system:end -->
EOF
)
  manage_block "$ABS_TARGET/AGENTS.md" "<!-- agent-skills-system:start -->" "$block"
}

install_claude_adapter() {
  block=$(cat <<'EOF'
<!-- agent-skills-system:start -->

@agent-skills-system/SKILL.md
<!-- agent-skills-system:end -->
EOF
)
  manage_block "$ABS_TARGET/CLAUDE.md" "<!-- agent-skills-system:start -->" "$block"
}

install_gemini_adapter() {
  block=$(cat <<'EOF'
<!-- agent-skills-system:start -->

@agent-skills-system/SKILL.md
<!-- agent-skills-system:end -->
EOF
)
  manage_block "$ABS_TARGET/GEMINI.md" "<!-- agent-skills-system:start -->" "$block"
}

install_continue_adapter() {
  manage_file \
    "$ROOT_DIR/.continue/rules/agent-skills-system.md" \
    "$ABS_TARGET/.continue/rules/agent-skills-system.md" \
    "$ABS_TARGET/.skillmaxxing-backups"
}

install_cursor_adapter() {
  manage_file \
    "$ROOT_DIR/templates/cursor/agent-skills-system.mdc" \
    "$ABS_TARGET/.cursor/rules/agent-skills-system.mdc" \
    "$ABS_TARGET/.skillmaxxing-backups"
}

install_windsurf_adapter() {
  manage_file \
    "$ROOT_DIR/templates/windsurf/agent-skills-system.md" \
    "$ABS_TARGET/.windsurf/rules/agent-skills-system.md" \
    "$ABS_TARGET/.skillmaxxing-backups"
}

install_aider_adapter() {
  manage_file \
    "$ROOT_DIR/CONVENTIONS.md" \
    "$ABS_TARGET/CONVENTIONS.md" \
    "$ABS_TARGET/.skillmaxxing-backups"

  if [ -e "$ABS_TARGET/.aider.conf.yml" ]; then
    if grep -Fq "agent-skills-system/SKILL.md" "$ABS_TARGET/.aider.conf.yml"; then
      return 0
    fi
    if [ "$ACTION" = "check" ]; then
      echo "Existing .aider.conf.yml does not reference agent-skills-system/SKILL.md" >&2
      return 1
    fi
    echo "Existing .aider.conf.yml found. Add these read entries manually if needed:" >&2
    echo "read:" >&2
    echo "  - CONVENTIONS.md" >&2
    echo "  - agent-skills-system/SKILL.md" >&2
    return
  fi

  manage_file \
    "$ROOT_DIR/.aider.conf.yml" \
    "$ABS_TARGET/.aider.conf.yml" \
    "$ABS_TARGET/.skillmaxxing-backups"
}

install_shared_stack() {
  install_canonical_dir
  install_generic_skill_dir
  install_agents_adapter
  install_claude_adapter
  install_gemini_adapter
  install_continue_adapter
  install_aider_adapter
}

case "$TOOL" in
  all)
    install_shared_stack
    echo "$RESULT_VERB shared cross-tool adapters at $ABS_TARGET"
    echo "Covers Codex, OpenCode, Claude Code, Cursor, Windsurf, Gemini CLI, Continue, and Aider."
    echo "For native Cursor or Windsurf rule files, run:"
    echo "  ./scripts/install.sh cursor $ABS_TARGET"
    echo "  ./scripts/install.sh windsurf $ABS_TARGET"
    ;;
  codex)
    install_canonical_dir
    install_agents_adapter
    echo "$RESULT_VERB for Codex at $ABS_TARGET"
    ;;
  codex-global)
    install_codex_global_skill
    echo "$RESULT_VERB global Codex skill at ${CODEX_HOME:-$HOME/.codex}/skills/agent-skills-system"
    ;;
  opencode)
    install_canonical_dir
    install_generic_skill_dir
    install_agents_adapter
    echo "$RESULT_VERB for OpenCode at $ABS_TARGET"
    ;;
  claude)
    install_claude_skill_dir
    echo "$RESULT_VERB native Claude Code skill at $ABS_TARGET"
    ;;
  cursor)
    install_canonical_dir
    install_cursor_adapter
    echo "$RESULT_VERB native Cursor rule at $ABS_TARGET"
    ;;
  windsurf)
    install_canonical_dir
    install_windsurf_adapter
    echo "$RESULT_VERB native Windsurf rule at $ABS_TARGET"
    ;;
  gemini)
    install_canonical_dir
    install_generic_skill_dir
    install_gemini_adapter
    echo "$RESULT_VERB for Gemini CLI at $ABS_TARGET"
    ;;
  continue)
    install_canonical_dir
    install_continue_adapter
    echo "$RESULT_VERB for Continue at $ABS_TARGET"
    ;;
  aider)
    install_canonical_dir
    install_aider_adapter
    echo "$RESULT_VERB for Aider at $ABS_TARGET"
    ;;
  *)
    usage
    ;;
esac

if [ "$ACTION" = "check" ]; then
  echo "skillmaxxing installation is current"
fi
