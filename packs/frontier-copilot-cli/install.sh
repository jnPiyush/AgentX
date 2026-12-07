#!/usr/bin/env bash
# Frontier Copilot CLI Plugin v9.10.0 - Installer (Bash)
# Standalone plugin for GitHub Copilot CLI.
# Does NOT require the Frontier VS Code extension or the core install.
#
# Usage:
#   bash packs/frontier-copilot-cli/install.sh [options]
#
# Options:
#   -t, --target <path>    Target workspace (default: current directory)
#   -s, --source <path>    Frontier repo root (default: auto-detect)
#   -c, --include-cli      Also install the Frontier CLI (.frontier/runtime)
#   -f, --force            Overwrite existing files
#   -n, --dry-run          Show what would be copied
#   -h, --help             Show this help
set -euo pipefail

VERSION="9.10.0"
TARGET="$(pwd)"
SOURCE=""
INCLUDE_CLI=false
GRAPH_PARSERS=false
FORCE=false
DRY_RUN=false
RUNTIME_BUNDLE_ROOT=".github/frontier/.frontier/runtime"
RUNTIME_BUNDLE_FILES=(
  "frontier.ps1"
  "frontier.sh"
  "frontier-cli.ps1"
  "agentic-runner.ps1"
  "agentic-runner-core.ps1"
  "agentic-runner-providers.ps1"
  "agentic-runner-session-summary.ps1"
  "agentic-runner-loop-state.ps1"
  "agentic-runner-models.ps1"
  "agentic-runner-usage.ps1"
  "agentic-runner-tools.ps1"
  "agentic-runner-api.ps1"
  "agentic-runner-claude-code.ps1"
  "agentic-runner-llm.ps1"
  "agentic-runner-agents.ps1"
  "agentic-runner-sessions.ps1"
  "agentic-runner-boundaries.ps1"
  "agentic-runner-clarification.ps1"
  "agentic-runner-self-review.ps1"
  "agentic-runner-clarification-loop.ps1"
  "agentic-runner-learnings.ps1"
  "agentic-runner-hydrafusion.ps1"
  "agentic-runner-loop.ps1"
  "guided-interaction.ps1"
  "repository-context.ps1"
  "repository-symbols.ps1"
  "repository-retrieval.ps1"
  "repository-parser-worker.ps1"
  "repository-process.cs"
  "workspace-sandbox.ps1"
  "workspace-state.ps1"
  "loop-engineering.ps1"
  "loop-static-checks.js"
  "repository-parser/index.js"
  "repository-parser/package.json"
  "repository-parser/package-lock.json"
  "hydrafusion.ps1"
  "hydrafusion-policy.ps1"
  "hydrafusion-protocol.ps1"
  "hydrafusion-workspace.ps1"
  "local-issue-manager.ps1"
  "local-issue-manager.sh"
)
RUNTIME_STATE_DIRS=(
  ".frontier/state"
  ".frontier/issues"
  ".frontier/digests"
  ".frontier/sessions"
  "docs/artifacts/prd"
  "docs/artifacts/adr"
  "docs/artifacts/specs"
  "docs/artifacts/reviews"
  "docs/artifacts/reviews/findings"
  "docs/artifacts/learnings"
  "docs/ux"
  "docs/execution/plans"
  "docs/execution/progress"
  "memories"
  "memories/session"
)

# -- Colors ----------------------------------------------------------------

RED='\033[0;31m'
GREEN='\033[0;32m'
CYAN='\033[0;36m'
GRAY='\033[0;90m'
YELLOW='\033[0;33m'
NC='\033[0m'

ok()   { echo -e "${GREEN}[OK]${NC} $1"; }
skip() { echo -e "${GRAY}[SKIP]${NC} $1"; }
info() { echo -e "${CYAN}[INFO]${NC} $1"; }
err()  { echo -e "${RED}[FAIL]${NC} $1"; }

# -- Parse args ------------------------------------------------------------

