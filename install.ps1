#requires -version 5.1

[CmdletBinding()]
param(
    [switch]$ValidateOnly
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

function Write-Step {
    param([Parameter(Mandatory = $true)][string]$Message)
    Write-Host "[Codex for Copilot] $Message" -ForegroundColor Cyan
}

function Get-CodexAppInfo {
    $packages = Get-AppxPackage | Where-Object {
        $_.Name -like 'OpenAI.*' -or $_.Publisher -like '*OpenAI*'
    }

    foreach ($package in $packages) {
        $manifestPath = Join-Path $package.InstallLocation 'AppxManifest.xml'
        if (-not (Test-Path -LiteralPath $manifestPath)) {
            continue
        }

        try {
            [xml]$manifest = Get-Content -Raw -LiteralPath $manifestPath
            $protocolNode = $manifest.SelectSingleNode("//*[local-name()='Protocol' and translate(@Name,'CODEX','codex')='codex']")
            if (-not $protocolNode) {
                continue
            }

            $applicationNode = $protocolNode
            while ($applicationNode -and $applicationNode.LocalName -ne 'Application') {
                $applicationNode = $applicationNode.ParentNode
            }

            if (-not $applicationNode) {
                continue
            }

            $appId = $applicationNode.GetAttribute('Id')
            $relativeExecutable = $applicationNode.GetAttribute('Executable') -replace '/', '\'
            if ([string]::IsNullOrWhiteSpace($appId) -or [string]::IsNullOrWhiteSpace($relativeExecutable)) {
                continue
            }

            return [pscustomobject]@{
                Aumid          = "$($package.PackageFamilyName)!$appId"
                ExecutableName = Split-Path -Leaf $relativeExecutable
                ExecutablePath = Join-Path $package.InstallLocation $relativeExecutable
                PackageName    = $package.Name
            }
        }
        catch {
            continue
        }
    }

    return $null
}

function Find-AutoHotkeyV2 {
    $candidates = @(
        (Join-Path $env:LOCALAPPDATA 'Programs\AutoHotkey\v2\AutoHotkey64.exe'),
        (Join-Path $env:LOCALAPPDATA 'Programs\AutoHotkey\v2\AutoHotkey32.exe'),
        (Join-Path $env:ProgramFiles 'AutoHotkey\v2\AutoHotkey64.exe'),
        (Join-Path $env:ProgramFiles 'AutoHotkey\v2\AutoHotkey32.exe')
    )

    if (${env:ProgramFiles(x86)}) {
        $candidates += Join-Path ${env:ProgramFiles(x86)} 'AutoHotkey\v2\AutoHotkey32.exe'
    }

    foreach ($candidate in $candidates) {
        if (Test-Path -LiteralPath $candidate) {
            return $candidate
        }
    }

    return $null
}

function New-StartupShortcut {
    param(
        [Parameter(Mandatory = $true)][string]$Path,
        [Parameter(Mandatory = $true)][string]$TargetPath,
        [Parameter(Mandatory = $true)][string]$Arguments,
        [Parameter(Mandatory = $true)][string]$Description,
        [string]$WorkingDirectory,
        [string]$IconLocation
    )

    $shell = New-Object -ComObject WScript.Shell
    $shortcut = $shell.CreateShortcut($Path)
    $shortcut.TargetPath = $TargetPath
    $shortcut.Arguments = $Arguments
    $shortcut.Description = $Description

    if ($WorkingDirectory) {
        $shortcut.WorkingDirectory = $WorkingDirectory
    }
    if ($IconLocation) {
        $shortcut.IconLocation = $IconLocation
    }

    $shortcut.Save()
}

$isWindowsPlatform = if (Get-Variable -Name IsWindows -ErrorAction SilentlyContinue) {
    [bool](Get-Variable -Name IsWindows -ValueOnly)
}
else {
    $env:OS -eq 'Windows_NT'
}

if (-not $isWindowsPlatform) {
    throw '此脚本仅支持 Windows。'
}

Write-Step '正在检查 Codex 桌面应用……'
$codex = Get-CodexAppInfo
if (-not $codex) {
    throw '没有找到支持 codex:// 协议的 Codex 桌面应用。请先从 https://chatgpt.com/download 安装最新版桌面应用并登录，然后重新运行此脚本。'
}

Write-Step "已找到 Codex：$($codex.PackageName)"

$autoHotkey = Find-AutoHotkeyV2
if (-not $autoHotkey) {
    Write-Step '没有找到 AutoHotkey v2，正在通过 winget 为当前用户安装……'
    $winget = Get-Command winget.exe -ErrorAction SilentlyContinue
    if (-not $winget) {
        throw '电脑上没有 winget。请先安装 AutoHotkey v2（https://www.autohotkey.com/），然后重新运行此脚本。'
    }

    & $winget.Source install --id AutoHotkey.AutoHotkey --exact --source winget --scope user --silent --accept-source-agreements --accept-package-agreements
    $autoHotkey = Find-AutoHotkeyV2
    if (-not $autoHotkey) {
        throw 'AutoHotkey v2 安装后仍未找到可执行文件。请重新登录 Windows 后再次运行此脚本。'
    }
}

Write-Step "已找到 AutoHotkey：$autoHotkey"

$installDirectory = Join-Path $env:APPDATA 'CodexForCopilot'
$autoHotkeyScript = Join-Path $installDirectory 'CodexForCopilot.ahk'

$scriptTemplate = @'
#Requires AutoHotkey v2.0
#SingleInstance Force

codexExe := "__CODEX_EXE__"
previousWindow := 0

ToggleCodex(*) {
    global previousWindow, codexExe

    codexWindow := WinExist("ahk_exe " codexExe)

    ; Codex 已经在前台时：最小化，并返回刚才使用的窗口。
    if codexWindow && WinActive("ahk_id " codexWindow) {
        try WinMinimize "ahk_id " codexWindow
        Sleep 100

        if previousWindow && WinExist("ahk_id " previousWindow)
            try WinActivate "ahk_id " previousWindow

        return
    }

    ; 调出 Codex 前，记住当前窗口。
    previousWindow := WinExist("A")

    ; Codex 被彻底关闭时才重新启动；不会自动新建任务。
    if !codexWindow
        Run "codex://"

    ActivateCodexWindow()
}

ActivateCodexWindow(*) {
    global codexExe

    ; 最多等待四秒，让 Codex 窗口完成启动。
    codexWindow := 0
    Loop 40 {
        Sleep 100
        codexWindow := WinExist("ahk_exe " codexExe)
        if codexWindow
            break
    }

    if !codexWindow
        return

    targetWindow := "ahk_id " codexWindow
    try WinShow targetWindow
    try WinRestore targetWindow
    Sleep 100
    try WinActivate targetWindow

    ; 如果 Windows 没有立即交出前台焦点，再重试一次。
    if !WinWaitActive(targetWindow, , 2) {
        try DllCall("SetForegroundWindow", "Ptr", codexWindow)
        try WinActivate targetWindow
    }
}

; 大多数 Copilot 键会发送 Win+Shift+F23。
#+F23::ToggleCodex()

; 兼容少数直接发送 F23 的键盘。
F23::ToggleCodex()
'@

$scriptContent = $scriptTemplate.Replace('__CODEX_EXE__', $codex.ExecutableName)

if ($ValidateOnly) {
    Write-Host ''
    Write-Host '验证通过：已找到 Codex、AutoHotkey v2，并成功生成配置内容。' -ForegroundColor Green
    return
}

New-Item -ItemType Directory -Path $installDirectory -Force | Out-Null
Set-Content -LiteralPath $autoHotkeyScript -Value $scriptContent -Encoding UTF8
Write-Step "已写入按键脚本：$autoHotkeyScript"

$startupDirectory = [Environment]::GetFolderPath('Startup')
$listenerShortcutName = 'Codex for Copilot.lnk'
$codexShortcutName = 'Codex for Copilot - Codex 自启动.lnk'
$listenerShortcut = Join-Path $startupDirectory $listenerShortcutName
$codexShortcut = Join-Path $startupDirectory $codexShortcutName

New-StartupShortcut `
    -Path $listenerShortcut `
    -TargetPath $autoHotkey `
    -Arguments ('"' + $autoHotkeyScript + '"') `
    -Description '使用 Copilot 键显示或最小化 Codex' `
    -WorkingDirectory $installDirectory

New-StartupShortcut `
    -Path $codexShortcut `
    -TargetPath (Join-Path $env:WINDIR 'explorer.exe') `
    -Arguments ('shell:AppsFolder\' + $codex.Aumid) `
    -Description '登录 Windows 时自动启动 Codex' `
    -WorkingDirectory $env:WINDIR `
    -IconLocation ($codex.ExecutablePath + ',0')

# 如果用户曾在“任务管理器 > 启动应用”中禁用过同名项目，移除禁用记录，
# 让新建的启动快捷方式按 Windows 默认规则启用。
$startupApprovalPath = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\StartupFolder'
foreach ($shortcutName in @($listenerShortcutName, $codexShortcutName)) {
    Remove-ItemProperty -LiteralPath $startupApprovalPath -Name $shortcutName -ErrorAction SilentlyContinue
}

# 只结束本工具自己的旧监听器，不影响其他 AutoHotkey 脚本。
$escapedScriptPath = [regex]::Escape($autoHotkeyScript)
Get-CimInstance Win32_Process -Filter "Name = 'AutoHotkey64.exe' OR Name = 'AutoHotkey32.exe'" -ErrorAction SilentlyContinue |
    Where-Object { $_.CommandLine -match $escapedScriptPath } |
    ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }

Start-Process -FilePath $autoHotkey -ArgumentList ('"' + $autoHotkeyScript + '"') -WindowStyle Hidden
Start-Sleep -Milliseconds 700

$listenerRunning = Get-CimInstance Win32_Process -Filter "Name = 'AutoHotkey64.exe' OR Name = 'AutoHotkey32.exe'" -ErrorAction SilentlyContinue |
    Where-Object { $_.CommandLine -match $escapedScriptPath }

if (-not $listenerRunning) {
    throw '配置已经写入，但按键监听器没有成功启动。请查看 AutoHotkey 是否弹出了错误提示。'
}

Write-Host ''
Write-Host '安装完成。' -ForegroundColor Green
Write-Host '第一次按 Copilot 键：调出并聚焦 Codex。'
Write-Host '再次按 Copilot 键：最小化 Codex，并返回之前使用的窗口。'
Write-Host 'Codex 与按键监听器均已设置为登录 Windows 后自动启动。'
Write-Host '此工具不会自动新建 Codex 任务。'
