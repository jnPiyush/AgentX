#!/usr/bin/env bash
# Frontier Framework Self-Tests (Bash)
# Parity with tests/test-framework.ps1 for Linux/macOS validation.
#
# Usage:
#   bash tests/test-framework.sh
#   ./tests/test-framework.sh
#
# Requirements: bash 4+, standard coreutils
# Optional: jq (for JSON validation)

set -uo pipefail

PASS=0
FAIL=0
ROOT="$(cd "$(dirname "$0")/.." && pwd)"

# --- Helpers ---------------------------------------------------------------

assert_true() {
  local condition="$1"
  local message="$2"
  if eval "$condition"; then
    echo -e "  \033[0;32m[PASS]\033[0m $message"
    ((PASS++))
  else
    echo -e "  \033[0;31m[FAIL]\033[0m $message"
    ((FAIL++))
  fi
}

assert_file_exists() {
  local relpath="$1"
  local label="$2"
  local fullpath="$ROOT/$relpath"
  assert_true "[[ -f '$fullpath' ]]" "$label exists ($relpath)"
}

assert_dir_exists() {
  local relpath="$1"
  local label="$2"
  local fullpath="$ROOT/$relpath"
  assert_true "[[ -d '$fullpath' ]]" "$label exists ($relpath)"
}

assert_file_contains() {
  local relpath="$1"
  local pattern="$2"
  local label="$3"
  local fullpath="$ROOT/$relpath"
  if [[ -f "$fullpath" ]]; then
    # grep runs here, not inside assert_true's eval, which would strip the quotes
    # from patterns such as "'ready'". Patterns are fixed strings.
    local found=false
    grep -qF -- "$pattern" "$fullpath" && found=true
    assert_true "$found" "$label"
  else
    echo -e "  \033[0;31m[FAIL]\033[0m $label (file not found: $relpath)"
    ((FAIL++))
  fi
}

echo ""
echo -e "  \033[0;36mFrontier Framework Self-Tests (Bash)\033[0m"
echo -e "  \033[0;90m================================================\033[0m"
echo ""

# --- 1. Core Files ---------------------------------------------------------
echo -e "  \033[1;37m1. Core Files\033[0m"

assert_file_exists "AGENTS.md"   "AGENTS.md"
assert_file_exists "Skills.md"   "Skills.md"
assert_file_exists "README.md"   "README.md"
assert_file_exists "install.ps1" "install.ps1"
assert_file_exists "install.sh"  "install.sh"
assert_file_exists "LICENSE"     "LICENSE"
assert_file_contains "install.ps1" "templates/memories" "install.ps1 seeds starter memory templates"
assert_file_contains "install.sh"  "templates/memories" "install.sh seeds starter memory templates"
assert_file_exists ".frontier/runtime/templates/memories/conventions.md" "Starter memory: conventions"
assert_file_exists ".frontier/runtime/templates/memories/pitfalls.md" "Starter memory: pitfalls"
assert_file_exists ".frontier/runtime/templates/memories/decisions.md" "Starter memory: decisions"

# --- 2. Agent Definitions --------------------------------------------------
echo ""
echo -e "  \033[1;37m2. Agent Definitions\033[0m"

for agent in frontier product-manager architect engineer reviewer ux-designer devops reviewer-auto data-scientist tester fabric-engineer power-platform-builder consulting-research powerbi-analyst; do
  assert_file_exists ".github/agents/$agent.agent.md" "Agent: $agent"
done

# --- 3. Templates -----------------------------------------------------------
echo ""
echo -e "  \033[1;37m3. Templates\033[0m"

for tpl in PRD-TEMPLATE.md ADR-TEMPLATE.md SPEC-TEMPLATE.md UX-TEMPLATE.md REVIEW-TEMPLATE.md PROGRESS-TEMPLATE.md SECURITY-PLAN-TEMPLATE.md; do
  assert_file_exists ".github/templates/$tpl" "Template: $tpl"
done

assert_file_contains ".github/templates/PRD-TEMPLATE.md"  "AI/ML Requirements"  "PRD has AI/ML Requirements section"
assert_file_contains ".github/templates/ADR-TEMPLATE.md"  "AI/ML Architecture"  "ADR has AI/ML Architecture section"
assert_file_contains ".github/templates/SPEC-TEMPLATE.md" "AI/ML Specification" "SPEC has AI/ML Specification section"

# --- 4. Agent Definitions ------------------------------------------------
echo ""
echo -e "  \033[1;37m4. Agent Definitions\033[0m"

for ag in frontier product-manager architect engineer reviewer reviewer-auto ux-designer devops data-scientist tester fabric-engineer power-platform-builder powerbi-analyst consulting-research; do
  assert_file_exists ".github/agents/$ag.agent.md" "Agent: $ag"
