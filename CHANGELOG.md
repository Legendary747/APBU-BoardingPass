# 更新记录 / Changelog

## v1.1.0-alpha.3 (开发中 / Unreleased)

- 选航线前按 F7 两次恢复登机流程。分别记录乘客放行和是否承运货物。<br>
  Confirm F7 before selecting a flight to replay boarding. Passenger admission and freight acceptance are independent.
- 核对座位、经营收入和生成的货物，最后恢复行李。重开后订单不兼容时会停止。<br>
  Check seats, earnings and generated items before restoring baggage. Incompatible freight offers block replay.

## v1.1.0-alpha.2 (开发中 / Unreleased)

- 选定航班后，在同一份记录中保存航点、天气、乘客、安检请求和行李，保留上一份可用记录。<br>
  Capture route, weather, passengers, gate requests and cargo together. Keep the previous usable checkpoint.
- F7 双确认，仅在记录匹配时尝试回写行李固定字段。尚未实机验证，不能重建航班或乘客。<br>
  Double-confirm with F7 to try applying matching cargo ties. No in-game validation or route and passenger recreation yet.

## v1.1.0-alpha.1 (开发中 / Unreleased)

- 记录行李类型、批次、格位、固定和转向状态，以及航班合同索引与航线种子。<br>
  Record luggage type, lot, cells, fastening and orientation alongside the contract index and route seed.
- 使用当前世界的控制器查询，避开跨场景时直接访问玩家数组。崩溃修复效果仍待实机验证。<br>
  Look up the controller through the current world to avoid indexing the player array during travel. In-game crash verification is pending.
- 仍使用 BP1 经营存档。行李和航线恢复尚未实现。<br>
  Campaign saves still use BP1. Cargo and route restoration are pending.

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
