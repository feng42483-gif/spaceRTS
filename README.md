# spaceRTS · Godot 4.8

## 运行场景

| 场景 | 操作 |
| --- | --- |
| [舰队战斗沙盒](combat/fleet_combat.tscn) | F6，默认 5 对 5 自主交战。空格暂停，数字 1–4 切换规模，R 重开 |
| [舰队沙盒](fleet/fleet.tscn) | 双击场景后按 F6，默认 20 艘玩家舰和 5 艘红色敌舰 |
| [3D 单舰原型](prototype/sandbox.tscn) | F6，WASD 平移，Q/E 旋转，中键拖动，滚轮缩放，右键移动，空格停止 |
| [原 2D 单舰](movement_sandbox.tscn) | F5 仍启动此场景，右键移动，S 停止 |

## 舰队战斗操作和人工复测

1. 运行 `combat/fleet_combat.tscn`，按 1、2、3、4 分别开 1、5、20、50 艘每方的对局。观察接敌、间歇光束、血条和双方存活数。小规模战斗结束后按 R 重开。
2. 空格暂停，点选或框选蓝舰。左侧显示首艘选中舰的任务、状态和目标等数据，青色大圈是感知范围，金圈是射程。D 切换详情和双圈。暂停期间可改令和移动镜头，再按空格继续。
3. 选中舰按 P 禁止主动交战，A 主动接敌，H 坚守。右键可给坚守舰指定新位置。交战时按 S，确认停船、停转、停火，附近敌舰仍能攻击它。再次下达移动或模式命令才解除停止。
4. 交战时右键远处，确认优先抵达新阵位。要复测途中遭遇，可将场景根节点 Front Gap 调到 36、Enemy Mode 设为 PASSIVE，按 1 后给蓝舰下达经过敌舰的移动。确认交战时保留青色阵位十字，消灭敌舰后继续航行。

详见[自主战斗设计、调参与测试数据](COMBAT.md)。下方原舰队沙盒保持无战斗模式。

## 舰队操作和人工复测

1. 依次点选浅蓝舰，确认每次仅有一个青色选中环。反向拖框覆盖双方，应只选中玩家舰。左上角显示选中数、总数和 FPS。
2. 按 Shift 点击可追加或移除单舰，Shift 框选只追加。普通点击空白处清空选择。拖动不足 6 个视口像素视为点击。
3. 选中部分舰船，右键空地，途中再次右键改令。金圈表示指令中心，青色十字表示各舰阵位。按 T、F 或点击右上角按钮分别切换标记，检查点击 HUD 不会下令。抵达后标记消失，未选舰与敌舰保持原位。
4. 途中按 S 停船，确认相机不后移。方向键或中键拖动平移，Q/E 旋转，滚轮缩放。变换镜头后重复点选、框选和改令。在面板上松开左键应取消本次框选。
5. 在运行时的远程场景树查看 Ships，移除一艘被选中的船，检查选中数和总数同步减少。检查不同窗口比例、连续操作手感和 Inspector 修改后保存重启的结果。

详见[舰队教学、参数和实测数据](FLEET.md)。

## 2D 单舰沙盒

用 Godot 4.8 打开 project.godot，按 F5。也可以打开 movement_sandbox.tscn 后按 F6。选中场景树中的 Ship，在 Inspector 修改 Speed（像素/秒），保存并重新运行。初始值为 240。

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
& $godot --headless --path . --quit-after 10 res://prototype/sandbox.tscn
& $godot --headless --path . --quit-after 10 res://fleet/fleet.tscn
& $godot --headless --path . --quit-after 10 res://combat/fleet_combat.tscn
& $godot --headless --path . --script tests/test_movement.gd
& $godot --headless --path . --script tests/test_xz.gd
& $godot --headless --path . --script tests/test_fleet.gd
& $godot --headless --path . --fixed-fps 60 --script tests/test_combat.gd

# 在渲染窗口复测输入和性能。基准测试不能加 --headless。
& $godot --path . --resolution 1152x648 --max-fps 120 --script tests/test_fleet.gd
& $godot --path . --resolution 1152x648 --disable-vsync --script tests/benchmark_fleet.gd
& $godot --path . --resolution 1152x648 --fixed-fps 60 --script tests/test_combat.gd
& $godot --path . --resolution 1152x648 --disable-vsync --script tests/benchmark_combat.gd
& $godot --path . --resolution 1152x648 --disable-vsync --script tests/benchmark_combat.gd -- --reinforced
```

测试脚本通过视口发送模拟按键和点击，等待实际物理帧并检查状态。确认输出 Failures: 0、退出码为 0 且无脚本错误。画面、键鼠手感和 Inspector 保存需另做手动验收。

参阅 [学习记录](LEARNING.md) 和 [变更记录](CHANGELOG.md)。
