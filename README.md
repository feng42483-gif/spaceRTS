# spaceRTS · Godot 4.8

## 从哪里开始

Stage 07 已由项目所有者人工验收通过（2026-12-19）。Stage 08 尚未开始实现，下一步开发恒星基地、领土占领和基础经济，参见[开发路线图与 Stage 08 验收清单](docs/ROADMAP.md)。此阶段验收通过不等于稳定发行。

用 Godot 4.8 打开 [战术沙盒](sandboxes/tactics/fleet_tactics.tscn)，按 F6。第 01 组已选中一艘蓝舰，右键红舰开始指定攻击。F5 仍进入 2D 单舰沙盒。

| 目录 | 内容 |
| --- | --- |
| game/ships | 舰体模型、移动执行、战斗 AI、舰种参数和护卫舰资源 |
| game/combat | 可攻击目标、目标生命周期、感知与追击边界 |
| game/movement | 转向、分离、局部避让、空间网格 |
| game/fleet | 舰队选择与阵位分配 |
| game/world | 正交相机、背景和星空 |
| sandboxes | 舰队、战斗、转向和战术场景。战术与转向分别继承战斗，战斗继承舰队 |
| archive | 早期 2D、3D 单舰演示，保留用于回归和学习。3D 演示使用当前的共享船体 |
| tests | 功能回归脚本，性能基准放在 tests/benchmarks |
| docs | 各阶段教学、调参与实测记录 |

