#!/bin/bash
# Frontier v9.10.0 Installer - Download, copy, configure.
#
# Modes: local (default), github
#
# Usage:
# ./install.sh # Local mode - no prompts
# ./install.sh --mode github # GitHub mode - asks for repo/project
# ./install.sh --path myproject # Install into a subfolder
# ./install.sh --force # Full reinstall (overwrite)
# ./install.sh --azure # Force Azure Skills companion install
# ./install.sh --cursor # Configure Cursor and restore pinned MCP dependencies
#
# # One-liner install (local mode, no prompts, pinned to a release tag)
# curl -fsSL https://raw.githubusercontent.com/jnPiyush/AgentX/v9.10.0/install.sh | bash
#
# # One-liner for GitHub mode
# MODE=github curl -fsSL ... | bash
#
# # One-liner to include Azure companion support
# FRONTIER_AZURE=true bash install.sh

set -e

# -- Bash version check --
if [ -z "$BASH_VERSION" ]; then
 echo "[X] This installer requires Bash. Please run with: bash install.sh"
 exit 1
fi

MODE="${FRONTIER_MODE:-${MODE:-}}"
FORCE="${FORCE:-false}"
NO_SETUP="${FRONTIER_NOSETUP:-${NO_SETUP:-false}}"
INSTALL_PATH="${FRONTIER_PATH:-}"
AZURE="${FRONTIER_AZURE:-false}"
CURSOR_SETUP="false"
GRAPH_PARSERS="false"
BRANCH="v9.10.0"
TMP=".frontier-install-tmp"
TMPARCHIVE="$TMP.tar.gz"
ARCHIVE_URL="https://github.com/jnPiyush/AgentX/archive/refs/tags/$BRANCH.tar.gz"
ARCHIVE_SOURCE="${FRONTIER_INSTALL_ARCHIVE:-$ARCHIVE_URL}"

# -- Guaranteed cleanup (runs on success, error, or Ctrl+C) --
cleanup() {
 rm -rf "$TMP" "$TMPARCHIVE"
 # Verify cleanup succeeded
 if [ -d "$TMP" ]; then
  echo -e "\033[1;33m[WARN] Could not fully remove $TMP - please delete manually.\033[0m"
 fi
 # Return to original dir if --path was used
 [ -n "$INSTALL_PATH" ] && cd - >/dev/null 2>&1 || true
}
trap cleanup EXIT
# -- Error handler - display message before cleanup --
on_error() {
 echo -e "\033[0;31m[X] Installation failed.\033[0m"
 echo -e "\033[0;90m Temp files will be cleaned up automatically.\033[0m"
}
trap 'on_error; cleanup' ERR

download_archive() {
 local source="$1"
 local destination="$2"

 if [ -z "$source" ]; then
  echo "Installer archive source was not provided."
  exit 1
 fi

 if [ -f "$source" ]; then
  cp "$source" "$destination"
  return
 fi

 local attempt
 for attempt in 1 2 3; do
  if $FETCH "$source" > "$destination"; then
   [ -s "$destination" ] && return
  fi
  [ "$attempt" -lt 3 ] && sleep "$attempt"
 done

 echo "Download failed. Check network."
 exit 1
}

PREFIX="Frontier-$BRANCH"
# Legacy: support LOCAL=true -> MODE=local
[ -z "$MODE" ] && [ "${LOCAL:-false}" = "true" ] && MODE="local"

while [[ $# -gt 0 ]]; do
 case $1 in
 --mode) MODE="$2"; shift 2 ;;
 --path) INSTALL_PATH="$2"; shift 2 ;;
 --force) FORCE=true; shift ;;
 --local) MODE="local"; shift ;;
 --azure) AZURE=true; shift ;;
 --cursor) CURSOR_SETUP=true; shift ;;
 --graph-parsers) GRAPH_PARSERS=true; shift ;;
 --no-setup) NO_SETUP=true; shift ;;
 *) shift ;;
 esac
done