done

assert_file_contains ".github/agents/engineer.agent.md" 'description:' "engineer.agent.md has description"
assert_file_contains ".github/agents/engineer.agent.md" 'model:'       "engineer.agent.md has model"

# --- 5. CLI (frontier.sh + frontier-cli.ps1) -------------------------------
echo ""
echo -e "  \033[1;37m5. CLI\033[0m"

assert_file_exists ".frontier/runtime/frontier.sh" "Bash CLI launcher exists"
assert_file_exists ".frontier/runtime/frontier.ps1" "PowerShell CLI launcher exists"
assert_file_exists ".frontier/runtime/frontier-cli.ps1" "CLI implementation exists"
assert_file_exists ".frontier/runtime/agentic-runner.ps1" "CLI agentic loop runner exists"

# Test CLI commands exist in the implementation
for cmd in ready state deps digest workflow hook policy-hook version run loop validate config issue bundle parallel backlog-sync hire watch; do
  assert_file_contains ".frontier/runtime/frontier-cli.ps1" "'$cmd'" "CLI supports: $cmd"
done

# Self-check: a bare word must not satisfy its quoted form.
PROBE_DIR="$(mktemp -d)"
printf 'ready\n' > "$PROBE_DIR/probe.txt"
PROBE_OUTPUT=$(ROOT="$PROBE_DIR"; assert_file_contains "probe.txt" "'ready'" "probe")
# The pre-commit blocked-command scan rejects recursive force deletes.
rm -f "$PROBE_DIR/probe.txt" && rmdir "$PROBE_DIR"
PROBE_LITERAL=false
[[ "$PROBE_OUTPUT" == *"[FAIL]"* ]] && PROBE_LITERAL=true
assert_true "$PROBE_LITERAL" "assert_file_contains matches quoted patterns literally"

# Agentic runner checks (the entry plus its agentic-runner-*.ps1 modules)
assert_runner_contains() {
  local found=false
  grep -qF -- "$1" "$ROOT"/.frontier/runtime/agentic-runner*.ps1 && found=true
  assert_true "$found" "$2"
}
assert_runner_contains "Invoke-AgenticLoop" "Agentic runner has main loop function"
assert_runner_contains "file_read" "Agentic runner has file_read tool"
assert_runner_contains "Copilot" "Agentic runner supports Copilot API"

# --- 6. Skills ---------------------------------------------------------------
echo ""
echo -e "  \033[1;37m6. Skills\033[0m"

SKILL_COUNT=$(find "$ROOT/.github/skills" -name "SKILL.md" -type f 2>/dev/null | wc -l | tr -d ' ')
assert_true "[[ $SKILL_COUNT -ge 35 ]]" "At least 35 skills exist (found: $SKILL_COUNT)"

assert_file_exists ".github/skills/ai-systems/ai-agent-development/SKILL.md"         "AI Agent Development skill"
assert_file_exists ".github/skills/ai-systems/cognitive-architecture/SKILL.md"        "Cognitive Architecture skill"
assert_file_exists ".github/skills/ai-systems/cognitive-architecture/scripts/scaffold-cognitive.py" "Cognitive scaffold script"

# Instructions
assert_file_exists ".github/instructions/typescript.instructions.md" "TypeScript instruction file"
assert_file_exists ".github/skills/infrastructure/terraform/SKILL.md"       "Terraform skill"
assert_file_exists ".github/skills/infrastructure/bicep/SKILL.md"           "Bicep skill"

# Schemas
assert_file_exists "scripts/validate-frontmatter.ps1"                    "Frontmatter validation script"
assert_file_exists ".github/schemas/instruction-frontmatter.schema.json" "Instruction schema"
assert_file_exists ".github/schemas/agent-frontmatter.schema.json"       "Agent schema"
assert_file_exists ".github/schemas/skill-frontmatter.schema.json"       "Skill schema"

# --- 7. AI-First Intent Preservation ----------------------------------------
echo ""
echo -e "  \033[1;37m7. AI-First Intent Preservation\033[0m"

assert_file_contains ".github/agents/frontier.agent.md"         "## Domain Detection"    "Frontier has domain classification"
assert_file_contains ".github/agents/frontier.agent.md"         "needs:ai"               "Frontier detects AI domain"
assert_file_contains ".github/agents/frontier.agent.md"         "## PRD Intent Validation" "Frontier validates PRD intent"
assert_file_contains ".github/agents/product-manager.agent.md" "Classify Domain Intent" "PM has domain classification step"
assert_file_contains ".github/agents/product-manager.agent.md" "ai-agent-development/SKILL.md" "PM references AI skill"
assert_file_contains ".github/agents/architect.agent.md"        "AI-first assessment"   "Architect has AI-aware research step"
assert_file_contains ".github/agents/engineer.agent.md"         "For GenAI features"    "Engineer has AI implementation step"
assert_file_contains ".github/agents/reviewer.agent.md"         "Intent Preservation"   "Reviewer has intent preservation check"

