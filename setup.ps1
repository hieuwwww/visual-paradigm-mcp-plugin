param(
    [switch]$Rebuild,
    [switch]$SkipLaunch
)

$ErrorActionPreference = "Stop"
$RepoRoot = $PSScriptRoot
$ZipPath = Join-Path $RepoRoot "dist\visual-paradigm-mcp-plugin.zip"
$VpAppData = Join-Path $env:APPDATA "VisualParadigm"
$VpPluginsDir = Join-Path $VpAppData "plugins"
$TargetPluginDir = Join-Path $VpPluginsDir "com.brunnen.vp.visual-paradigm-mcp-plugin"

Write-Host "==========================================================" -ForegroundColor Cyan
Write-Host "  Visual Paradigm MCP Plugin - Zero-Touch Auto-Installer  " -ForegroundColor Cyan
Write-Host "==========================================================" -ForegroundColor Cyan

# Helper: Locate Visual Paradigm installation folder from .vpsuite_installation.xml
function Get-VpSuiteDir {
    $xmlFile = Join-Path $VpAppData ".vpsuite_installation.xml"
    if (Test-Path $xmlFile) {
        try {
            [xml]$xml = Get-Content $xmlFile
            $suitePath = $xml.suites.suite.path
            if ($suitePath -is [array]) { $suitePath = $suitePath[-1] }
            if ($suitePath -and (Test-Path $suitePath)) {
                return $suitePath
            }
        } catch {}
    }
    $candidates = @(
        "C:\Program Files\Visual Paradigm*",
        "C:\Program Files (x86)\Visual Paradigm*",
        "D:\*Visual*Paradigm*\Visual Paradigm*",
        "E:\*Visual*Paradigm*\Visual Paradigm*",
        "D:\Visual Paradigm*",
        "E:\Visual Paradigm*"
    )
    $found = Get-Item $candidates -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($found) { return $found.FullName }
    return $null
}

$VpSuiteDir = Get-VpSuiteDir
if ($VpSuiteDir) {
    Write-Host "[INFO] Detected Visual Paradigm at: $VpSuiteDir" -ForegroundColor Green
} else {
    Write-Host "[WARN] Could not auto-detect Visual Paradigm installation folder, proceeding with plugin & MCP config installation..." -ForegroundColor Yellow
}

# Optional: Rebuild from source if requested or if pre-built zip is missing
if ($Rebuild -or -not (Test-Path $ZipPath)) {
    Write-Host "[INFO] Building plugin from Java source..." -ForegroundColor Cyan
    if (-not $VpSuiteDir) {
        throw "Visual Paradigm installation folder not found. Cannot rebuild from source."
    }
    $VpLibDir = Join-Path $VpSuiteDir "lib"
    $JdkCandidates = @(
        "C:\Program Files\Java\jdk-17*",
        "C:\Program Files\Java\jdk-21*",
        "C:\Program Files\Eclipse Adoptium\jdk-17*",
        "C:\Program Files\Eclipse Adoptium\jdk-21*",
        "$env:USERPROFILE\.jdks\*"
    )
    $JdkDir = Get-Item $JdkCandidates -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($JdkDir) { $env:JAVA_HOME = $JdkDir.FullName }

    $MvnCmd = "mvn"
    if (-not (Get-Command "mvn" -ErrorAction SilentlyContinue)) {
        $IdeaMvn = Get-Item "C:\Program Files\JetBrains\*\plugins\maven\lib\maven3\bin\mvn.cmd" -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($IdeaMvn) { $MvnCmd = $IdeaMvn.FullName }
    }
    Push-Location $RepoRoot
    try {
        & $MvnCmd clean package "-Dvp.lib.dir=$VpLibDir" "-DskipTests"
        New-Item -ItemType Directory -Force -Path (Join-Path $RepoRoot "dist") | Out-Null
        Copy-Item (Join-Path $RepoRoot "target\visual-paradigm-mcp-plugin.zip") $ZipPath -Force
    } finally {
        Pop-Location
    }
}

# 1. Install Plugin into Visual Paradigm plugins directory
Write-Host "[1/4] Installing plugin to: $TargetPluginDir" -ForegroundColor Cyan
New-Item -ItemType Directory -Force -Path $VpPluginsDir | Out-Null
$MainJar = Join-Path $TargetPluginDir "lib\visual-paradigm-mcp-plugin.jar"
$VpListening = Get-NetTCPConnection -LocalPort 2026 -State Listen -ErrorAction SilentlyContinue

if ((Test-Path $MainJar) -and $VpListening -and (-not $Rebuild)) {
    Write-Host "      -> Plugin is already installed and active in running Visual Paradigm." -ForegroundColor Green
} else {
    try {
        if (Test-Path $TargetPluginDir) {
            Remove-Item -Path $TargetPluginDir -Recurse -Force -ErrorAction Stop
        }
        New-Item -ItemType Directory -Force -Path $TargetPluginDir | Out-Null
        Expand-Archive -Path $ZipPath -DestinationPath $TargetPluginDir -Force
        Write-Host "      -> Installed pre-built plugin successfully." -ForegroundColor Green
    } catch {
        Write-Host "      -> Note: Visual Paradigm currently locks plugin JARs ($($_.Exception.Message)). Close VP to update JARs." -ForegroundColor Yellow
    }
}