while [[ $# -gt 0 ]]; do
  case "$1" in
    -t|--target) TARGET="$2"; shift 2 ;;
    -s|--source) SOURCE="$2"; shift 2 ;;
    -c|--include-cli) INCLUDE_CLI=true; shift ;;
    --graph-parsers) GRAPH_PARSERS=true; shift ;;
    -f|--force) FORCE=true; shift ;;
    -n|--dry-run) DRY_RUN=true; shift ;;
    -h|--help)
      echo "Usage: bash install.sh [-t target] [-s source] [-c] [-f] [-n] [-h]"
      echo "  -t, --target      Target workspace (default: cwd)"
      echo "  -s, --source      Frontier repo root (default: auto-detect)"
      echo "  -c, --include-cli Install the Frontier CLI (.frontier/runtime)"
      echo "  -f, --force       Overwrite existing files"
      echo "  -n, --dry-run     Preview without changes"
      exit 0
      ;;
    *) err "Unknown option: $1"; exit 1 ;;
  esac
done

# -- Auto-detect source ---------------------------------------------------

if [ -z "$SOURCE" ]; then
  SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
  CANDIDATE="$SCRIPT_DIR"
  for _ in 1 2 3 4 5; do
    if [ -d "$CANDIDATE/.github/agents" ]; then
      SOURCE="$CANDIDATE"
      break
    fi
    CANDIDATE="$(dirname "$CANDIDATE")"
  done
  if [ -z "$SOURCE" ]; then
    err "Cannot auto-detect Frontier source. Use -s to specify the repo root."
    exit 1
  fi
fi

if [ ! -d "$SOURCE/.github/agents" ]; then
  err "Source does not contain .github/agents/: $SOURCE"
  exit 1
fi

SOURCE="$(cd "$SOURCE" && pwd)"
mkdir -p "$TARGET"
TARGET="$(cd "$TARGET" && pwd)"

# -- Helpers ---------------------------------------------------------------

TOTAL_COPIED=0
TOTAL_SKIPPED=0

# Parameter expansion and the existence check avoid a dirname and a mkdir process
# per file; under Git Bash on Windows those launches dominated install time.
ensure_parent_dir() {
  local dir="${1%/*}"
  [ -d "$dir" ] || mkdir -p "$dir"
}

copy_tree() {
  local src_dir="$1"
  local dest_dir="$2"
  local copied=0
  local skipped=0

  if [ ! -d "$src_dir" ]; then
    err "Source not found: $src_dir"
    return
  fi

  while IFS= read -r -d '' file; do
    local rel="${file#$src_dir/}"
    local dest="$dest_dir/$rel"

    if [ -f "$dest" ] && [ "$FORCE" = false ]; then
      skipped=$((skipped + 1))
      continue
    fi

    if [ "$DRY_RUN" = true ]; then
      echo "  Would copy: $rel"
      copied=$((copied + 1))
      continue
    fi

    ensure_parent_dir "$dest"
    cp "$file" "$dest"
    copied=$((copied + 1))
  done < <(find "$src_dir" -type f -print0)

  TOTAL_COPIED=$((TOTAL_COPIED + copied))
  TOTAL_SKIPPED=$((TOTAL_SKIPPED + skipped))
  ok "$3: $copied copied, $skipped skipped"
}

copy_file() {
  local src="$SOURCE/$1"
  local dest="$TARGET/$2"

  if [ ! -f "$src" ]; then return; fi

  if [ -f "$dest" ] && [ "$FORCE" = false ]; then
    TOTAL_SKIPPED=$((TOTAL_SKIPPED + 1))
    return
  fi

  if [ "$DRY_RUN" = true ]; then
    echo "  Would copy: $1"
    TOTAL_COPIED=$((TOTAL_COPIED + 1))
    return
  fi

  ensure_parent_dir "$dest"
  cp "$src" "$dest"
  TOTAL_COPIED=$((TOTAL_COPIED + 1))
}

write_file_if_needed() {
  local dest="$1"
  local content="$2"

  if [ -f "$dest" ] && [ "$FORCE" = false ]; then
    TOTAL_SKIPPED=$((TOTAL_SKIPPED + 1))
    return
  fi

  if [ "$DRY_RUN" = true ]; then
    echo "  Would write: ${dest#$TARGET/}"
    TOTAL_COPIED=$((TOTAL_COPIED + 1))
    return
  fi

  ensure_parent_dir "$dest"
  printf '%s' "$content" > "$dest"
  TOTAL_COPIED=$((TOTAL_COPIED + 1))
}

