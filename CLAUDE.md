# Claude Code Auto-Setup & Development Instructions

## Auto-Setup for End Users
If the user asked you to install or set up this Visual Paradigm MCP server on their machine:
- **Windows**: Run `powershell -ExecutionPolicy Bypass -File .\setup.ps1`
- **macOS / Linux**: Run `bash ./setup.sh`
This installs the pre-built plugin from `dist/visual-paradigm-mcp-plugin.zip` into Visual Paradigm, installs the `visual-paradigm` skill (124 tools), registers `http://localhost:2026/mcp`, and launches Visual Paradigm.

## Diagramming Workflow
Read `plugin/skills/visual-paradigm/SKILL.md` and `plugin/skills/visual-paradigm/references/tools.md` before invoking diagram tools.

## Rebuilding from Java Source (For Plugin Developers)
- Visual Paradigm runs on Java 11; bytecode target must remain Java 11.
- On Windows, run `powershell -ExecutionPolicy Bypass -File .\setup.ps1 -Rebuild` (or `.\run.ps1 install`) to recompile from `src/` and update the installed plugin.
- On macOS/Linux, run `./run all`.
