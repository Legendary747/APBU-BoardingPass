<div align="center">

# BoardingPass · 航班存档

**ALL PASSENGERS BUCKLE UP Demo** · 单人经营进度存档 / Single-player campaign saves

[![Version](https://img.shields.io/badge/version-1.1.0--alpha.2-126e82?style=flat-square)](CHANGELOG.md)
[![UE4SS](https://img.shields.io/badge/UE4SS-4.0.0-5145a5?style=flat-square)](https://github.com/UE4SS-RE/RE-UE4SS/releases/tag/v4.0.0)
![Windows x64](https://img.shields.io/badge/Windows-x64-0078D4?style=flat-square)
[![MIT](https://img.shields.io/badge/license-MIT-26835d?style=flat-square)](LICENSE)

**开发分支 · F7 实验性回写行李固定状态。航线与乘客仍需重新匹配。**<br>
**Development build · F7 tests cargo ties on matching flights. Route and passenger recreation are pending.**

[上一版 / Previous beta](https://github.com/Legendary747/APBU-BoardingPass/releases/tag/v1.0.0-beta.1) · [中文安装指南](#cn) · [English guide](#en) · [下载源码 / Download ZIP](https://github.com/Legendary747/APBU-BoardingPass/archive/refs/heads/feature/cargo-route-restore.zip) · [更新记录 / Changelog](CHANGELOG.md)

![游戏内航班存档页，显示槽位、画面预览和经营数据 / In-game save slots with a scene preview and campaign details](docs/BoardingPass.jpg)

*实机截图，使用第 2 天测试数据。In-game screenshot with sample Day 2 data.*

</div>

<a id="cn"></a>

## 中文指南

在登机口保存经营进度，下次从主菜单选档继续。菜单使用游戏内的 Unreal UMG 控件，界面为简体中文。每个槽位显示保存时间、经营数据和 640 × 360 场景预览。预览生成失败时仍会尝试保存数据。

**常规经营存档仅限单人机长，在登机口选择航班前使用。** 菜单不会暂停游戏。存档记录天数、资金、配额轮次、目标与完成金额、剩余航班、机体升级和救援绳数量。航线、天气、场景、角色位置、乘客、物品和飞行状态不会恢复。

### 货舱恢复实验

备份整个 `BoardingPass` 目录，用新的单人测试局验证。启用每日自动存档，在选好航班后等待两次相同的采样。航线、乘客、安检和行李记录会写到 `Saves/board-*.csv`，文件会逐渐累积。关闭自动存档会停止采样。

再次进入同一航班，安检空闲、手上没有行李时按 **F7** 检查上次进局的记录。匹配时五秒内再按 **F7** 尝试回写。只处理能唯一匹配且尚未固定的行李。新局的航线、乘客、安检和物品可能不同，此时不会回写。**无法重建航线或乘客，未验证实际摆放和结算。** 详见 [实验版说明](INSTALL.txt)。

### 安装

当前分支仅通过模拟测试。上个 Beta 已测试 Steam Windows x64 Demo `v1.0.0-69052845`（Build `27809580`）。游戏更新后建议先用空槽测试。

1. 退出游戏。在 Steam 库右键游戏，选择 **管理 → 浏览本地文件**，进入 `TrashJet\Binaries\Win64`。
2. 下载 [UE4SS v4.0.0](https://github.com/UE4SS-RE/RE-UE4SS/releases/tag/v4.0.0) 的标准发行包，解压到此处。确认 `dwmapi.dll` 和 `ue4ss` 目录与游戏的 Shipping 程序同级。已有可用的 UE4SS 可跳过，保留 `Mods\shared\UEHelpers`。
3. 解压 [BoardingPass ZIP](https://github.com/Legendary747/APBU-BoardingPass/archive/refs/heads/feature/cargo-route-restore.zip)，打开最外层目录，只把里面的 **BoardingPass** 文件夹复制到 `ue4ss\Mods`。下载包不含加载器。
4. 用文本编辑器打开 `ue4ss\Mods\mods.txt`，在文件开头单独加入 `BoardingPass : 1`，保留其他配置。若已有该行，直接改为启用。
5. 从 Steam 启动，确认主菜单右上角出现 **航班存档**。若没有，按下方目录检查有无多套一层文件夹，再查看 `ue4ss\UE4SS.log` 中的 `[BoardingPass]`。

```text
TrashJet/Binaries/Win64/
├── dwmapi.dll
└── ue4ss/
    └── Mods/
        ├── mods.txt
        ├── shared/UEHelpers/
        └── BoardingPass/
            ├── Scripts/main.lua
            ├── Scripts/FlightData.lua
            ├── Scripts/GateUI.lua
            ├── Scripts/Pilot.lua
            └── Saves/
```

### 第一次保存与继续

- **保存**　进入「单人机长」，在登机口按 **F8**，选 01–04 中的一个槽，点「保存进度」。覆盖手动档需要确认。
- **继续**　主菜单点「航班存档」→ 选槽 →「选为继续存档」，然后在 **10 分钟内**进入「单人机长」。登机口载入后自动恢复。重新打开该槽可取消继续。
- **局内读取**　选航班前按 **F8** → 选槽 →「读取存档」并确认。选「读档前备份」可回到最近一次读取前的进度。

| 操作 | 功能 |
| --- | --- |
| F8 | 打开或关闭存档页 |
| F5 | 立即覆盖唯一的快速存档 |
| F9 | 登机口确认快读，主菜单定位到快存槽 |
| ↑ / ↓ · Enter | 切换槽位 · 选择读取或确认 |
| 自动存档 | 默认开启，从第 2 天起每天首次可存档时写入一次。读档当天不重复写入，可在菜单关闭 |

**更新与停用**　退出游戏，先备份 `ue4ss\Mods\BoardingPass\Saves`，更新时只替换 `Scripts`。要停用，在 `mods.txt` 中改为 `BoardingPass : 0`。如游戏更新后无法启动，可用 Steam 启动选项 `--disable-ue4ss` 临时停用整个加载器。

<a id="en"></a>

## English guide

Save your campaign at the gate and resume from the main menu. BoardingPass uses native Unreal UMG widgets. **The in-game UI is in Simplified Chinese.** Each slot shows a timestamp, campaign details and a 640 × 360 preview. If preview capture fails, the mod still tries to save your progress.

**Campaign saves only work in solo mode at the gate before selecting a flight.** Opening the menu leaves the game running. Saves include the day, money, quota cycle, target, earnings, flights left, aircraft upgrades and rescue lines. Routes, weather, the scene, player position, passengers, items and live flight state are excluded.

### Experimental cargo recovery

Back up `BoardingPass` and use a fresh solo test run. With autosave enabled, select a flight and let two consecutive samples agree. Route, passenger, gate and cargo data go to `Saves/board-*.csv`. These files accumulate. Disabling autosave stops sampling.

Re-enter the same flight with empty hands and no inspection underway. Press **F7** to check the previous session. Press **F7** again within five seconds to try restoring ties on uniquely matched loose luggage. A different route, roster, inspection record or item set blocks recovery. **The mod cannot recreate flights or passengers. Physical placement and payout have not been verified.**

### Installation

This branch has only been tested with simulated game state. The previous beta was tested on Steam Windows x64 Demo `v1.0.0-69052845` (build `27809580`). Try an empty slot after game updates.

1. Close the game. In Steam, right-click the game → **Manage → Browse local files**. Open `TrashJet\Binaries\Win64`.
2. Extract the standard [UE4SS v4.0.0 release](https://github.com/UE4SS-RE/RE-UE4SS/releases/tag/v4.0.0) here. Both `dwmapi.dll` and the `ue4ss` folder should sit beside the Shipping executable. Skip this step if UE4SS already works. Keep `Mods\shared\UEHelpers` installed.
3. Extract the [BoardingPass ZIP](https://github.com/Legendary747/APBU-BoardingPass/archive/refs/heads/feature/cargo-route-restore.zip). Open the outer folder and copy only **BoardingPass** into `ue4ss\Mods`. The loader is a separate download.
4. Edit `ue4ss\Mods\mods.txt`. Add `BoardingPass : 1` on its own line at the top, or enable the existing entry. Keep the other entries intact.
5. Launch through Steam. Look for **航班存档** in the top-right corner of the main menu. If missing, check for an extra folder level against the [directory tree](#安装) above. Look for `[BoardingPass]` in `ue4ss\UE4SS.log`.

### Save and resume

- **Save** — Start **单人机长** (solo captain). At the gate, press **F8**, select slot 01–04 and click **保存进度** (save). Manual overwrites require confirmation.
- **Resume** — Open **航班存档** (saves) on the main menu, choose a slot and click **选为继续存档** (set to continue). Start **单人机长** within **10 minutes**. Progress loads when the gate is ready. Reopen the same slot to cancel.
- **Load in game** — Before choosing a flight, press **F8**, select a slot and confirm **读取存档** (load). Load **读档前备份** to recover the state immediately before the last load.

| Control | Action |
| --- | --- |
| F8 | Toggle the save menu |
| F5 | Immediately overwrite the single quicksave |
| F9 | Prompt to quickload at the gate, or select the quicksave on the main menu |
| ↑ / ↓ · Enter | Navigate slots · Select load or confirm |
| Autosave | Enabled by default. Saves once per eligible day starting on Day 2 and skips the day just restored. Toggle in the menu. |

**Update or disable** — Close the game and back up `ue4ss\Mods\BoardingPass\Saves`. Replace only `Scripts` when updating. Set `BoardingPass : 0` in `mods.txt` to disable the mod. If a game update causes startup issues, temporarily disable the entire loader with the Steam launch option `--disable-ue4ss`.

[MIT](LICENSE) · 非官方社区 Mod / Unofficial community mod