install_cli_runtime_bundle() {
  local copied_before=$TOTAL_COPIED
  local skipped_before=$TOTAL_SKIPPED

  for file_name in "${RUNTIME_BUNDLE_FILES[@]}"; do
    copy_file ".frontier/runtime/$file_name" "$RUNTIME_BUNDLE_ROOT/$file_name"
  done
  for module_path in "$SOURCE"/.frontier/runtime/cli/*.ps1; do
    [ -f "$module_path" ] || continue
    module_name="$(basename "$module_path")"
    copy_file ".frontier/runtime/cli/$module_name" "$RUNTIME_BUNDLE_ROOT/cli/$module_name"
  done
  copy_file "scripts/scrub.ps1" ".github/frontier/scripts/scrub.ps1"
  copy_file "scripts/score-code-quality.ps1" ".github/frontier/scripts/score-code-quality.ps1"
  copy_file "evaluation/rubrics/code-quality.md" ".github/frontier/evaluation/rubrics/code-quality.md"
  copy_file "scripts/score-stage-gate.ps1" ".github/frontier/scripts/score-stage-gate.ps1"
  copy_file "evaluation/rubrics/stage-gates.json" ".github/frontier/evaluation/rubrics/stage-gates.json"

  ok "CLI runtime: $((TOTAL_COPIED - copied_before)) copied, $((TOTAL_SKIPPED - skipped_before)) skipped"
}

install_starter_memories() {
  copy_tree "$SOURCE/.frontier/runtime/templates/memories" "$TARGET/memories" "Starter memories"
}

initialize_workspace_cli_state() {
  local now
  now="$(date -u +%Y-%m-%dT%H:%M:%SZ)"

  if [ "$DRY_RUN" = false ]; then
    FRONTIER_WORKSPACE_ROOT="$TARGET" pwsh -NoProfile -File "$TARGET/$RUNTIME_BUNDLE_ROOT/frontier-cli.ps1" version
  fi

  for dir in "${RUNTIME_STATE_DIRS[@]}"; do
    if [ "$DRY_RUN" = false ]; then
      mkdir -p "$TARGET/$dir"
    fi
  done

  local status_path="$TARGET/.frontier/state/agent-status.json"
  if [ ! -f "$status_path" ]; then
    if [ "$DRY_RUN" = true ]; then
      echo "  Would write: .frontier/state/agent-status.json"
    else
      cat > "$status_path" <<'EOF'
{
  "product-manager": { "status": "idle", "issue": null, "lastActivity": null },
  "ux-designer": { "status": "idle", "issue": null, "lastActivity": null },
  "architect": { "status": "idle", "issue": null, "lastActivity": null },
  "engineer": { "status": "idle", "issue": null, "lastActivity": null },
  "reviewer": { "status": "idle", "issue": null, "lastActivity": null },
  "devops-engineer": { "status": "idle", "issue": null, "lastActivity": null },
  "auto-fix-reviewer": { "status": "idle", "issue": null, "lastActivity": null },
  "data-scientist": { "status": "idle", "issue": null, "lastActivity": null },
  "tester": { "status": "idle", "issue": null, "lastActivity": null },
  "fabric-engineer": { "status": "idle", "issue": null, "lastActivity": null },
  "power-platform-builder": { "status": "idle", "issue": null, "lastActivity": null },
  "consulting-research": { "status": "idle", "issue": null, "lastActivity": null },
  "powerbi-analyst": { "status": "idle", "issue": null, "lastActivity": null }
}
EOF
    fi
  fi

  local created="$now"
  local next_issue_number=1
  if [ -f "$TARGET/.frontier/config.json" ]; then
    local existing_created
    local existing_next_issue
    existing_created="$(sed -n 's/.*"created"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' "$TARGET/.frontier/config.json" | head -n 1)"
    existing_next_issue="$(sed -n 's/.*"nextIssueNumber"[[:space:]]*:[[:space:]]*\([0-9][0-9]*\).*/\1/p' "$TARGET/.frontier/config.json" | head -n 1)"
    if [ -n "$existing_created" ]; then
      created="$existing_created"
    fi
    if [ -n "$existing_next_issue" ]; then
      next_issue_number="$existing_next_issue"
    fi
    if [ -z "$created" ]; then
      created="$now"
    fi
  fi

  local installed_at="$now"
  if [ -f "$TARGET/.frontier/version.json" ]; then
    local existing_installed_at
    existing_installed_at="$(sed -n 's/.*"installedAt"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' "$TARGET/.frontier/version.json" | head -n 1)"
    if [ -n "$existing_installed_at" ]; then
      installed_at="$existing_installed_at"
    fi
  fi

  if [ "$DRY_RUN" = false ]; then
    if [ ! -f "$TARGET/.frontier/config.json" ]; then
    cat > "$TARGET/.frontier/config.json" <<EOF
{
  "provider": "local",
  "integration": "local",
  "mode": "local",
  "enforceIssues": false,
  "nextIssueNumber": $next_issue_number,
  "created": "$created",
  "updatedAt": "$now"
}
EOF
    fi

    cat > "$TARGET/.frontier/version.json" <<EOF
{
  "version": "$VERSION",
  "provider": "local",
  "mode": "local",
  "integration": "local",
  "installedAt": "$installed_at",
  "updatedAt": "$now"
}
EOF
  fi
}

