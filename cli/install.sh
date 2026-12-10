#!/usr/bin/env bash
# Install the QuikB public frontend agent skill into a project.
#
# Usage:
#   curl -fsSL https://raw.githubusercontent.com/Quantiq-Software/quikb-skill/main/cli/install.sh | bash
#   curl -fsSL .../install.sh | bash -s -- --ref=v1.0.2 --tools=opencode,claude
#
# Flags:
#   --ref=REF        Branch, tag or commit to install (default: main)
#   --tools=IDS      Comma-separated harness ids, or "all" (default: detect)
#   --force          Replace an existing installation
#   --dry-run        Print what would happen and write nothing
#   --uninstall      Remove what the manifest says this script installed
#   --help           Show this help text
#
# Environment equivalents: REF, TOOLS.
# Installs into the current project only. Never writes outside it.

set -euo pipefail

REPO="Quantiq-Software/quikb-skill"
SKILL_NAME="quikb-skill"
DEFAULT_REF="main"
MANIFEST_DIR=".quikb-skill"
MANIFEST="$MANIFEST_DIR/manifest.json"

REF="${REF:-$DEFAULT_REF}"
TOOLS="${TOOLS:-}"
FORCE=0
DRY_RUN=0
UNINSTALL=0

log() { printf '%s\n' "$*"; }
warn() { printf 'warning: %s\n' "$*" >&2; }
die() { printf 'error: %s\n' "$*" >&2; exit 1; }

usage() {
  cat <<'EOF'
Install the QuikB public frontend agent skill.

Usage: install.sh [options]

  --ref=REF        Branch, tag or commit to install (default: main)
  --tools=IDS      Comma-separated harness ids, or "all" (default: detect)
  --force          Replace an existing installation
  --dry-run        Print what would happen and write nothing
  --uninstall      Remove what the manifest says this script installed
  --help           Show this help text

Harness ids:
  claude, codex, opencode, cursor, dsh, pi, gemini, copilot,
  antigravity, grok, kiro, qwen

Examples:
  bash install.sh
  bash install.sh --tools=opencode,claude
  bash install.sh --ref=v1.0.2 --force
  bash install.sh --uninstall --dry-run
EOF
}

while [ $# -gt 0 ]; do
  case "$1" in
    --ref=*) REF="${1#*=}" ;;
    --ref)
      shift
      [ $# -gt 0 ] || die "--ref requires a value"
      REF="$1"
      ;;
    --tools=*) TOOLS="${1#*=}" ;;
    --tools)
      shift
      [ $# -gt 0 ] || die "--tools requires a value"
      TOOLS="$1"
      ;;
    --force|-f) FORCE=1 ;;
    --dry-run|-n) DRY_RUN=1 ;;
    --uninstall) UNINSTALL=1 ;;
    --help|-h) usage; exit 0 ;;
    *) die "unknown option: $1 (try --help)" ;;
  esac
  shift
done

PROJECT_ROOT="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"
cd "$PROJECT_ROOT"

tool_dir() {
  case "$1" in
    claude|claude-code) echo ".claude/skills" ;;
    codex|agents) echo ".agents/skills" ;;
    opencode) echo ".opencode/skills" ;;
    cursor) echo ".cursor/skills" ;;
    dsh|deepseek) echo ".dsh/skills" ;;
    pi) echo ".pi/skills" ;;
    gemini) echo ".gemini/skills" ;;
    copilot|github-copilot) echo ".github/skills" ;;
    antigravity) echo ".agent/skills" ;;
    grok) echo ".grok/skills" ;;
    kiro) echo ".kiro/skills" ;;
    qwen) echo ".qwen/skills" ;;
    *) return 1 ;;
  esac
}

all_tools() {
  echo "claude codex opencode cursor dsh pi gemini copilot antigravity grok kiro qwen"
}

manifest_targets() {
  [ -f "$MANIFEST" ] || return 1
  local in_targets=0 line target
  while IFS= read -r line; do
    case "$line" in
      *'"targets": ['*) in_targets=1; continue ;;
    esac
    [ "$in_targets" = 1 ] || continue
    case "$line" in
      *']'*) break ;;
    esac
    target="$(printf '%s' "$line" | tr -d ' ",')"
    [ -n "$target" ] && printf '%s\n' "$target"
  done < "$MANIFEST"
}

