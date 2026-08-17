#requires -version 5.1

[CmdletBinding()]
param()

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$installDirectory = Join-Path $env:APPDATA 'CodexForCopilot'
$autoHotkeyScript = Join-Path $installDirectory 'CodexForCopilot.ahk'
$startupDirectory = [Environment]::GetFolderPath('Startup')
$shortcutNames = @(
    'Codex for Copilot.lnk',
    'Codex for Copilot - Codex 自启动.lnk'
)

Write-Host '[Codex for Copilot] 正在停止按键监听器……' -ForegroundColor Cyan
$escapedScriptPath = [regex]::Escape($autoHotkeyScript)
Get-CimInstance Win32_Process -Filter "Name = 'AutoHotkey64.exe' OR Name = 'AutoHotkey32.exe'" -ErrorAction SilentlyContinue |
    Where-Object { $_.CommandLine -match $escapedScriptPath } |
    ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }

foreach ($shortcutName in $shortcutNames) {
    $shortcutPath = Join-Path $startupDirectory $shortcutName
    Remove-Item -LiteralPath $shortcutPath -Force -ErrorAction SilentlyContinue
}

$startupApprovalPath = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\StartupFolder'
foreach ($shortcutName in $shortcutNames) {
    Remove-ItemProperty -LiteralPath $startupApprovalPath -Name $shortcutName -ErrorAction SilentlyContinue
}

if (Test-Path -LiteralPath $installDirectory) {
    $roamingRoot = [IO.Path]::GetFullPath($env:APPDATA + [IO.Path]::DirectorySeparatorChar)
    $resolvedTarget = [IO.Path]::GetFullPath($installDirectory)

    $roamingDirectory = $roamingRoot.TrimEnd([IO.Path]::DirectorySeparatorChar)
    if (-not $resolvedTarget.StartsWith($roamingRoot, [StringComparison]::OrdinalIgnoreCase) -or $resolvedTarget -eq $roamingDirectory) {
        throw "拒绝删除不安全的路径：$resolvedTarget"
    }

    Remove-Item -LiteralPath $resolvedTarget -Recurse -Force
}

Write-Host ''
Write-Host '卸载完成。' -ForegroundColor Green
Write-Host '已移除 Copilot 键映射和本工具创建的两个开机启动项。'
Write-Host 'Codex 和 AutoHotkey 本身没有被卸载。'
