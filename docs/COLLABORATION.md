# 双 AI 协作

## 谁负责什么

| 角色 | 初期职责 |
| --- | --- |
| 所有者 | 游戏设计、批准任务边界与敏感操作、实际游玩、最终验收 |
| ChatGPT | 架构、路线、拆分任务与技术指导 |
| Codex | 核心逻辑、舰船 AI、舰队、战斗、集成、Git 维护和共享记录 |
| Gemini | 经分配的独立模块、UI/HUD、资源经济、审查、性能分析与测试设计。本轮只读 |

分工可随验收结果调整。职责不自动授予文件写权。

## 一项任务的生命周期

1. Codex 在 [任务表](TASKS.md) 登记编号、基线、负责人、依赖、分支、可写范围与验收条件。确认依赖完成后交接。同一核心模块及其接口、场景资源、测试同时只给一方写，另一方只能读。需要扩大范围先暂停协调。共享记录由 Codex 维护。
2. 从约定提交建立任务分支，新目录用 `git worktree add -b <分支> <新目录> <基线>`。复用自己的干净工作树时用 `git switch -c <新分支> <基线>`。先核对路径、分支和状态，遇到他人修改停止写入。不要在父目录同时打开三个项目。
3. 工作树共享 Git 对象和分支引用，各有 HEAD、索引、工作文件和 Godot 缓存。文件不会自动同步。交接时传递提交哈希和 [交接记录](HANDOFF.md)。接收方核对基线，可用 `git show <提交>:docs/TASKS.md` 读取新记录。仅在自己的干净分支允许前进且已审查时用 `git merge --ff-only <提交>`，分叉时保留双方提交另行集成。
4. 审查方核对 `git diff <基线>...<任务分支>`、越界文件及 [回归证据](TEST_PLAN.md)。发现冲突或失败退回负责人。集成前在候选版本复测，记录人工缺口。远端推送按 [规则](../AGENTS.md) 单独确认。只有所有者批准且审查和回归通过后才能合入 main。

## 本机入口

在 `E:\godot test` 下，`space-rts` 保留原开发检出，`space-rts-codex` 供 Codex，`space-rts-gemini` 供 Gemini。先用 `git worktree list` 核对实际分支。隔离用于防误写，不提供文件访问权限隔离。

Antigravity 桌面端打开对应项目。本机 2.42.0 通过 **Create New Project → New Project** 打开文件夹选择器。若界面显示 **Add Folder**，用该按钮。只选 `E:\godot test\space-rts-gemini`，创建后用 **This Computer**，如询问模式选 **Local**。已准备好工作树，无需再建一层。在 **Settings → Projects → space-rts-gemini → Rules** 检查根目录 `AGENTS.md`。缺失时先明确让它读取该文件。登录、信任与付费选择由所有者处理。

根据 Google 的 [项目与 CLI 说明](https://antigravity.google/docs/getting-started/) 和 [规则发现说明](https://antigravity.google/docs/rules/)，复用根目录规则。无需复制 GEMINI.md 或配置全局规则。桌面端与独立 CLI `agy` 分开核实。不要把辅助进程当作调用接口。

## Gemini 网页版交接

无需 Antigravity。由所有者决定是否向 Google 分享代码。打开 [Gemini](https://gemini.google.com/)，附加经检查的任务文本快照，要求按其中 S065-02 指令审查。也可按 [Google 导入说明](https://support.google.com/gemini/answer/14903178?hl=zh-Hans) 选择代码文件夹或指定开发分支。不要上传整个本地工作树、缓存或凭据。

交接时注明提交哈希。导入后代码[不会自动同步](https://support.google.com/gemini/answer/16176929?hl=zh-Hans)，不要把旧报告当作新版本结论。将报告原文交给 Codex 对照同一提交核验。后续开发任务可让 Gemini 给出补丁建议，由 Codex 在独立分支审查、落地和回归。网页对话不直接写本机工作树。

## Antigravity 只读试运行

在 Gemini 工作树的对话中发送下列指令，报告交给 Codex 执行 S065-03。若模型、路径、费用或权限不符，先停止。

> 执行 S065-02。只读当前 space-rts-gemini 内 AGENTS.md、docs/TASKS.md、项目代码和测试。独立审查 Stage 06，覆盖模块耦合、舰船 AI 状态机、性能瓶颈、拥堵抽搐及可维护性。只在聊天中输出中文报告，列出审查路径、每项严重度、文件与函数、证据、触发条件和验证建议，区分事实与假设。不要改文件、运行命令、调用外部服务或提交。

## 恢复

本机保留标签 `backup/before-s065-d18ff19` 与仓库外的完整历史包。需要取回原版时从项目根目录执行以下命令，使用尚不存在的新目录。原工作树不动。

~~~powershell
git bundle verify '..\space-rts-before-s065-d18ff19.bundle'
git worktree add --detach '..\space-rts-restore-s06' backup/before-s065-d18ff19
git -C '..\space-rts-restore-s06' rev-parse HEAD
~~~

原仓库不可用时，在备份所在目录用 `git clone -b codex/develop .\space-rts-before-s065-d18ff19.bundle .\space-rts-recovered`。核对 HEAD 为 `d18ff19cc3eef7fbd46a161ace9725fa3e91d383` 后重新导入并回归。需要撤销已共享的改动时，另开任务审查反向提交，禁止重写历史。