# 2. Install Skill for Antigravity, Claude Code, and Codex
Write-Host "[2/4] Installing 'visual-paradigm' AI Skill..." -ForegroundColor Cyan
$SkillSource = Join-Path $RepoRoot "plugin\skills\visual-paradigm"
if (Test-Path $SkillSource) {
    $SkillTargets = @(
        (Join-Path $env:USERPROFILE ".gemini\config\skills\visual-paradigm"),
        (Join-Path $env:USERPROFILE ".claude\skills\visual-paradigm"),
        (Join-Path $env:USERPROFILE ".codex\skills\visual-paradigm")
    )
    foreach ($dst in $SkillTargets) {
        $parentDir = Split-Path $dst -Parent
        New-Item -ItemType Directory -Force -Path $parentDir | Out-Null
        if (Test-Path $dst) { Remove-Item -Path $dst -Recurse -Force }
        Copy-Item -Path $SkillSource -Destination $dst -Recurse -Force
        Write-Host "      -> Installed skill to: $dst" -ForegroundColor Green
    }
}

# 3. Register MCP Server in Antigravity, Cursor, and Claude Code configs
Write-Host "[3/4] Registering MCP Server (http://localhost:2026/mcp)..." -ForegroundColor Cyan

function Update-McpJsonConfig($ConfigPath) {
    $parent = Split-Path $ConfigPath -Parent
    New-Item -ItemType Directory -Force -Path $parent | Out-Null
    $jsonObj = @{}
    if (Test-Path $ConfigPath) {
        try {
            $raw = Get-Content $ConfigPath -Raw -Encoding UTF8
            if ($raw -and $raw.Trim().Length -gt 0) {
                $parsed = $raw | ConvertFrom-Json
                foreach ($p in $parsed.PSObject.Properties) {
                    $jsonObj[$p.Name] = $p.Value
                }
            }
        } catch {}
    }
    if (-not $jsonObj.ContainsKey("mcpServers") -or $null -eq $jsonObj["mcpServers"]) {
        $jsonObj["mcpServers"] = @{}
    } else {
        $serversMap = @{}
        foreach ($p in $jsonObj["mcpServers"].PSObject.Properties) {
            $serversMap[$p.Name] = $p.Value
        }
        $jsonObj["mcpServers"] = $serversMap
    }
    $jsonObj["mcpServers"]["visual-paradigm"] = @{
        url = "http://localhost:2026/mcp"
    }
    $outJson = $jsonObj | ConvertTo-Json -Depth 10
    [System.IO.File]::WriteAllText($ConfigPath, $outJson, (New-Object System.Text.UTF8Encoding($false)))
    Write-Host "      -> Registered MCP server in: $ConfigPath" -ForegroundColor Green
}

# Antigravity global MCP config
Update-McpJsonConfig (Join-Path $env:USERPROFILE ".gemini\config\mcp_config.json")
if (Test-Path (Join-Path $env:USERPROFILE ".gemini\antigravity\mcp_config.json")) {
    Update-McpJsonConfig (Join-Path $env:USERPROFILE ".gemini\antigravity\mcp_config.json")
}
# Cursor MCP config (if Cursor exists)
if (Test-Path (Join-Path $env:USERPROFILE ".cursor")) {
    Update-McpJsonConfig (Join-Path $env:USERPROFILE ".cursor\mcp.json")
}
# Claude Code CLI (if installed)
if (Get-Command "claude" -ErrorAction SilentlyContinue) {
    try {
        & claude mcp add --transport http --scope user visual-paradigm http://localhost:2026/mcp 2>$null | Out-Null
        Write-Host "      -> Registered MCP server via Claude CLI" -ForegroundColor Green
    } catch {}
}

# 4. Launch Visual Paradigm and verify port 2026
Write-Host "[4/4] Verifying Visual Paradigm MCP Server on port 2026..." -ForegroundColor Cyan
$Listening = Get-NetTCPConnection -LocalPort 2026 -State Listen -ErrorAction SilentlyContinue
if (-not $Listening -and -not $SkipLaunch -and $VpSuiteDir) {
    $VpExe = Join-Path $VpSuiteDir "bin\Visual Paradigm.exe"
    if (Test-Path $VpExe) {
        Write-Host "      -> Starting Visual Paradigm ($VpExe)..." -ForegroundColor Cyan
        Invoke-CimMethod -ClassName Win32_Process -MethodName Create -Arguments @{ CommandLine = "`"$VpExe`"" } | Out-Null
        for ($i = 0; $i -lt 30; $i++) {
            Start-Sleep -Seconds 2
            $Listening = Get-NetTCPConnection -LocalPort 2026 -State Listen -ErrorAction SilentlyContinue
            if ($Listening) { break }
        }
    }
}

if ($Listening) {
    try {
        $resp = Invoke-RestMethod -Uri "http://127.0.0.1:2026/api/execute" -Method Post -ContentType "application/json" -Body '{"toolName":"getProjectInfo","arguments":{}}'
        Write-Host "==========================================================" -ForegroundColor Green
        Write-Host "  [SUCCESS] Visual Paradigm MCP Server is UP on port 2026 " -ForegroundColor Green
        Write-Host "  Project Info: $($resp.result)" -ForegroundColor Green
        Write-Host "==========================================================" -ForegroundColor Green
    } catch {
        Write-Host "[INFO] Port 2026 is listening. Visual Paradigm is ready!" -ForegroundColor Green
    }
} else {
    Write-Host "[INFO] Setup completed! Start Visual Paradigm to activate http://localhost:2026/mcp" -ForegroundColor Yellow
}
