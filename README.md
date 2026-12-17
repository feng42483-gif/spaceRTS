# spaceRTS · MovementSandbox

用 Godot 4.8 打开 project.godot，按 F5。也可以打开 movement_sandbox.tscn 后按 F6。选中场景树中的 Ship，在 Inspector 修改 Speed（像素/秒），保存并重新运行。初始值为 240。

## 手动验收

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
& $godot --headless --path . --script tests/test_movement.gd
```

测试脚本通过视口发送模拟按键和点击，等待实际物理帧并检查状态。确认输出 Failures: 0、退出码为 0 且无脚本错误。画面、键鼠手感和 Inspector 保存需另做手动验收。

参阅 [学习记录](LEARNING.md) 和 [变更记录](CHANGELOG.md)。