**舰队移动与交战待优化**　等游戏框架和核心玩法逻辑搭好后，再统一评估以下四项问题。详见[技术债与复测方法](docs/TACTICS_RESULTS.md#舰队移动与交战技术债)。

- **Stage 06**　前方空间被占时，密集舰队的后排舰可能反复转向或抽动。
- **Stage 07**　多舰攻击移动时，接敌舰会暂停向目的地推进，打完当前目标后才继续前往原阵位。
- **Stage 07**　多舰集火摧毁指定目标后，参战舰可能停在原地挨打，不再主动寻找下一个敌人。
- **Stage 07**　友舰遭到攻击时，若攻击者在其他舰船的感知范围外，这些舰船不会主动支援。

## 运行场景

| 场景 | 操作 |
| --- | --- |
| [战术沙盒](sandboxes/tactics/fleet_tactics.tscn) | F6，按 [ 和 ] 换 12 组用例，R 重放，空格暂停，D 详情，G 网格 |
| [Ship Steering Sandbox](sandboxes/steering/ship_steering.tscn) | F6，默认迎面对驶。按 [ 和 ] 换 16 组场景，R 重放，空格暂停，D 详情，G 网格 |
| [舰队战斗沙盒](sandboxes/combat/fleet_combat.tscn) | F6，默认 5 对 5 自主交战。空格暂停，数字 1–4 切换规模，R 重开 |
| [舰队沙盒](sandboxes/fleet/fleet.tscn) | 双击场景后按 F6，默认 20 艘玩家舰和 5 艘红色敌舰 |
| [3D 单舰原型](archive/single_3d/sandbox.tscn) | F6，WASD 平移，Q/E 旋转，中键拖动，滚轮缩放，右键移动，空格停止 |
| [原 2D 单舰](archive/single_2d/movement_sandbox.tscn) | F5 仍启动此场景，右键移动，S 停止 |

## Stage 07 · 舰队战术指令

战术、战斗与转向场景共用下列输入。项目没有自定义 Input Map，战斗脚本已将 A 绑定为主动模式，故攻击移动使用 **X 后左键**。原舰队场景仍只支持 MOVE、STOP。

| 操作 | 预期 |
| --- | --- |
| 左键点选、拖框、Shift 增减 | 只选蓝舰。右键空地按阵位 MOVE，交战中改令优先撤离到站 |
| 右键敌方舰或红色方块 | ATTACK 锁定该对象，红色分段环标记。进入射程停船，目标失效时解除任务 |
| X 后左键点位置 | ATTACK_MOVE 前进、接敌、恢复原阵位。绿色圆和箭头表示阵位与方向，远景只画首舰箭头。Esc 或再按 X 取消瞄准 |
| S | 停船、停转、停火，扫描不会自行解除。新有效指令或明确切换模式解除 |
| P / A / H | 被动、主动、坚守。显式攻击任务临时允许接敌，结束后沿用所选模式 |
| D / G / T / F | 详情和调试绘图、网格、命令标记、阵位十字。空格暂停时仍可选舰和改令 |

按 [战术系统与 12 组人工验收指南](docs/TACTICS.md) 检查锁定、追击边界、攻击移动、静态靶标与快速改令。详见[自动化结果与已知问题](docs/TACTICS_RESULTS.md)。

## Stage 06 · 转向与局部避让

先看 [STEERING.md](docs/STEERING.md) 的图例、运动链路与 Inspector 调参，再查 [STEERING_RESULTS.md](docs/STEERING_RESULTS.md) 的实测、限制和复现方法。F5 仍启动原 2D 场景。

1. 打开转向沙盒，按 F6。第 03、04、05 组观察侧移、回正、精确停靠。按空格暂停，切换 G 和 D，对照左侧 XZ 数值。第 08 组检查百舰展开与到站。
2. 第 10 组查看五舰能否分别进入射程。第 11–13 组自动在避让时下发停止、改令或销毁障碍。第 14–16 组分别观察坚守、同点解叠、密集出发。
3. 在原舰队沙盒中试着右键指定静止舰的中心。目标被占用时保留命令并等待，改令到空处或移开阻挡舰后应能抵达。对两艘都收到 STOP 的重叠舰，需先解除其中一方的停止。
4. 在战斗沙盒按 D 启闭 AI 与运动详情，G 显示查询网格。范围圈、速度与避让箭头只针对首艘选中舰。逻辑圆近似舰体，密集交战仍可能有短时相交。

## 舰队战斗操作和人工复测

1. 运行 `sandboxes/combat/fleet_combat.tscn`，按 1、2、3、4 分别开 1、5、20、50 艘每方的对局。观察接敌、间歇光束、血条和双方存活数。小规模战斗结束后按 R 重开。
2. 空格暂停，点选或框选蓝舰。左侧显示首艘选中舰的任务、状态和目标等数据，青色大圈是感知范围，金圈是射程。D 切换详情和范围图。暂停期间可改令和移动镜头，再按空格继续。
3. 选中舰按 P 禁止主动交战，A 主动接敌，H 坚守。右键可给坚守舰指定新位置。交战时按 S，确认停船、停转、停火，附近敌舰仍能攻击它。再次下达移动或模式命令才解除停止。
4. 交战时右键远处，确认优先抵达新阵位。要复测途中遭遇，可将场景根节点 Front Gap 调到 36、Enemy Mode 设为 PASSIVE，按 1 后给蓝舰下达经过敌舰的移动。确认交战时保留青色阵位十字，消灭敌舰后继续航行。

详见[自主战斗设计、调参与测试数据](docs/COMBAT.md)。下方原舰队沙盒保持无战斗模式。

## 舰队操作和人工复测

1. 依次点选浅蓝舰，确认每次仅有一个青色选中环。反向拖框覆盖双方，应只选中玩家舰。左上角显示选中数、总数和 FPS。
2. 按 Shift 点击可追加或移除单舰，Shift 框选只追加。普通点击空白处清空选择。拖动不足 6 个视口像素视为点击。
3. 选中部分舰船，右键空地，途中再次右键改令。金圈表示指令中心，青色十字表示各舰阵位。按 T、F 或点击右上角按钮分别切换标记，检查点击 HUD 不会下令。抵达后标记消失，未选舰与敌舰保持原位。
4. 途中按 S 停船，确认相机不后移。方向键或中键拖动平移，Q/E 旋转，滚轮缩放。变换镜头后重复点选、框选和改令。在面板上松开左键应取消本次框选。
5. 在运行时的远程场景树查看 Ships，移除一艘被选中的船，检查选中数和总数同步减少。检查不同窗口比例、连续操作手感和 Inspector 修改后保存重启的结果。

详见[舰队教学、参数和实测数据](docs/FLEET.md)。

## 2D 单舰沙盒

用 Godot 4.8 打开 project.godot，按 F5。也可以打开 archive/single_2d/movement_sandbox.tscn 后按 F6。选中场景树中的 Ship，在 Inspector 修改 Speed（像素/秒），保存并重新运行。初始值为 240。

### 2D 手动验收

1. 右键远处，确认青色三角形尖端指向金色圆环。左上角 SHIP 连续更新，TARGET 保持不变，STATE 为 MOVING。
2. 途中右键另一侧，确认圆环移到新目标，星舰立即改向。
3. 等待抵达，确认没有来回抖动，STATE 变为 IDLE，圆环消失，TARGET 显示 --。
4. 在默认窗口右键星舰中心，确认停在原处。读数四舍五入到整数，精确重合由自动测试覆盖。
5. 再右键远处，途中按 S，确认停在按键位置。再次右键应恢复移动。
6. 从初始位置 (576, 324) 右键 (936, 324) 附近。Speed 为 240 时约 1.5 秒到达，改为 120 后约 3 秒。

## 命令行复测

在项目目录执行以下 PowerShell 命令。若安装位置变化，请替换第一行。

```powershell
$godot = "$HOME\Downloads\Godot_v4.8-stable_win64.exe\Godot_v4.8-stable_win64_console.exe"
& $godot --headless --path . --import
& $godot --headless --path . --quit-after 10
& $godot --headless --path . --quit-after 10 res://archive/single_3d/sandbox.tscn
& $godot --headless --path . --quit-after 10 res://sandboxes/fleet/fleet.tscn
& $godot --headless --path . --quit-after 10 res://sandboxes/combat/fleet_combat.tscn
& $godot --headless --path . --quit-after 10 res://sandboxes/steering/ship_steering.tscn
& $godot --headless --path . --quit-after 10 res://sandboxes/tactics/fleet_tactics.tscn
& $godot --headless --path . --script tests/test_movement.gd
& $godot --headless --path . --script tests/test_xz.gd
& $godot --headless --path . --script tests/test_fleet.gd
& $godot --headless --path . --fixed-fps 60 --script tests/test_combat.gd

& $godot --headless --path . --fixed-fps 60 --script tests/test_steering.gd
& $godot --headless --path . --fixed-fps 60 --script tests/test_tactics.gd

# 在渲染窗口复测输入和性能。基准测试不能加 --headless。
& $godot --path . --resolution 1152x648 --max-fps 120 --script tests/test_fleet.gd
& $godot --path . --resolution 1152x648 --disable-vsync --script tests/benchmarks/benchmark_fleet.gd
& $godot --path . --resolution 1152x648 --fixed-fps 60 --script tests/test_combat.gd
& $godot --path . --resolution 1152x648 --disable-vsync --script tests/benchmarks/benchmark_combat.gd
& $godot --path . --resolution 1152x648 --disable-vsync --script tests/benchmarks/benchmark_combat.gd -- --reinforced
& $godot --path . --resolution 1152x648 --fixed-fps 60 --script tests/test_steering.gd
& $godot --path . --resolution 1152x648 --fixed-fps 60 --script tests/test_tactics.gd
& $godot --path . --resolution 1152x648 --disable-vsync --script tests/benchmarks/benchmark_tactics.gd -- --capture
# 省略 -- --stress 时只跑 10 至 200 艘。不要给基准加 --fixed-fps。
& $godot --path . --resolution 1152x648 --disable-vsync --script tests/benchmarks/benchmark_steering.gd -- --stress
```

测试脚本通过视口发送模拟按键和点击，等待实际物理帧并检查状态。确认输出 Failures: 0、退出码为 0 且无脚本错误。画面、键鼠手感和 Inspector 保存需另做手动验收。

参阅 [学习记录](docs/LEARNING.md) 和 [变更记录](CHANGELOG.md)。
