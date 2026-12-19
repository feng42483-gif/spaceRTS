# 第二课 · 从右键到每艘船的目标

> **Stage 06 更新**　原有选择与槽位排序沿用，最小间距由接令舰中最大的有效半径决定。3D 舰船已加入加减速和局部避让，被占用的阵位会等待。下文保留早期实现与性能记录，当前运动算法见 [STEERING.md](STEERING.md)。

## 先跑起来

打开 `sandboxes/fleet/fleet.tscn` 按 F6。框选两艘左右相邻的船，右键空地，观察金圈两边的青色十字。途中按 S 会同时停止平移和转向。选中列表只决定**下一次**指令的接收者，取消选择不会撤销上一条命令。

当前开发分支起初只有 2D 沙盒。本次从同项目另一份本地检出 `feature/xz-prototype` 的 `384f325` 引入 3D 源码和测试。原型已实现锁定 Y、独立转向和正交相机。原先 S 用来后移，舰队场景单独启用方向键。原型没有多选和避障，短航程可能先到站再转完，这一运动特性沿用至今。

## 文件与职责

| 文件 | 可以在这里找到什么 |
| --- | --- |
| [sandboxes/fleet/fleet.tscn](../sandboxes/fleet/fleet.tscn) 和 [fleet.gd](../sandboxes/fleet/fleet.gd) | 相机、Ships 容器、界面、生成舰船、处理输入、选择手势和下令入口 |
| [selection.gd](../game/fleet/selection.gd) | 玩家舰的单选、框选、Shift 增减、剔除视野外和相机后方单位 |
| [formation.gd](../game/fleet/formation.gd) | 指令接收者的阵营与有效性检查、去重、分配目标、向每艘船发送命令 |
| [overlay.gd](../sandboxes/fleet/overlay.gd) | 在屏幕上画选框、选中环、中心与阵位，更新统计。只读取运动状态 |
| [game/ships/ship_3d.tscn](../game/ships/ship_3d.tscn) 和 [ship_3d.gd](../game/ships/ship_3d.gd) | Model 子树保存模型，根节点存各自的阵营、目标、位置、朝向和移动状态。两个 3D 场景共享这一种船 |
| [camera_rig.gd](../game/world/camera_rig.gd) 和 [backdrop.gd](../game/world/backdrop.gd) | 正交镜头、射线求交、跟随镜头的网格与星空 |
| [sandbox.tscn](../archive/single_3d/sandbox.tscn) 和 [sandbox.gd](../archive/single_3d/sandbox.gd) | 3D 单舰原型、单目标金圈、空格停船和坐标读数 |
| [test_xz.gd](../tests/test_xz.gd)、[test_fleet.gd](../tests/test_fleet.gd)、[benchmark_fleet.gd](../tests/benchmarks/benchmark_fleet.gd) | 单舰回归、舰队输入与到达、四档实际渲染采样 |

每个新增的 GDScript 都有一个 Godot 管理的同名 `.gd.uid`。另更新 README 与 CHANGELOG。原有 2D 代码、测试、项目渲染配置和美术资源保持不变。

## 输入如何走到舰船

1. `_input` 在 UI 之前收到事件，负责在松键时收起选框，即便 UI 后续消费该事件。玩家操作从 `_unhandled_input` 进入。面板会拦截点击，纯绘制层忽略鼠标，中键平移会取消正在进行的左键手势。
2. 左键按下时记录视口位置和 Shift 状态。松开时，若曾跨过阈值则使用正向化的矩形，否则在点击半径内找距离最近的玩家舰。普通选择覆盖原列表，Shift 点击切换成员，Shift 框选取并集。Ships 发出 `child_exiting_tree` 时立即清除单位、选中和目标记录。
3. 右键调用 `command_move`。先把鼠标像素变成飞行平面上的点，再调用 `Formation.issue(selected, Ship.Team.PLAYER, Ship.Order.MOVE, center, spacing)`。S 发送 STOP，跳过排阵。调度层再次过滤阵营和待删除对象，避免错误列表控制敌方。未来 AI 可以传入自己的阵营和单位数组，无需模拟键鼠。
4. 每艘船的 `execute` 调用 `move_to` 或 `stop`。新目标直接覆盖旧目标。每个物理步最多前进 `speed * delta`，运动层在最后一步截断距离。模型舰首朝局部 −Z，`atan2(-dx, -dz)` 求目标偏航角，`rotate_toward` 限制每步转角。3D 速度单位为世界单位/秒，2D 仍用像素/秒。

### 为什么换镜头以后还能选中

三维到二维时，先排除相机后方和视锥外的舰船，再用当前相机的 `unproject_position(global_position)` 得到视口像素，和鼠标事件的 `position` 处于同一坐标系。矩形只判断舰船中心。单选用正交相机的视口高度除以 Size 得到每世界单位对应的像素数，拾取下限为 7 像素。

反向换算时，一个像素只能确定一条射线。相机提供起点 O 和方向 D，飞行平面规定高度 h。代入 `O + tD` 得到 `t = (h - O.y) / D.y`。代码交给 `Plane.intersects_ray` 处理平行或无交点的情况。默认全舰高度相同，取首艘选中舰的高度求交，每艘船执行时再锁定自身的 Y。

### 目标为什么不重合

