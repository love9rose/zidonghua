# android_tools 说明

此目录包含自动化脚本本体（PowerShell）。

运行前请手动补齐以下依赖目录：

- `platform-tools/adb.exe`
- `scrcpy/scrcpy.exe`（仅投屏功能需要）

建议结构：

```text
android_tools/
  platform-tools/
    adb.exe
  scrcpy/
    scrcpy.exe
  *.ps1
  *.cmd
```