detect_azure_workspace() {
 [ "$AZURE" = "true" ] && return 0

 [ -d ".azure" ] && return 0

 for file in azure.yaml azure-pipelines.yml azure-pipelines.yaml host.json local.settings.json; do
  [ -f "$file" ] && return 0
 done

 if find . -path './node_modules' -prune -o -path './.git' -prune -o -type f \( -name '*.bicep' -o -name '*.bicepparam' \) -print -quit 2>/dev/null | grep -q .; then
  return 0
 fi

 for file in README.md package.json pyproject.toml .frontier/config.json; do
  if [ -f "$file" ] && grep -Eiq '\bazure\b|\bazd\b|Azure Functions|Container Apps|App Service|Static Web Apps' "$file"; then
   return 0
  fi
 done

 return 1
}

# --path: install into a subdirectory
if [ -n "$INSTALL_PATH" ]; then
 INSTALL_PATH="${INSTALL_PATH%/}"
 mkdir -p "$INSTALL_PATH"
 cd "$INSTALL_PATH"
 echo -e "${D} Target: $INSTALL_PATH${N}"
fi

INSTALLED_VERSION=""
if [ -f .frontier/version.json ]; then
 INSTALLED_VERSION=$(sed -n 's/.*"version"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' .frontier/version.json | head -1)
fi
if [ -n "$INSTALLED_VERSION" ] && [ "$INSTALLED_VERSION" != '9.10.0' ] && [ "$FORCE" != true ]; then
 echo "Frontier v$INSTALLED_VERSION is already installed. Re-run with --force to replace managed files with v9.10.0; no files were changed."
 exit 1
fi

# Auto-detect piped execution (curl | bash) - used to skip interactive prompts
IS_PIPED=false
[ ! -t 0 ] && IS_PIPED=true

G='\033[0;32m' Y='\033[1;33m' C='\033[0;36m' D='\033[0;90m' N='\033[0m'
ok() { echo -e "${G}[OK] $1${N}"; }
skip() { echo -e "${D}[--] $1${N}"; }
warn() { echo -e "${Y}[WARN] $1${N}"; }

install_with_manager() {
 local package="$1"

 if command -v brew &>/dev/null; then
  brew install "$package"
  return $?
 fi

 if command -v apt-get &>/dev/null; then
  sudo apt-get update
  sudo apt-get install -y "$package"
  return $?
 fi

 if command -v dnf &>/dev/null; then
  sudo dnf install -y "$package"
  return $?
 fi

 if command -v yum &>/dev/null; then
  sudo yum install -y "$package"
  return $?
 fi

 if command -v zypper &>/dev/null; then
  sudo zypper --non-interactive install "$package"
  return $?
 fi

 return 1
}

ensure_dependency() {
 local command_name="$1"
 local package_name="$2"
 local display_name="$3"

 if command -v "$command_name" &>/dev/null; then
  return 0
 fi

 echo -e "${Y} $display_name not found. Attempting to install...${N}"
 if install_with_manager "$package_name"; then
  hash -r
 fi

 if command -v "$command_name" &>/dev/null; then
  ok "$display_name installed"
  return 0
 fi

 warn "$display_name could not be installed automatically."
 return 1
}

# -- Banner ----------------------------------------------
echo ""
echo -e "${C}+===================================================+${N}"
echo -e "${C}| Frontier v9.10.0 - AI Agent Orchestration |${N}"
echo -e "${C}+===================================================+${N}"
echo ""

# -- Mode selection (defaults to local - no prompt) ------
if [ -z "$MODE" ]; then
 MODE="local"
fi

LOCAL="false"; [ "$MODE" = "local" ] && LOCAL="true"
DISPLAY_MODE="GitHub"; [ "$LOCAL" = "true" ] && DISPLAY_MODE="Local"
echo ""
echo -e "${G} Mode: $DISPLAY_MODE${N}"
echo ""

# -- Prerequisites ---------------------------------------
# curl/wget + tar for download; install Git and PowerShell up front when missing
if command -v curl &>/dev/null; then
 FETCH="curl -fsSL"
elif command -v wget &>/dev/null; then
 FETCH="wget -qO-"
