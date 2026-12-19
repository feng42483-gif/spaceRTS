# Stage 07 · 验收记录 · 2026-12-19

## 起点与范围

本地 codex/develop 和 GitHub 上游均为 `d18ff19`，工作区、索引和未跟踪文件起初为空。它是 Stage 06 可运行基线，未认定为稳定发行。独立分支 `codex/stage-07-tactical-orders` 从该提交创建。保留 main、Stage 06、其他工作树、archive 与 F5 入口。没有引入独立运动系统。架构图、命令模式、状态机和操作步骤见 [TACTICS.md](TACTICS.md)。

## 验证环境与结果

Godot 4.8.stable.official.6b1d9928d，Windows，Jolt，物理 60 Hz。最初受限环境无法写默认编辑器缓存，改用允许访问本机 Godot 目录的进程后重新导入成功。原项目五套无窗口基线合计 187 项通过。首轮新增战术测试的断言虽通过，日志暴露静态靶标离树时误删舰船类型数组的错误。修正舰队离树过滤并补充测试后，最终导入、启动和回归日志均无脚本解析错误、运行时错误或无效引用。

按 [README](../README.md) 复测。默认 2D、XZ 单舰、普通舰队、战斗、转向、战术各无窗口启动 10 帧，均退出 0。所有下列已执行的测试退出码均为 0。窗口测试也是脚本模拟输入。

| 套件 | 无窗口 | 渲染窗口 | 核心覆盖 |
| --- | ---: | ---: | --- |
| test_movement | 9/9 | 未执行 | 零距离、改令、速度、末步、停止 |
| test_xz | 24/24 | 未执行 | 锁高、转向、投影与相机 |
| test_fleet | 38/38 | 38/38 | 选择、HUD 拦截、阵位、阻塞、百舰抵达 |
| test_combat | 52/52 | 52/52 | 行为模式、感知、伤害、追击、撤离与恢复 |
| test_steering | 64/64 | 64/64 | 原 16 组场景、避让、解叠、射程和调试开关 |
| test_tactics | 64/64 | 64/64 | 12 组战术用例、失效与离树、锚点、同帧 128 次改令、非舰目标和群战 |
| 合计 | **251/251** | **218/218** | 窗口重复验证部分套件 |

战术场景使用固定 60 FPS 运行 600 个物理步。第 09 组蓝红各 20 艘，分别开火 119、118 次，剩余 24 艘。第 10 组蓝红各 50 艘，分别开火 190、157 次，剩余 73 艘。两种运行方式结果一致。开局检查每艘蓝舰阵位唯一，结束检查存活对象、锁定合法性、位置与速度。该短测不判断双方胜负或平衡性。

## 性能与拥堵

AMD Ryzen 9 7945HX、NVIDIA GeForce RTX 4070 Laptop GPU、D3D12 Forward+、1152×648、关闭垂直同步，无固定帧率。[战术基准](../tests/benchmarks/benchmark_tactics.gd) 运行第 09、10 组，蓝舰全选并攻击移动，红舰主动，详情、命令标记与阵位打开，网格关闭。每组预热 1 秒，按墙钟采样约 3 秒。FPS 用帧间隔数除以实际秒数，P95 取升序排列的第 95 百分位。截图在计时区间外保存。

| 初始规模 | 采样末舰数 | 采样期开火数 | 帧间隔数 | 平均 FPS | P95 毫秒 |
| --- | ---: | ---: | ---: | ---: | ---: |
| 20 对 20 | 40 | 54 | 1266 | 421.7 | 3.325 |
| 50 对 50 | 100 | 83 | 532 | 177.1 | 8.078 |

原有窗口基准也按 README 复测。普通舰队百舰全选持续改令实测 238.7 FPS，P95 5.59 毫秒。战斗百舰单选普通与强化生命值分别为 948.0 和 953.4 FPS，P95 为 2.81 和 2.76 毫秒。场景、选中数、标记量和任务各异，不能据此分离战术 AI 的额外成本。

[转向基准](../tests/benchmarks/benchmark_steering.gd) 含 10、20、50、100、200、500 艘，详情开关各跑 420 步，全部到站。100 舰关 / 开详情的 P95 为 1.294 / 1.562 毫秒，500 舰为 17.584 / 16.845 毫秒。500 舰是被动平移压力测试，不能外推为 500 舰混战能力。各档一次短测，系统负载会影响数字。

| 转向回归观察项 | 开发前 d18ff19 | Stage 07 |
| --- | ---: | ---: |
| 09 组 20 对 20 最近中心距 | 3.341 | 3.341 |
| 09 组同一对舰最长连续重叠 | 41 步 | 41 步 |
| 10 组五舰集火最近中心距 | 3.402 | 3.402 |
| 16 组密集出发首舰速度反向 | 1 次 | 1 次 |
| 16 组最后冲突步号（从 0 开始） | 25 | 25 |

## 已知问题与人工验收边界

- **拥堵技术债保留。** 上述固定场景未观察到明显恶化。50 舰密集平移基准最大重叠深度 0.3243，最长 0.383 秒，与 [Stage 06 记录](STEERING_RESULTS.md) 一致。持续占位下的后排抽动尚未做长时间真人对照。第一轮优化建议固定前排阻挡、后排改令和兵力密度，分别记录反向次数、受阻时长和释放后抵达率，再决定是否调整避让。
- **局部决策有边界。** 焦点攻击不保证每艘船都能绕过密集前排，也不提供协同包围。超出可追击距离的命令按舰拒绝，当前没有逐舰拒绝弹窗。远景标记仍可能重叠，可按 T、F 关闭。
- **人工结果待确认。** 已检查窗口截图中的集火、攻击移动、静态靶标与 50 对 50 标记。未执行真人键鼠手感、不同窗口比例、Inspector 保存重启与长时间实战验收。按 [人工指南](TACTICS.md) 操作。通过自动化不代表已批准稳定发行。

## 本次文件清单

下列每个新增 GDScript 均附同名 .gd.uid，一共新增 13 个文件、修改 16 个文件。

| 类型 | 文件 |
| --- | --- |
| 新增目标模块 | game/combat/combat_target.gd、game/combat/targeting.gd 及两个 UID |
| 新增沙盒 | sandboxes/tactics/fleet_tactics.gd、对应 UID 和 fleet_tactics.tscn |
| 新增测试 | tests/test_tactics.gd、tests/benchmarks/benchmark_tactics.gd 及两个 UID |
| 新增文档 | docs/TACTICS.md、docs/TACTICS_RESULTS.md |
| 修改指令、运动与舰船 | game/fleet/formation.gd、game/movement/spatial_grid.gd、game/movement/steering.gd、game/ships/ship_3d.gd、game/ships/combat_ship.gd、game/ships/ship_stats.gd |
| 修改输入与显示 | sandboxes/fleet/fleet.gd、sandboxes/combat/fleet_combat.gd、sandboxes/combat/fleet_combat.tscn、sandboxes/combat/combat_overlay.gd |
| 修改基准 | tests/benchmarks/benchmark_steering.gd 仅同步网格与目标返回类型，原断言和采样方法保留 |
| 修改文档 | README.md、CHANGELOG.md、docs/COMBAT.md、docs/FLEET.md、docs/STEERING.md |
