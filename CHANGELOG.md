# 更新记录 / Changelog

## v1.0.0-beta.1

首个公开测试版，面向 Steam Demo Build 27809580 单人模式。
First public beta for solo play on Steam Demo build 27809580.

- 游戏内中文菜单、四个手动槽、快存、每日自动存档和读档前备份。<br>
  Native Chinese menu, four manual slots, quicksave, daily autosave and a pre-load backup.
- 主菜单选档继续，存档包含经营数据、时间和场景预览。<br>
  Resume from the main menu with campaign details, timestamps and scene previews.
- 主存档损坏时尝试读取上一份有效备份。<br>
  Try the previous backup when the primary save is invalid.

### 验证范围 / Verification

实机验证了手动存读、重启后继续、快存快读、场景预览和读档前备份。跨天自动保存、损坏回退和联机限制使用模拟状态测试。<br>
In-game checks covered manual saves and loads, resume after restart, quicksave and quickload, previews and pre-load backup. Day transitions, corruption recovery and multiplayer guards were tested with simulated state.

### 版本管理 / Versioning

使用语义化版本号。发布时同步更新 `VERSION`、`main.lua`、README 徽章和本文件。标签使用 `v` 前缀，测试版使用 `-beta.N`。<br>
Use semantic versions. Update `VERSION`, `main.lua`, the README badge and this file together. Prefix tags with `v` and use `-beta.N` for betas.

在仓库根目录运行 `lua tests/solo.lua`（Lua 5.3）。测试使用内存中的模拟文件。<br>
Run `lua tests/solo.lua` from the repository root with Lua 5.3. All test saves stay in memory.
