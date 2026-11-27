param(
    [Parameter(Position=0)]
    [ValidateSet("build", "package", "install", "health", "start-vp")]
    [string]$Command = "install"
)

$ErrorActionPreference = "Stop"
$env:JAVA_HOME = "C:\Program Files\Java\jdk-17"
$mvn = "C:\Program Files\JetBrains\IntelliJ IDEA 2024.3.5\plugins\maven\lib\maven3\bin\mvn.cmd"
$vpExe = "E:\VisualParadym\Visual Paradigm CE 18.1\bin\Visual Paradigm.exe"

Set-Location $PSScriptRoot

switch ($Command) {
    "build" {
        & $mvn clean compile -P windows
    }
    "package" {
        & $mvn clean package -P windows
    }
    "install" {
        & $mvn clean install -P windows,install
        Write-Host "[SUCCESS] Plugin installed to $env:APPDATA\VisualParadigm\plugins\com.brunnen.vp.visual-paradigm-mcp-plugin" -ForegroundColor Green
    }
    "start-vp" {
        Invoke-CimMethod -ClassName Win32_Process -MethodName Create -Arguments @{ CommandLine = "`"$vpExe`"" } | Out-Null
        Write-Host "[INFO] Starting Visual Paradigm..." -ForegroundColor Cyan
    }
    "health" {
        $resp = Invoke-RestMethod -Uri "http://127.0.0.1:2026/api/execute" -Method Post -ContentType "application/json" -Body '{"toolName":"getProjectInfo","arguments":{}}'
        Write-Host "[SUCCESS] MCP Server is UP at http://localhost:2026/mcp" -ForegroundColor Green
        Write-Host ($resp | ConvertTo-Json -Depth 5)
    }
}