install_workspace_cli_wrappers() {
  local frontier_ps1='#!/usr/bin/env pwsh
$ErrorActionPreference = '\''Stop'\''
$workspaceRoot = (Resolve-Path (Join-Path $PSScriptRoot '\''../..'\'')).Path
$env:FRONTIER_WORKSPACE_ROOT = $workspaceRoot
& (Join-Path $workspaceRoot '\''.github\\frontier\\.frontier\\runtime\\frontier.ps1'\'') @args
$succeeded = $?
$exitCode = if (Test-Path variable:LASTEXITCODE) { $LASTEXITCODE } else { 0 }
if ($succeeded) { $exitCode = 0 } elseif ($exitCode -eq 0) { $exitCode = 1 }
exit $exitCode
'
  local issue_ps1='#!/usr/bin/env pwsh
$ErrorActionPreference = '\''Stop'\''
$workspaceRoot = (Resolve-Path (Join-Path $PSScriptRoot '\''../..'\'')).Path
$env:FRONTIER_WORKSPACE_ROOT = $workspaceRoot
& (Join-Path $workspaceRoot '\''.github\\frontier\\.frontier\\runtime\\local-issue-manager.ps1'\'') @args
$succeeded = $?
$exitCode = if (Test-Path variable:LASTEXITCODE) { $LASTEXITCODE } else { 0 }
if ($succeeded) {
 $exitCode = 0
} elseif ($exitCode -eq 0) {
 $exitCode = 1
}
exit $exitCode
'
  local frontier_sh='#!/usr/bin/env bash
set -euo pipefail

workspace_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
export FRONTIER_WORKSPACE_ROOT="$workspace_root"
exec "$workspace_root/.github/frontier/.frontier/runtime/frontier.sh" "$@"
'
  local issue_sh='#!/usr/bin/env bash
set -euo pipefail

workspace_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
export FRONTIER_WORKSPACE_ROOT="$workspace_root"
exec "$workspace_root/.github/frontier/.frontier/runtime/local-issue-manager.sh" "$@"
'

  local copied_before=$TOTAL_COPIED
  local skipped_before=$TOTAL_SKIPPED
  write_file_if_needed "$TARGET/.frontier/runtime/frontier.ps1" "$frontier_ps1"
  write_file_if_needed "$TARGET/.frontier/runtime/frontier.sh" "$frontier_sh"
  write_file_if_needed "$TARGET/.frontier/runtime/local-issue-manager.ps1" "$issue_ps1"
  write_file_if_needed "$TARGET/.frontier/runtime/local-issue-manager.sh" "$issue_sh"
  ok "CLI wrappers: $((TOTAL_COPIED - copied_before)) copied, $((TOTAL_SKIPPED - skipped_before)) skipped"
}

# -- Banner ----------------------------------------------------------------