N 艘舰取 `ceil(sqrt(N))` 列，每行等间隔，末行按实际长度居中。再减去所有槽位的平均 Z 偏移，使整个阵型的重心落在点击处。例如 5 艘按 3+2 排布，间距 d，第一行位于中心前方 0.4d，第二行位于后方 0.6d。两艘的默认目标分别在中心左右 2.8 个世界单位。

先按当前位置 Z 排序分行，再按每行的 X 排序。把第 i 艘分给第 i 个独立槽位，逆序点选也能保持左右关系。每次下令的排序时间为 O(N log N)，额外空间为 O(N)。它不能保证最短路径或全程无交叉。不同批次下令、未选中的舰船和静止敌舰不参与本次槽位分配。

## 在 Inspector 中调整

| 位置 | 参数 |
| --- | --- |
| Fleet | Player Count、Enemy Count、Spacing（默认 5.6）、Drag Threshold（6 视口像素）、Pick Radius（2.1 世界单位）、Ship Scene、Enemy Material |
| CameraRig | Tilt、Pan Speed、Yaw Speed、Min Size、Max Size、Zoom Step。舰队保留 Arrow Pan 开启，避免 S 冲突 |
| CameraRig / Camera3D | Size，默认 40。越小看得越近，保持正交和纵向视域 |
| game/ships/ship_3d.tscn 根节点 | Speed（8）、Turn Degrees（220 度/秒）、Flight Height（0）。生成时指定 Team |
| HUD / Tools | Targets、Slots 的 Button Pressed 控制初始开关 |

只改变初始数量时，调整 Player Count 并重启即可。运行时可在 Fleet 的 `_ready()` 末尾添加以下代码。这个入口会实例化场景、设置阵营和外观、加入 Ships 并登记单位。

```gdscript
var scout := spawn_ship(Ship.Team.PLAYER, Vector3(20, 0, 4))
scout.execute(Ship.Order.MOVE, Vector3(20, 0, -4))
```

自定义模型时保留 Model/Hull 路径供敌方上色，舰首对准 −Z。替换更大的船后同步增加 Spacing 与 Pick Radius。间距过小会导致模型相交。舰数较多时需平移或缩小视图。

## 2026-12-18 实测

Godot 4.8.stable.official.6b1d9928d，Windows，D3D12 Forward+，RTX 4070 Laptop GPU，1152×648，关闭垂直同步。每档只生成指定数量的玩家舰，无敌舰，全选、持续移动、开启两种标记。相机 Size 60，每档预热 1 秒，采集约 3 秒，每秒改令。FPS 取实际帧数除以墙钟时间。P95 表示约 95% 的帧间隔不高于该值。绘制调用取采样结束时的一帧。

| 舰数 | 平均 FPS | P95 帧间隔 | 绘制调用 | 3 次下令平均耗时 |
| ---: | ---: | ---: | ---: | ---: |
| 1 | 2184.5 | 0.57 ms | 20 | 31.3 µs |
| 10 | 1344.6 | 0.81 ms | 47 | 58.3 µs |
| 20 | 892.9 | 1.38 ms | 77 | 85.3 µs |
| 100 | 263.0 | 4.20 ms | 317 | 332.3 µs |

这是一轮短时数据。绘制调用随舰数增长明显，模型含多个网格，选中环和十字也逐帧绘制。尚未单独测出 CPU 与 GPU 各自占比。下一次性能分析可在相同镜头下分别关闭 HUD 和模型做对照，并用分析器测物理和绘制耗时。不要用这些数字推断加入战斗后的帧率。

- 导入和三个场景各启动 10 帧均退出 0，最终复测无脚本错误。2D 自动化 9/9，3D 单舰 24/24，舰队 37/37，舰队在无窗口和正常渲染窗口都通过。四档舰数还分别验证了锁高、到达和终点互异。
- 用渲染窗口模拟右键，从 (576, 324) 到 (936, 324)，240 与 120 像素/秒分别约 1.52 和 3.02 秒。查看了 2D 航行、舰队初始、移动和框选截图。
- 真人键鼠操作、Inspector 保存和多种实体屏幕比例未验证。复测命令和操作步骤见 [README](../README.md)。

## 下一阶段

以下是原舰队阶段的规划。共享配置与自主战斗已在[独立战斗沙盒](COMBAT.md)实现，动态避让已在 Stage 06 接入。[Stage 07](TACTICS.md) 中 MOVE 与 ATTACK_MOVE 共用槽位分配，STOP 和 ATTACK 在接收者过滤后直接分发。原舰队沙盒仅提供 MOVE 与 STOP。

1. 动态避让先分出“朝阵位的期望速度”和“修正后的实际速度”。用 XZ 空间网格查询邻舰，限制最大速度并保持 Y 不变。加入对穿、拥挤到达和 STOP 优先级测试。
2. 用 Resource 保存同型号共享的速度、半径、最大生命值。每艘船保存当前生命值和冷却时间，避免一次受伤同时改变所有实例。用半径推导最低阵位间距。
3. 战斗先扩展一条带目标引用的指令。在执行前检查目标阵营、有效性、距离和冷却。目标移除时清理引用，保留同一个玩家与 AI 调度入口。

**动手练习**　把间距改成 8，选两艘船，右键点击世界原点。先预测两个目标的 X，再观察远程场景树中的位置。旋转镜头后重复，检查世界坐标与屏幕左右的区别。
