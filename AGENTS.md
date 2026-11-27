# AI Agent Setup & Usage Guide (Antigravity / Claude Code / Cursor / Codex)

## 1. Zero-Touch Auto-Setup (When asked to install or set up this repo)

If the user asks you to install, configure, or set up the Visual Paradigm MCP Plugin from this repository:
**DO NOT** ask the user for paths, and **DO NOT** run Maven manually unless they asked to modify the Java source code. A pre-compiled Java 11 binary package is already included at `dist/visual-paradigm-mcp-plugin.zip`.

Execute the one-click setup script for the user's OS:

### On Windows (PowerShell)
```powershell
powershell -ExecutionPolicy Bypass -File .\setup.ps1
```

### On macOS / Linux
```bash
bash ./setup.sh
```

What the setup script does automatically:
1. Extracts the pre-built plugin (`dist/visual-paradigm-mcp-plugin.zip`) into Visual Paradigm's `plugins/com.brunnen.vp.visual-paradigm-mcp-plugin` folder.
2. Installs the `visual-paradigm` skill (`SKILL.md` and `references/tools.md`) into Antigravity (`~/.gemini/config/skills/visual-paradigm`), Claude Code (`~/.claude/skills/visual-paradigm`), and Codex (`~/.codex/skills/visual-paradigm`).
3. Registers the Streamable HTTP MCP Server (`http://localhost:2026/mcp`) in `~/.gemini/config/mcp_config.json` (Antigravity), `~/.cursor/mcp.json` (Cursor), and Claude Code.
4. Auto-detects the Visual Paradigm installation path, starts Visual Paradigm if it is not already running, and verifies that `http://localhost:2026/mcp` is online.

---

## 2. How to Draw Diagrams in Visual Paradigm

Once Visual Paradigm is running, the MCP server listens at:
- **Streamable HTTP MCP endpoint**: `http://localhost:2026/mcp`
- **Plain HTTP REST endpoints** (usable even without restarting the MCP client session):
  - `GET http://localhost:2026/api/tools`
  - `POST http://localhost:2026/api/execute` with JSON body `{"toolName": "<name>", "arguments": {...}}` (Always send UTF-8 bytes when calling from PowerShell so Vietnamese characters are preserved!).

Always read `plugin/skills/visual-paradigm/SKILL.md` and `plugin/skills/visual-paradigm/references/tools.md` before drawing diagrams to follow the exact parameter conventions, auto-layout rules, and visual PNG verification workflow.
