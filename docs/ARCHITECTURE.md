# Stage 06 代码地图

路径相对项目根。场景入口与键位见 [README](../README.md)。下表描述运行时依赖。

| 层 | 接口与依赖 |
| --- | --- |
| 2D 单舰 | `archive/single_2d/movement_sandbox.gd` 将鼠标转换到全局坐标，调用 `ship.gd` 的 `move_to(Vector2)` / `stop()`。F5 入口独立，单位为像素/秒。见 [移动](LEARNING.md)。 |
| 3D 场景 | `sandboxes/steering/ship_steering.gd` 继承 `combat/fleet_combat.gd`，后者继承 `fleet/fleet.gd`。基础场景维护单位表、选择、网格及生成和离树清理。战斗层接入 AI 与光束，转向层覆盖生成逻辑，提供 16 组场景。 |
| 输入与编队 | `game/world/camera_rig.gd` 投影到飞行平面，`game/fleet/selection.gd` 处理点选和框选。控件与输入留在场景层。`Formation.issue` 过滤阵营、去重、分配阵位，调用 `execute(MOVE, point)` 或 `execute(STOP)`。见 [舰队](FLEET.md)。 |
| 战斗 | `game/ships/combat_ship.gd` 继承 `ship_3d.gd`。用 `join_battle` 错峰扫描，`_choose_target` 选敌，`_engage` 追击和开火。状态为 IDLE、MOVING、ENGAGING、DESTROYED。PASSIVE、AGGRESSIVE、HOLD_POSITION 是行为模式。STOP 锁独立于状态。见 [战斗](COMBAT.md)。 |
| 运动 | `ship_3d.gd` 在物理步查询 `game/movement/spatial_grid.gd`，调用每舰的 `steering.gd` 实例的 `solve`，约束位置、锁定 Y、更新网格和朝向。单位为世界单位/秒。`archive/single_3d` 也依赖当前船体。见 [转向](STEERING.md)。 |

## 联调时要一起检查的边界

- 战斗舰 `order/goal` 保存长期任务，`destination` 供短期导航。失去目标由 `_resume` 恢复任务。改令、停船和死亡均影响选敌及运动。
- `ship_stats.gd` 定义共享资源，`frigate.tres` 提供配置。生命、冷却、目标、速度与避让记忆属于实例。战斗 HUD 接收 `fired` 信号并读取遥测。
- 网格与转向脚本都引用船体类型，船体也预加载二者。感知与运动共用一张网格，各自过滤。位置按舰依次提交，后更新的舰可能读到本步已移动的邻舰。修改任一接口须覆盖普通舰、战斗舰和 3D 原型。