else
 echo "curl or wget is required. Install one and retry."; exit 1
fi
command -v tar &>/dev/null || { echo "tar is required for extraction."; exit 1; }
ensure_dependency git git Git || { echo "Git is required for Frontier install."; exit 1; }
ensure_dependency pwsh powershell "PowerShell 7.4+ (pwsh)" || { echo "PowerShell 7.4+ (pwsh) is required for Frontier install."; exit 1; }

# -- Upgrade detection --
PREVIOUS_VERSION="$INSTALLED_VERSION"

if [ -n "$PREVIOUS_VERSION" ] && [ "$PREVIOUS_VERSION" != "9.10.0" ]; then
 echo -e "${Y}[!] Detected Frontier v$PREVIOUS_VERSION - upgrading to v9.10.0...${N}"
 echo -e "${D}  Existing runtime data and files absent from the release are retained.${N}"
fi

# -- Step 1: Download ------------------------------------
echo -e "${C}[1] Downloading Frontier...${N}"
rm -rf "$TMP"
mkdir -p "$TMP"
download_archive "$ARCHIVE_SOURCE" "$TMPARCHIVE"
[ -s "$TMPARCHIVE" ] || { echo "Download failed. Check network."; exit 1; }
PREFIX=$(tar tzf "$TMPARCHIVE" | awk -F/ 'NR == 1 { prefix = $1 } END { print prefix }')
[ -n "$PREFIX" ] || { echo "Release archive is empty."; exit 1; }

# Extract only essential paths (skip vscode-extension, tests, and large historical docs content)
tar xzf "$TMPARCHIVE" --strip-components=1 -C "$TMP" \
 "$PREFIX/.frontier/runtime" \
 "$PREFIX/.github" \
 "$PREFIX/.claude" \
 "$PREFIX/.cursor" \
 "$PREFIX/.vscode" \
 "$PREFIX/scripts" \
 "$PREFIX/packs" \
 "$PREFIX/docs/guides" \
 "$PREFIX/evaluation/rubrics" \
 "$PREFIX/.gitignore" \
 "$PREFIX/AGENTS.md" \
 "$PREFIX/CLAUDE.md" \
 "$PREFIX/Skills.md" \
 "$PREFIX/LICENSE" \
 "$PREFIX/NOTICE" \
 "$PREFIX/docs/BRAND.md" \
 "$PREFIX/docs/WORKFLOW.md" \
 "$PREFIX/docs/GUIDE.md" \
 "$PREFIX/docs/GOLDEN_PRINCIPLES.md" \
 "$PREFIX/docs/QUALITY_SCORE.md" \
 "$PREFIX/docs/tech-debt-tracker.md" 2>/dev/null || true

[ -d "$TMP/.frontier/runtime" ] || { echo "Download failed. Check network."; exit 1; }
ok "Frontier downloaded (essential files only)"

mkdir -p "$TMP/.frontier/runtime/cursor-assets"
cp -R "$TMP/.cursor/." "$TMP/.frontier/runtime/cursor-assets/"

# -- Step 2: Copy files ----------------------------------
echo -e "${C}[2] Installing files...${N}"
copied=0; skipped=0