echo ""
echo -e "${CYAN}============================================${NC}"
echo -e "${CYAN}| Frontier Copilot CLI Plugin v${VERSION}        |${NC}"
echo -e "${CYAN}| Standalone plugin for GitHub Copilot CLI |${NC}"
echo -e "${CYAN}============================================${NC}"
echo ""
info "Source : $SOURCE"
info "Target : $TARGET"
info "Force  : $FORCE"
info "CLI    : $INCLUDE_CLI"
echo ""

# -- Copy artifacts --------------------------------------------------------

info "Installing agents..."
copy_tree "$SOURCE/.github/agents" "$TARGET/.github/agents" "Agents"

info "Installing skills..."
copy_tree "$SOURCE/.github/skills" "$TARGET/.github/skills" "Skills"

info "Installing instructions..."
copy_tree "$SOURCE/.github/instructions" "$TARGET/.github/instructions" "Instructions"

info "Installing prompts..."
copy_tree "$SOURCE/.github/prompts" "$TARGET/.github/prompts" "Prompts"

info "Installing templates..."
copy_tree "$SOURCE/.github/templates" "$TARGET/.github/templates" "Templates"

info "Installing schemas..."
copy_tree "$SOURCE/.github/schemas" "$TARGET/.github/schemas" "Schemas"

info "Installing registries..."
copy_tree "$SOURCE/.github/registries" "$TARGET/.github/registries" "Registries"

info "Installing hooks..."
copy_tree "$SOURCE/.github/hooks" "$TARGET/.github/hooks" "Hooks"

info "Installing plugins..."
copy_tree "$SOURCE/.frontier/runtime/plugins" "$TARGET/.frontier/runtime/plugins" "Plugins"

info "Installing guides..."
copy_tree "$SOURCE/docs/guides" "$TARGET/docs/guides" "Guides"

info "Installing scripts..."
copy_file ".frontier/runtime/workspace-state.ps1" ".frontier/runtime/workspace-state.ps1"
copy_file "scripts/budget.ps1" "scripts/budget.ps1"
copy_file "scripts/score-output.ps1" "scripts/score-output.ps1"
copy_file "scripts/score-code-quality.ps1" "scripts/score-code-quality.ps1"
copy_file "scripts/score-stage-gate.ps1" "scripts/score-stage-gate.ps1"
copy_file "scripts/validate-handoff.ps1" "scripts/validate-handoff.ps1"
copy_file "scripts/score-skill.ps1" "scripts/score-skill.ps1"
copy_file "scripts/validate-skill.ps1" "scripts/validate-skill.ps1"
copy_file "scripts/validate-changed-skills.ps1" "scripts/validate-changed-skills.ps1"
copy_file "scripts/stocktake.ps1" "scripts/stocktake.ps1"
copy_file "scripts/parse-yaml.js" "scripts/parse-yaml.js"
# Scripts the bundled CLI dispatches to. Without these, `frontier scrub`,
# `frontier scan`, `frontier research` and the model council fail in installed
# workspaces.
for dispatched in scrub dream research ship takeoff land ghcp-review-resolve \
  install-manifest scan model-route model-council check-harness-compliance \
  validate-frontmatter validate-references generate-registries token-counter; do
  copy_file "scripts/${dispatched}.ps1" "scripts/${dispatched}.ps1"
done
copy_file "evaluation/rubrics/skill-quality.md" "evaluation/rubrics/skill-quality.md"
copy_file "evaluation/rubrics/code-quality.md" "evaluation/rubrics/code-quality.md"
copy_file "evaluation/rubrics/stage-gates.json" "evaluation/rubrics/stage-gates.json"
copy_file "evaluation/rubrics/stage-gates.md" "evaluation/rubrics/stage-gates.md"
copy_file "evaluation/baseline.json" "evaluation/baseline.json"
copy_file "evaluation/repository-context/queries.json" "evaluation/repository-context/queries.json"
copy_file "scripts/evaluate-repository-context.ps1" "scripts/evaluate-repository-context.ps1"
copy_file "scripts/repository-context-evaluation.ps1" "scripts/repository-context-evaluation.ps1"
ok "Scripts: copied scoring, validation and workflow runtime files"

