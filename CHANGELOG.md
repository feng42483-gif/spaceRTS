# 变更记录

## 2026-12-19 · Stage 06.5 — Multi-Agent Development Infrastructure · 未发布

- 更新 Codex 与 Gemini 的共享规则，增加[代码地图](docs/ARCHITECTURE.md)、[项目状态](docs/PROJECT_STATE.md)、[路线](docs/ROADMAP.md)、[任务与交接](docs/TASKS.md)、[回归清单](docs/TEST_PLAN.md)及[工作树协作与恢复说明](docs/COLLABORATION.md)。
- 增加 Gemini 网页版只读交接方式。Antigravity 首次审查受阻，尚未取得 Gemini 报告。
- [问题表](docs/KNOWN_ISSUES.md)保留拥堵抽搐供首轮优化。游戏、场景、测试与项目设置未变。实际验收范围见[交接记录](docs/HANDOFF.md)。

## 2026-12-18 · 未发布

### 目录整理

- 共享系统归入 game，三个舰队沙盒归入 sandboxes，早期单舰演示归入 archive。保留所有场景、脚本、UID 和 F5 入口。
- 教学与实测文档集中在 docs，性能基准移至 tests/benchmarks。同步更新场景依赖、回归测试和文档链接。
- 大舰队遇到前方占位时的抽动留待第一轮优化处理。

### Stage 06 — Ship Steering & Local Avoidance

- 为 3D 舰船加入加减速、到达、分离、相对速度预测避让与受阻等待。普通舰队和战斗共用场景网格，持续保留长期阵位。坚守与 STOP 有独立的运动限制。
- 增加战斗接近缓冲、射程可达性判断与追击位移约束。增加 [转向沙盒](sandboxes/steering/ship_steering.tscn) 的 16 组场景、运动遥测、方向箭头与网格开关。
- 最终无窗口 187 项、窗口 154 项通过，完成 10–500 舰的调试开关对照。密集混战仍可短时穿入，待真人手感验收。见 [设计与调参](docs/STEERING.md) 和 [实测记录](docs/STEERING_RESULTS.md)。

### 早期阶段

- 新增 [Fleet Combat Sandbox](sandboxes/combat/fleet_combat.tscn)，复用 XZ 舰船、选择和阵位指令。支持 1、5、20、50 艘每方，独立感知、四状态 AI、三种行为模式、战斗及调试显示。保留原场景入口。
- 新增舰种 Resource、空间网格、52 项战斗回归与两档百舰性能采样。四个场景启动通过，无窗口共 122 项通过，原舰队与战斗窗口回归通过。详见 [COMBAT.md](docs/COMBAT.md)。

- 从同项目的本地 XZ 原型提交 `384f325` 引入 3D 场景、模型、摄像机、转向逻辑和回归测试。保留 F5 的 2D 入口和 3D 单舰的 WASD 操作。
- 新增 `sandboxes/fleet/fleet.tscn`，支持敌我识别、单选、框选、Shift 增减、MOVE 和 STOP、按位置排序分配网格阵位，以及选中环、指令中心、阵位和统计显示。舰队场景用方向键平移，S 停船。
- 新增舰队回归与窗口性能测试。Godot 4.8 导入和三个场景启动通过，自动化共 70 项通过。已检查游戏截图，真人交互和 Inspector 保存未验证。参阅 [FLEET.md](docs/FLEET.md)。

## 2026-12-17 · 未发布

- 在 AGENTS.md 中记录开发任务完成后的检查、测试、提交和推送流程，补充本地缓存、临时文件与凭据的忽略规则。

- 将 MovementSandbox 设为启动场景，加入单舰右键移动、途中改令、S 停止、目标标记与位置状态显示。
- 支持在 Inspector 设置 Speed。新增无窗口移动测试与学习记录。
