# 自动化

这是一个 Windows 本地控制台项目，用于连接 Android 手机后自动刷视频（抖音 / 小红书 / 快手），并支持一键停止、可选退出 App、基础投屏控制。

## 运行环境

- Windows 10/11
- Python 3.10+
- PowerShell 5.1+
- Android 手机（开启开发者模式 + USB 调试）
- Android SDK Platform-Tools（需要 `adb.exe`）
- （可选）scrcpy（用于投屏）

## 目录说明

- `phone_dashboard.py`：本地 HTTP 控制台后端
- `phone_dashboard_web/`：控制台前端页面
- `android_tools/*.ps1`：自动刷视频与控制脚本
- `launch-phone-dashboard.cmd`：一键启动控制台

## 使用方式

1. 将 Android SDK Platform-Tools 放到：
   `android_tools/platform-tools/adb.exe`
2. 如需投屏，将 scrcpy 放到：
   `android_tools/scrcpy/scrcpy.exe`
3. 手机连接电脑（USB），并在手机上授权 USB 调试。
4. 启动控制台：
   - 双击 `launch-phone-dashboard.cmd`
   - 或执行 `python phone_dashboard.py`
5. 浏览器打开 `http://127.0.0.1:8765`，在页面中配置参数并启动对应工具。

## 说明

当前实现目标：自动刷视频。

## 后续拓展

后续计划：接入 AI（识别页面状态、智能节奏控制、异常自动恢复）。
