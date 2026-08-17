# Codex for Copilot

把 Windows 键盘上的 **Copilot 键**变成 Codex 桌面应用的显示/隐藏开关。

## 使用效果

- 在 Edge、Chrome、桌面或其他普通应用中按一下 Copilot 键：立即调出 Codex，并让 Codex 获得键盘焦点。
- Codex 已经在前台时再次按 Copilot 键：最小化 Codex，并回到刚才使用的窗口。
- Codex 被完全关闭时按 Copilot 键：重新启动 Codex。
- 保留当前正在查看的 Codex 任务，**不会自动新建任务**。
- Codex 和按键监听器都会在登录 Windows 后自动启动。

## 系统要求

- Windows 11。
- 带有 Copilot 键的键盘。
- 已安装并登录最新版 ChatGPT/Codex Windows 桌面应用。
- 能够使用 `winget`；如果没有，需提前手动安装 AutoHotkey v2。

Codex Windows 桌面应用可参考 [OpenAI 官方文档](https://learn.chatgpt.com/docs/windows/windows-app)。

## 安装方法

1. 在本仓库页面点击绿色的 **Code** 按钮，再选择 **Download ZIP**。
2. 解压下载的压缩包。
3. 在解压后的文件夹空白处按住 Shift 并单击鼠标右键，选择“在终端中打开”。
4. 执行：

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\install.ps1
```

安装脚本会自动完成以下操作：

1. 查找注册了 `codex://` 协议的桌面应用。
2. 查找 AutoHotkey v2；未安装时通过 `winget` 为当前用户安装。
3. 将按键脚本保存到 `%APPDATA%\CodexForCopilot`。
4. 启动按键监听器。
5. 为按键监听器和 Codex 创建开机启动项。

安装完成后无需重启，可以立即按 Copilot 键测试。

> 建议在运行任何从网络下载的 PowerShell 脚本前，先用记事本打开并检查内容。本项目的安装脚本不会上传数据，也不会修改 Codex 内部文件。

## 卸载方法

在仓库文件夹中运行：

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\uninstall.ps1
```

卸载脚本会移除：

- Copilot 键映射。
- 本工具的 AutoHotkey 脚本。
- 本工具创建的两个开机启动项。

它不会卸载 Codex，也不会卸载 AutoHotkey，因为 AutoHotkey 可能还被其他脚本使用。

## 工作原理

大多数 Windows Copilot 键会发送 `Win + Shift + F23`。少数键盘会直接发送 `F23`。本工具同时监听两种按键形式。

按下按键后：

1. 如果 Codex 不在前台，脚本先记住当前窗口，再恢复并激活 Codex。
2. 如果 Codex 已在前台，脚本最小化 Codex，并尝试重新激活之前记住的窗口。
3. 如果 Codex 没有运行，脚本通过系统注册的 `codex://` 协议启动它。

## 常见问题

### 按键没有反应

1. 打开任务管理器，检查是否存在 AutoHotkey 进程。
2. 检查 `%APPDATA%\Microsoft\Windows\Start Menu\Programs\Startup` 中是否存在 `Codex for Copilot.lnk`。
3. 打开“任务管理器 → 启动应用”，确认本工具没有被手动禁用。
4. 重新运行 `install.ps1`，安装脚本可以安全地覆盖并修复原有配置。

### 按键仍然打开 Microsoft Copilot

某些 Windows 版本或厂商键盘软件可能优先接管 Copilot 键。请先在 Windows 设置或电脑厂商的键盘管理工具中关闭原有 Copilot 键动作，然后重新运行安装脚本。

### 在管理员窗口或系统弹窗中无效

Windows 登录界面、锁屏界面、UAC 管理员确认窗口等“安全桌面”不会让普通用户进程接收全局快捷键，这是 Windows 的安全限制。

### 会不会创建新的 Codex 任务

不会。本工具只显示、恢复、聚焦或最小化 Codex，不会调用新建任务入口。

## 隐私与安全

- 不收集遥测。
- 不上传文件或使用记录。
- 不读取 Codex 对话内容。
- 唯一可能发生的联网操作，是在缺少 AutoHotkey 时通过 `winget` 安装 AutoHotkey v2。
- 不修改 Codex 安装目录中的任何文件。

## 免责声明

这是社区制作的非官方工具，与 OpenAI、Microsoft 和 AutoHotkey 官方没有隶属关系。

## 许可证

本项目采用 MIT 许可证，详见 [LICENSE](LICENSE)。