# --- 8. GitHub Actions -------------------------------------------------------
echo ""
echo -e "  \033[1;37m8. GitHub Actions\033[0m"

assert_file_exists ".github/workflows/frontier.yml"       "frontier.yml workflow"
assert_file_exists ".github/workflows/quality-gates.yml"  "quality-gates.yml workflow"

# --- 9. Hooks & Scripts ------------------------------------------------------
echo ""
echo -e "  \033[1;37m9. Hooks & Scripts\033[0m"

assert_file_exists ".github/hooks/pre-commit"            "pre-commit hook"
assert_file_exists ".github/hooks/commit-msg"            "commit-msg hook"

# --- 10. Documentation Consistency -------------------------------------------
echo ""
echo -e "  \033[1;37m10. Documentation Consistency\033[0m"

assert_file_contains "AGENTS.md"                     "Single source of truth"  "AGENTS.md declares single source"
assert_file_exists   "docs/GUIDE.md"                                          "Consolidated Guide (quickstart + setup)"
assert_file_contains "AGENTS.md"                     "GUIDE"                "AGENTS.md links to Guide"
assert_file_contains ".github/copilot-instructions.md" "RFC 2119"             "Router has RFC 2119 directive language"
assert_file_contains "README.md"                     "OpenSSF"                 "README has OpenSSF Scorecard badge"

# --- 11. Bash CLI Functional Tests -------------------------------------------
echo ""
echo -e "  \033[1;37m11. Bash CLI Functional Tests\033[0m"

# "$?" is unescaped, so it expands to each command's status before assert_true
# runs. The help text is matched here because assert_true evals its condition
# and the text contains quotes.
HELP_OUTPUT=$(bash "$ROOT/.frontier/runtime/frontier.sh" help 2>&1)
assert_true "[[ $? -eq 0 ]]" "frontier.sh help exits cleanly"
HELP_HAS_COMMANDS=false
[[ "$HELP_OUTPUT" == *"Commands"* ]] && HELP_HAS_COMMANDS=true
assert_true "$HELP_HAS_COMMANDS" "frontier.sh help shows Commands section"

bash "$ROOT/.frontier/runtime/frontier.sh" version >/dev/null 2>&1
assert_true "[[ $? -eq 0 ]]" "frontier.sh version exits cleanly"

bash "$ROOT/.frontier/runtime/frontier.sh" workflow >/dev/null 2>&1
assert_true "[[ $? -eq 0 ]]" "frontier.sh workflow (list) exits cleanly"

bash "$ROOT/.frontier/runtime/frontier.sh" workflow feature >/dev/null 2>&1
assert_true "[[ $? -eq 0 ]]" "frontier.sh workflow feature exits cleanly"

bash "$ROOT/.frontier/runtime/frontier.sh" state >/dev/null 2>&1
assert_true "[[ $? -eq 0 ]]" "frontier.sh state exits cleanly"

bash "$ROOT/.frontier/runtime/frontier.sh" ready >/dev/null 2>&1
assert_true "[[ $? -eq 0 ]]" "frontier.sh ready exits cleanly"

# --- 12. VS Code Extension --------------------------------------------------
echo ""
echo -e "  \033[1;37m12. VS Code Extension\033[0m"

assert_file_exists "vscode-extension/package.json"    "Extension package.json"
assert_file_exists "vscode-extension/tsconfig.json"   "Extension tsconfig.json"
assert_file_exists "vscode-extension/src/extension.ts" "Extension entry point"
assert_file_exists "vscode-extension/src/frontierContext.ts" "FrontierContext module"
assert_file_exists "vscode-extension/src/chat/chatParticipant.ts" "Chat participant"
assert_file_exists "vscode-extension/src/chat/requestRouter.ts"   "Request router"
assert_file_exists "vscode-extension/src/chat/agentContextLoader.ts" "Agent context loader"

assert_file_contains "vscode-extension/package.json" '"test"' "Extension has test script"
assert_dir_exists    "vscode-extension/src/test"              "Extension test directory exists"

# --- Results -----------------------------------------------------------------
echo ""
echo -e "  \033[0;90m================================================\033[0m"
TOTAL=$((PASS + FAIL))
if [[ $FAIL -eq 0 ]]; then
  echo -e "  \033[0;32mResults: $PASS/$TOTAL passed\033[0m"
else
  echo -e "  \033[0;33mResults: $PASS/$TOTAL passed\033[0m"
  echo -e "  \033[0;31mFailures: $FAIL\033[0m"
fi
echo ""

exit "$FAIL"
