#!/usr/bin/env sh
set -eu

ROOT_DIR=$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)
TMP_ROOT=$(mktemp -d)
trap 'rm -rf "$TMP_ROOT"' EXIT HUP INT TERM

TARGET="$TMP_ROOT/project"
mkdir -p "$TARGET"
printf '# Existing project rules\n' > "$TARGET/AGENTS.md"
printf '# Existing Claude rules\n' > "$TARGET/CLAUDE.md"

"$ROOT_DIR/scripts/install.sh" all "$TARGET" >/dev/null
"$ROOT_DIR/scripts/install.sh" --check all "$TARGET" >/dev/null

grep -Fq '# Existing project rules' "$TARGET/AGENTS.md"
grep -Fq '<!-- agent-skills-system:start -->' "$TARGET/AGENTS.md"
test "$(grep -Fc '<!-- agent-skills-system:start -->' "$TARGET/AGENTS.md")" -eq 1
grep -Fq '# Existing Claude rules' "$TARGET/CLAUDE.md"
test "$(grep -Fc '<!-- agent-skills-system:start -->' "$TARGET/CLAUDE.md")" -eq 1
cmp -s "$ROOT_DIR/agent-skills-system/VERSION" "$TARGET/agent-skills-system/VERSION"
cmp -s "$ROOT_DIR/agent-skills-system/VERSION" "$TARGET/.agents/skills/agent-skills-system/VERSION"

"$ROOT_DIR/scripts/install.sh" claude "$TARGET" >/dev/null
"$ROOT_DIR/scripts/install.sh" --check claude "$TARGET" >/dev/null
cmp -s "$ROOT_DIR/agent-skills-system/VERSION" "$TARGET/.claude/skills/agent-skills-system/VERSION"
grep -Fq '# Existing Claude rules' "$TARGET/CLAUDE.md"

printf '\nstale\n' >> "$TARGET/.claude/skills/agent-skills-system/SKILL.md"
if "$ROOT_DIR/scripts/install.sh" --check claude "$TARGET" >/dev/null 2>&1; then
  echo "stale Claude skill unexpectedly passed --check" >&2
  exit 1
fi
"$ROOT_DIR/scripts/install.sh" --update claude "$TARGET" >/dev/null
"$ROOT_DIR/scripts/install.sh" --check claude "$TARGET" >/dev/null
test -n "$(find "$TARGET/.skillmaxxing-backups" -maxdepth 1 -name 'agent-skills-system.bak.*' -print -quit)"

printf '\nstale\n' >> "$TARGET/agent-skills-system/SKILL.md"
if "$ROOT_DIR/scripts/install.sh" --check codex "$TARGET" >/dev/null 2>&1; then
  echo "stale install unexpectedly passed --check" >&2
  exit 1
fi

"$ROOT_DIR/scripts/install.sh" --update all "$TARGET" >/dev/null
"$ROOT_DIR/scripts/install.sh" --check all "$TARGET" >/dev/null
test "$(find "$TARGET/.skillmaxxing-backups" -maxdepth 1 -name 'agent-skills-system.bak.*' | wc -l)" -ge 2

sed -i 's/Keep one active mode per phase/stale managed instruction/' "$TARGET/AGENTS.md"
if "$ROOT_DIR/scripts/install.sh" --check codex "$TARGET" >/dev/null 2>&1; then
  echo "stale managed block unexpectedly passed --check" >&2
  exit 1
fi
"$ROOT_DIR/scripts/install.sh" --update codex "$TARGET" >/dev/null
"$ROOT_DIR/scripts/install.sh" --check codex "$TARGET" >/dev/null
grep -Fq '# Existing project rules' "$TARGET/AGENTS.md"
grep -Fq 'Keep one active mode per phase' "$TARGET/AGENTS.md"
test -n "$(find "$TARGET/.skillmaxxing-backups" -maxdepth 1 -name 'AGENTS.md.bak.*' -print -quit)"

CODEX_HOME="$TMP_ROOT/codex-home" "$ROOT_DIR/scripts/install.sh" codex-global >/dev/null
CODEX_HOME="$TMP_ROOT/codex-home" "$ROOT_DIR/scripts/install.sh" --check codex-global >/dev/null
CODEX_HOME="$TMP_ROOT/codex-home" "$ROOT_DIR/scripts/install.sh" --update codex-global >/dev/null
test -n "$(find "$TMP_ROOT/codex-home/skill-backups" -maxdepth 1 -name 'agent-skills-system.bak.*' -print -quit)"

echo "installer tests passed"