while IFS= read -r src; do
 rel="${src#$TMP/}"
 case "$rel" in
  .frontier/runtime/*) ;;
  .frontier/*|.vscode/mcp.json|.vscode/settings.json|.cursor/mcp.json|.cursor/hooks.json)
   continue
   ;;
 esac
 case "$rel" in
  LICENSE|NOTICE) dest="./.frontier/runtime/legal/$rel" ;;
  *) dest="./$rel" ;;
 esac
 mkdir -p "$(dirname "$dest")"
 if [ "$rel" = "LICENSE" ] || [ "$rel" = "NOTICE" ] || { [ "$FORCE" = "true" ] && [[ "$rel" != .cursor/* ]]; } || [ ! -f "$dest" ]; then
 cp "$src" "$dest"
 ((copied++)) || true
 else
 ((skipped++)) || true
 fi
done < <(find "$TMP" -type f)
ok "$copied files installed ($skipped existing skipped)"

# -- ADO remote detection: initialize only missing MCP configuration --------
ado_remote_url=""
if command -v git &>/dev/null; then
 ado_remote_url=$(git remote get-url origin 2>/dev/null || true)
fi
mkdir -p .vscode
if [ -e '.vscode/mcp.json' ]; then
 ok 'Existing MCP configuration preserved'
elif echo "$ado_remote_url" | grep -qE 'visualstudio\.com|dev\.azure\.com'; then
 printf '{\n  "$schema": "https://json.schemastore.org/mcp.json",\n  "servers": {}\n}\n' > .vscode/mcp.json
 ok 'ADO workspace detected -- empty MCP configuration initialized; configure the ADO MCP adapter separately'
else
 # GitHub / no-remote workspaces: write standard github MCP server entry.
 if [ ! -e ".vscode/mcp.json" ]; then
  printf '{\n  "$schema": "https://json.schemastore.org/mcp.json",\n  "servers": {\n    "github": {\n      "type": "http",\n      "url": "https://api.githubcopilot.com/mcp/"\n    }\n  },\n  "inputs": [\n    {\n      "type": "promptString",\n      "id": "github_token",\n      "description": "GitHub Personal Access Token (only needed if using PAT auth)",\n      "password": true\n    }\n  ]\n}\n' > .vscode/mcp.json
  ok "GitHub workspace -- .vscode/mcp.json configured with GitHub MCP server"
 fi
fi

# -- Step 3: Generate runtime files ----------------------
echo -e "${C}[3] Configuring runtime...${N}"
pwsh -NoProfile -File .frontier/runtime/frontier-cli.ps1 version
mkdir -p .frontier/state .frontier/digests docs/artifacts/{prd,adr,specs,reviews} docs/execution/{plans,progress} docs/{ux,architecture} memories/session

memory_template_source=".frontier/runtime/templates/memories"
if [ -d "$memory_template_source" ]; then
 while IFS= read -r src; do
  rel="${src#$memory_template_source/}"
  dest="memories/$rel"
  mkdir -p "$(dirname "$dest")"
  [ -f "$dest" ] || cp "$src" "$dest"
 done < <(find "$memory_template_source" -type f)
 ok "Starter memory files seeded where missing"
fi

# Version tracking
VERSION_FILE=".frontier/version.json"
echo "{ \"version\": \"9.10.0\", \"mode\": \"$MODE\", \"installedAt\": \"$(date -u +%Y-%m-%dT%H:%M:%SZ)\", \"updatedAt\": \"$(date -u +%Y-%m-%dT%H:%M:%SZ)\" }" > "$VERSION_FILE"
ok "Version 9.10.0 recorded"

# Merge Frontier entries into user's .gitignore
MARKER_START="# --- Frontier (auto-generated, do not edit this block) ---"
MARKER_END="# --- /Frontier ---"
AGENTX_BLOCK="$MARKER_START
# Frontier framework
.frontier/
.github/agents/
.github/instructions/
.github/prompts/
.github/skills/
.github/templates/
.github/hooks/
.github/scripts/
.github/schemas/
.github/ISSUE_TEMPLATE/
.github/PULL_REQUEST_TEMPLATE.md
.github/agent-delegation.md
.github/frontier-security.yml
.github/CODEOWNERS
.github/copilot-instructions.md
.claude/
.cursor/mcp.json
.cursor/commands/ado-ops.md
.cursor/commands/ado-prd-to-wit.md
.cursor/commands/frontier.md
.cursor/commands/agile-coach.md
.cursor/commands/architect.md
.cursor/commands/consulting-research.md
.cursor/commands/data-scientist.md
.cursor/commands/devops.md
.cursor/commands/engineer.md
.cursor/commands/fabric-engineer.md
.cursor/commands/github-ops.md
.cursor/commands/power-platform-builder.md
.cursor/commands/powerbi-analyst.md
.cursor/commands/product-manager.md
.cursor/commands/reviewer-auto.md
.cursor/commands/reviewer.md
.cursor/commands/tester.md
.cursor/commands/ux-designer.md
.cursor/rules/000-frontier-core.mdc
.cursor/rules/ai.mdc
.cursor/rules/csharp.mdc
.cursor/rules/python.mdc
.cursor/rules/react.mdc
.cursor/rules/typescript.mdc
scripts/
packs/
$MARKER_END"

GI_PATH=".gitignore"
if [ -f "$GI_PATH" ]; then
 if grep -qF "$MARKER_START" "$GI_PATH"; then
  # Replace existing block (handles upgrades)
  sed -i.bak "/$MARKER_START/,/$MARKER_END/c\\
$(echo "$AGENTX_BLOCK" | sed 's/$/\\/' | sed '$ s/\\$//')" "$GI_PATH" 2>/dev/null \
  || sed -i '' "/$MARKER_START/,/$MARKER_END/c\\
$(echo "$AGENTX_BLOCK" | sed 's/$/\\/' | sed '$ s/\\$//')" "$GI_PATH" 2>/dev/null || true
  rm -f "$GI_PATH.bak"
 else
  printf '\n\n%s\n' "$AGENTX_BLOCK" >> "$GI_PATH"
 fi
else
 printf '%s\n' "$AGENTX_BLOCK" > "$GI_PATH"
fi
ok "Frontier entries merged into .gitignore"

# Agent status
STATUS=".frontier/state/agent-status.json"
if [ ! -f "$STATUS" ]; then
 cat > "$STATUS" <<EOF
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
 ok "Agent status initialized"
fi

# Mode config
CONFIG=".frontier/config.json"
if [ ! -f "$CONFIG" ]; then
 if [ "$LOCAL" = "true" ]; then
 mkdir -p .frontier/issues
 echo "{ \"mode\": \"local\", \"nextIssueNumber\": 1, \"created\": \"$(date -u +%Y-%m-%dT%H:%M:%SZ)\" }" > "$CONFIG"
 ok "Local Mode configured"
 else
 echo "{ \"mode\": \"github\", \"repo\": null, \"project\": null, \"created\": \"$(date -u +%Y-%m-%dT%H:%M:%SZ)\" }" > "$CONFIG"
 ok "GitHub Mode configured"
 fi
fi

chmod +x .frontier/runtime/frontier.sh .frontier/runtime/local-issue-manager.sh

# -- Step 4: Interactive setup -------------------------
if [ "$NO_SETUP" != "true" ]; then
 echo -e "${C}[4] Setup...${N}"

 # Git init + hooks - always auto-init (non-destructive, both modes)
 if command -v git &>/dev/null; then
 if [ ! -d ".git" ]; then
 git init -q
 ok "Git initialized"
 fi

 if [ -d ".git" ]; then
 for h in pre-commit post-commit commit-msg; do
 [ -f ".github/hooks/$h" ] && cp ".github/hooks/$h" ".git/hooks/$h" && chmod +x ".git/hooks/$h"
 done
 ok "Git hooks installed"
 fi
 else
 skip "Git not found - skipping git init and hooks"
 fi

 # GitHub setup (username, repo, project) - skipped in local mode or when piped
 if [ "$LOCAL" != "true" ] && [ "$IS_PIPED" != "true" ]; then
 # Username for CODEOWNERS
 USERNAME=""
 command -v gh &>/dev/null && USERNAME=$(gh api user --jq '.login' 2>/dev/null || true)
 [ -z "$USERNAME" ] && command -v git &>/dev/null && USERNAME=$(git config user.name 2>/dev/null || true)
 if [ -z "$USERNAME" ]; then
 read -rp " GitHub username (for CODEOWNERS): " USERNAME
 fi
 if [ -n "$USERNAME" ]; then
 for f in .github/CODEOWNERS .github/frontier-security.yml; do
 [ -f "$f" ] && (sed -i "s/<YOUR_GITHUB_USERNAME>/$USERNAME/g" "$f" 2>/dev/null || \
 sed -i '' "s/<YOUR_GITHUB_USERNAME>/$USERNAME/g" "$f" 2>/dev/null || true)
 done
 ok "Username: $USERNAME"
 fi
 echo ""
 echo -e "${C} GitHub Repository & Project${N}"

 # Auto-detect repo from git remote
 REPO_SLUG=""
 if command -v git &>/dev/null; then
 REMOTE_URL=$(git remote get-url origin 2>/dev/null || true)
 if [[ "$REMOTE_URL" =~ github\.com[:/]([^/]+/[^/.]+) ]]; then
 REPO_SLUG="${BASH_REMATCH[1]}"
 REPO_SLUG="${REPO_SLUG%.git}"
 fi
 fi
 if [ -z "$REPO_SLUG" ] && command -v gh &>/dev/null; then
 REPO_SLUG=$(gh repo view --json nameWithOwner --jq '.nameWithOwner' 2>/dev/null || true)
 fi

 if [ -n "$REPO_SLUG" ]; then
 echo -e "${D} Detected repo: $REPO_SLUG${N}"
 read -rp " Use this repo? [Y/n]: " cr
 if [[ "$cr" == "n" || "$cr" == "N" ]]; then
 read -rp " Enter GitHub repo (owner/repo): " REPO_SLUG
 fi
 else
 read -rp " Enter GitHub repo (owner/repo, e.g. myorg/myproject): " REPO_SLUG
 fi

 # Auto-detect project number
 PROJECT_NUM=""
 if [ -n "$REPO_SLUG" ] && command -v gh &>/dev/null; then
 OWNER="${REPO_SLUG%%/*}"
 PROJECTS_JSON=$(gh project list --owner "$OWNER" --format json --limit 10 2>/dev/null || true)
 if [ -n "$PROJECTS_JSON" ]; then
 PROJ_COUNT=$(echo "$PROJECTS_JSON" | python3 -c "import sys,json; print(len(json.load(sys.stdin).get('projects',[])))" 2>/dev/null || echo "0")
 if [ "$PROJ_COUNT" = "1" ]; then
 PROJECT_NUM=$(echo "$PROJECTS_JSON" | python3 -c "import sys,json; p=json.load(sys.stdin)['projects'][0]; print(p['number'])" 2>/dev/null || true)
 PROJ_TITLE=$(echo "$PROJECTS_JSON" | python3 -c "import sys,json; p=json.load(sys.stdin)['projects'][0]; print(p['title'])" 2>/dev/null || true)
 echo -e "${D} Detected project: #$PROJECT_NUM ($PROJ_TITLE)${N}"
 read -rp " Use this project? [Y/n]: " cp
 if [[ "$cp" == "n" || "$cp" == "N" ]]; then PROJECT_NUM=""; fi
 elif [ "$PROJ_COUNT" -gt 1 ] 2>/dev/null; then
 echo -e "${D} Available projects:${N}"
 echo "$PROJECTS_JSON" | python3 -c "
import sys, json
projects = json.load(sys.stdin).get('projects', [])
for i, p in enumerate(projects):
 print(f' [{i+1}] #{p["number"]} - {p["title"]}')
" 2>/dev/null || true
 read -rp " Choose [1-$PROJ_COUNT, or Enter to skip]: " pc
 if [[ "$pc" =~ ^[0-9]+$ ]] && [ "$pc" -ge 1 ] && [ "$pc" -le "$PROJ_COUNT" ]; then
 PROJECT_NUM=$(echo "$PROJECTS_JSON" | python3 -c "import sys,json; print(json.load(sys.stdin)['projects'][$((pc-1))]['number'])" 2>/dev/null || true)
 fi
 fi
 fi
 fi
 if [ -z "$PROJECT_NUM" ]; then
 read -rp " GitHub Project number (Enter to skip): " PROJECT_NUM
 fi

 # Update config.json with repo and project
 if [ -f "$CONFIG" ] && command -v python3 &>/dev/null; then
 python3 -c "
import json
with open('$CONFIG') as f: cfg = json.load(f)
if '$REPO_SLUG': cfg['repo'] = '$REPO_SLUG'
if '$PROJECT_NUM': cfg['project'] = int('$PROJECT_NUM') if '$PROJECT_NUM'.isdigit() else None
with open('$CONFIG', 'w') as f: json.dump(cfg, f, indent=2)
" 2>/dev/null || true
 fi
 [ -n "$REPO_SLUG" ] && ok "Repo: $REPO_SLUG"
 [ -n "$PROJECT_NUM" ] && ok "Project: #$PROJECT_NUM"
 elif [ "$LOCAL" != "true" ] && [ "$IS_PIPED" = "true" ]; then
 skip "GitHub interactive setup skipped (piped execution)"
 echo -e "${D} Run ./install.sh --mode github to configure repo & project${N}"
 fi
else
 skip "Setup skipped (--no-setup)"
fi

# -- Step 5: Companion extensions ----------------------
echo -e "${C}[5] Companion extensions...${N}"
COMPANION_EXTS="ms-azuretools.vscode-azure-mcp-server"
COMPANION_NAMES="Azure MCP Extension"
if ! detect_azure_workspace; then
 skip "Azure companion skipped (no Azure signals detected)"
 echo -e "${D} Re-run with --azure or FRONTIER_AZURE=true to install Azure Skills support.${N}"
elif command -v code &>/dev/null; then
 INSTALLED_EXTS=$(code --list-extensions 2>/dev/null || true)
 if echo "$INSTALLED_EXTS" | grep -qF "$COMPANION_EXTS"; then
  ok "$COMPANION_NAMES already installed"
 else
  echo -e "${D} Installing $COMPANION_NAMES...${N}"
  if code --install-extension "$COMPANION_EXTS" --force &>/dev/null; then
   ok "$COMPANION_NAMES installed"
  echo -e "${D}  Azure Skills plugin support is now available through the Azure MCP extension.${N}"
  else
   echo -e "${Y} [--] Could not install $COMPANION_NAMES -- install manually: code --install-extension $COMPANION_EXTS${N}"
  fi
 fi
else
 skip "VS Code CLI (code) not found -- install companion extensions manually:"
 echo -e "${D}  code --install-extension $COMPANION_EXTS${N}"
fi

if [ "$CURSOR_SETUP" = "true" ]; then
 pwsh -NoProfile -File .frontier/runtime/frontier.ps1 cursor setup --restore-mcp
else
 echo 'Cursor users: run pwsh -File .frontier/runtime/frontier.ps1 cursor setup --restore-mcp to enable MCP and native hooks.'
fi
pwsh -NoProfile -File "$TMP/scripts/install-manifest.ps1" -Action install \
 -SourceManifest "$TMP/.frontier/runtime/install-manifest.json"
if [ "$GRAPH_PARSERS" = true ]; then
 pwsh -NoProfile -File .frontier/runtime/frontier.ps1 context-parsers restore
fi
if ! pwsh -NoProfile -File .frontier/runtime/frontier.ps1 context --start-refresh; then
 echo 'Repository discovery did not start; run frontier context --sync to diagnose.'
fi

# -- Done ------------------------------------------------
echo ""
echo -e "${G}===================================================${N}"
echo -e "${G} Frontier v9.10.0 installed! [$DISPLAY_MODE]${N}"
echo -e "${G}===================================================${N}"
echo ""
echo " CLI: ./.frontier/runtime/frontier.sh help"
echo " Docs: .github/copilot-instructions.md"
[ "$LOCAL" = "true" ] && echo -e "${D} Issue: ./.frontier/runtime/local-issue-manager.sh create \"[Story] Task\" \"\" \"type:story\"${N}"
if [ -n "$INSTALL_PATH" ]; then
 echo ""
 echo -e "${Y} [TIP] VS Code nested folder:${N}"
 echo -e "${D}  Set 'frontier.rootPath' in .vscode/settings.json to '$(pwd)'${N}"
 echo -e "${D}  or the extension will auto-detect up to 2 levels deep.${N}"
fi

echo ""