if [ "$UNINSTALL" = 1 ]; then
  [ -f "$MANIFEST" ] || die "no $MANIFEST found; nothing to uninstall"
  targets="$(manifest_targets || true)"
  [ -n "$targets" ] || die "no targets recorded in $MANIFEST"

  while IFS= read -r target; do
    case "$target" in
      */skills/"$SKILL_NAME") ;;
      *) warn "refusing to remove unexpected path: $target"; continue ;;
    esac
    if [ ! -e "$target" ]; then
      log "already absent: $target"
      continue
    fi
    if [ "$DRY_RUN" = 1 ]; then
      log "would remove: $target"
    else
      rm -rf "$target"
      log "removed: $target"
    fi
  done <<EOF
$targets
EOF

  if [ "$DRY_RUN" = 1 ]; then
    log "would remove: $MANIFEST_DIR"
  else
    rm -rf "$MANIFEST_DIR"
    log "removed: $MANIFEST_DIR"
  fi
  exit 0
fi

command -v curl >/dev/null 2>&1 || die "curl is required"
command -v tar >/dev/null 2>&1 || die "tar is required"

# Pick the target harness directories.
targets=()
if [ -n "$TOOLS" ]; then
  ids="$(printf '%s' "$TOOLS" | tr ',' ' ')"
  for id in $ids; do
    if [ "$id" = "all" ]; then
      for tool in $(all_tools); do
        targets+=("$(tool_dir "$tool")")
      done
      continue
    fi
    dir="$(tool_dir "$id")" || die "unknown harness: $id (try --help)"
    targets+=("$dir")
  done
else
  for tool in $(all_tools); do
    dir="$(tool_dir "$tool")"
    if [ -d "${dir%/skills}" ]; then
      targets+=("$dir")
    fi
  done
  if [ ${#targets[@]} -eq 0 ]; then
    targets=(".agents/skills")
    log "No known agent directory found; installing to .agents/skills."
  fi
fi

# Deduplicate while preserving order (bash 3.2 compatible).
unique_targets=()
for dir in "${targets[@]}"; do
  case " ${unique_targets[*]:-} " in
    *" $dir "*) ;;
    *) unique_targets+=("$dir") ;;
  esac
done
targets=("${unique_targets[@]}")

for dir in "${targets[@]}"; do
  case "$dir" in
    */skills) ;;
    *) die "internal error: unexpected skills directory: $dir" ;;
  esac
done

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

url="https://codeload.github.com/$REPO/tar.gz/$REF"
archive="$tmp/archive.tar.gz"
log "Downloading $REPO@$REF..."
curl -fsSL "$url" -o "$archive" || die "download failed: $url"

mkdir -p "$tmp/src"
tar -xzf "$archive" -C "$tmp/src" || die "could not extract the archive"

src="$(find "$tmp/src" -mindepth 1 -maxdepth 1 -type d | head -n 1)"
[ -n "$src" ] || die "unexpected archive layout"
skill_src="$src/skills/$SKILL_NAME"
[ -f "$skill_src/SKILL.md" ] || die "archive does not contain skills/$SKILL_NAME"

version="$(sed -n 's/^  version: "\(.*\)"$/\1/p' "$skill_src/SKILL.md" | head -n 1)"
[ -n "$version" ] || die "could not read metadata.version from SKILL.md"

log "QuikB skill version: $version"

installed=()
skipped=()
for dir in "${targets[@]}"; do
  target="$dir/$SKILL_NAME"
  if [ -e "$target" ] && [ "$FORCE" != 1 ]; then
    skipped+=("$target")
    continue
  fi
  if [ "$DRY_RUN" = 1 ]; then
    log "would install: $target"
  else
    mkdir -p "$dir"
    rm -rf "$target"
    cp -R "$skill_src" "$target"
    log "installed: $target"
  fi
  installed+=("$target")
done

if [ ${#skipped[@]} -gt 0 ]; then
  for target in "${skipped[@]}"; do
    warn "already exists, skipped: $target (use --force to replace)"
  done
fi

if [ "$DRY_RUN" = 1 ]; then
  log "Dry run complete; nothing was written."
  exit 0
fi

if [ ${#installed[@]} -eq 0 ]; then
  log "Nothing installed."
  exit 0
fi

mkdir -p "$MANIFEST_DIR"
{
  printf '{\n'
  printf '  "version": "%s",\n' "$version"
  printf '  "ref": "%s",\n' "$REF"
  printf '  "installed_at": "%s",\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)"
  printf '  "targets": [\n'
  first=1
  for target in "${installed[@]}"; do
    if [ "$first" = 1 ]; then
      first=0
    else
      printf ',\n'
    fi
    printf '    "%s"' "$target"
  done
  printf '\n  ]\n}\n'
} > "$MANIFEST"

log "QuikB skill v$version installed. Reload your agent and use @$SKILL_NAME."
log "Recorded installs in $MANIFEST."