info "Installing reference docs..."
copy_file ".token-limits.json" ".token-limits.json"
copy_file "AGENTS.md" "AGENTS.md"
copy_file "LICENSE" ".frontier/runtime/legal/LICENSE"
copy_file "NOTICE" ".frontier/runtime/legal/NOTICE"
copy_file "Skills.md" "Skills.md"
copy_file "docs/WORKFLOW.md" "docs/WORKFLOW.md"
copy_file "docs/GUIDE.md" "docs/GUIDE.md"
copy_file "docs/GOLDEN_PRINCIPLES.md" "docs/GOLDEN_PRINCIPLES.md"
copy_file "docs/QUALITY_SCORE.md" "docs/QUALITY_SCORE.md"
copy_file "docs/tech-debt-tracker.md" "docs/tech-debt-tracker.md"
copy_file "docs/guides/KNOWLEDGE-REVIEW-WORKFLOWS.md" "docs/guides/KNOWLEDGE-REVIEW-WORKFLOWS.md"
copy_file ".github/agent-delegation.md" ".github/agent-delegation.md"
copy_file ".github/AGENT-PROTOCOL.md" ".github/AGENT-PROTOCOL.md"
copy_file ".github/copilot-instructions.md" ".github/copilot-instructions.md"
copy_file "CONTRIBUTING.md" "CONTRIBUTING.md"
ok "Docs: copied reference files"

if [ "$INCLUDE_CLI" = true ]; then
  info "Installing CLI runtime bundle..."
  install_cli_runtime_bundle

  info "Seeding CLI workspace state..."
  initialize_workspace_cli_state
  install_starter_memories

  info "Writing workspace CLI wrappers..."
  install_workspace_cli_wrappers
  if [ "$DRY_RUN" = false ]; then
    if [ "$GRAPH_PARSERS" = true ]; then
      pwsh -NoProfile -File "$TARGET/.frontier/runtime/frontier.ps1" context-parsers restore
    fi
    if ! pwsh -NoProfile -File "$TARGET/.frontier/runtime/frontier.ps1" context --start-refresh; then
      info "Repository discovery did not start; run frontier context --sync to diagnose."
    fi
  fi
fi

# -- Version stamp ---------------------------------------------------------

if [ "$DRY_RUN" = false ]; then
  mkdir -p "$TARGET/.github"
  cat > "$TARGET/.github/.frontier-cli-plugin.json" <<EOF
{
  "plugin": "frontier-copilot-cli",
  "version": "$VERSION",
  "installedAt": "$(date -u +%Y-%m-%dT%H:%M:%SZ)",
  "source": "$SOURCE",
  "includeCli": $INCLUDE_CLI
}
EOF
  ok "Version stamp written to .github/.frontier-cli-plugin.json"
fi

# -- Summary ---------------------------------------------------------------

echo ""
echo -e "${GREEN}============================================${NC}"
echo -e "${GREEN} Frontier Copilot CLI Plugin v${VERSION} installed${NC}"
echo -e "${GREEN}============================================${NC}"
echo ""
echo " Files copied  : $TOTAL_COPIED"
echo -e " Files skipped : $TOTAL_SKIPPED ${GRAY}(already exist, use -f to overwrite)${NC}"
echo ""
echo " Agents        : 26 (15 external + 11 internal)"
echo " Skills        : 63 across 10 categories"
echo " Instructions  : 15 (auto-applied by file pattern)"
echo " Prompts       : 24 reference templates"
if [ "$INCLUDE_CLI" = true ]; then
  echo " CLI utilities : 4 Frontier wrappers + bundled runtime (.github/frontier/.frontier/runtime)"
fi
echo ""
echo -e "${YELLOW} Notes (Copilot CLI vs VS Code):${NC}"
echo -e "${GRAY}  - Prompt files are reference templates; Copilot CLI does not execute them${NC}"
echo -e "${GRAY}  - No sidebar or tree views -- those surfaces are VS Code only${NC}"
echo -e "${GRAY}  - Quality loop: Layer 2 (body instructions) + Layer 3 (CLI gate) + lifecycle hooks${NC}"
echo ""
