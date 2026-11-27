#!/usr/bin/env bash
set -e

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ZIP_PATH="${REPO_ROOT}/dist/visual-paradigm-mcp-plugin.zip"

if [[ "$OSTYPE" == "darwin"* ]]; then
    VP_PLUGINS_DIR="${HOME}/Library/Application Support/VisualParadigm/plugins"
else
    VP_PLUGINS_DIR="${HOME}/.config/VisualParadigm/plugins"
fi

TARGET_PLUGIN_DIR="${VP_PLUGINS_DIR}/com.brunnen.vp.visual-paradigm-mcp-plugin"

echo "=========================================================="
echo "  Visual Paradigm MCP Plugin - Zero-Touch Auto-Installer  "
echo "=========================================================="

# 1. Install pre-built plugin
echo "[1/3] Installing plugin to: ${TARGET_PLUGIN_DIR}"
mkdir -p "${VP_PLUGINS_DIR}"
rm -rf "${TARGET_PLUGIN_DIR}"
mkdir -p "${TARGET_PLUGIN_DIR}"
unzip -q -o "${ZIP_PATH}" -d "${TARGET_PLUGIN_DIR}"
echo "      -> Installed pre-built plugin successfully."

# 2. Install AI Skill for Antigravity, Claude Code, and Codex
echo "[2/3] Installing 'visual-paradigm' AI Skill..."
SKILL_SRC="${REPO_ROOT}/plugin/skills/visual-paradigm"
for DST in "${HOME}/.gemini/config/skills/visual-paradigm" "${HOME}/.claude/skills/visual-paradigm" "${HOME}/.codex/skills/visual-paradigm"; do
    mkdir -p "$(dirname "${DST}")"
    rm -rf "${DST}"
    cp -R "${SKILL_SRC}" "${DST}"
    echo "      -> Installed skill to: ${DST}"
done

# 3. Register MCP Server in Antigravity, Claude Code, and Codex
echo "[3/3] Registering MCP Server (http://localhost:2026/mcp)..."
AGY_CFG="${HOME}/.gemini/config/mcp_config.json"
mkdir -p "$(dirname "${AGY_CFG}")"
if command -v python3 &>/dev/null; then
    python3 -c '
import json, os
p = os.path.expanduser("~/.gemini/config/mcp_config.json")
data = {}
if os.path.exists(p):
    try:
        with open(p, "r", encoding="utf-8") as f:
            data = json.load(f)
    except Exception:
        data = {}
if "mcpServers" not in data or not isinstance(data["mcpServers"], dict):
    data["mcpServers"] = {}
data["mcpServers"]["visual-paradigm"] = {"url": "http://localhost:2026/mcp"}
with open(p, "w", encoding="utf-8") as f:
    json.dump(data, f, indent=2)
print("      -> Registered MCP server in:", p)
'
fi

if command -v claude &>/dev/null; then
    claude mcp add --transport http --scope user visual-paradigm http://localhost:2026/mcp || true
fi
if command -v codex &>/dev/null; then
    codex mcp add visual-paradigm --url http://localhost:2026/mcp || true
fi

echo "=========================================================="
echo "  [SUCCESS] Setup finished! Start Visual Paradigm to run  "
echo "  the MCP server at http://localhost:2026/mcp             "
echo "=========================================================="
