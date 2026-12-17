# 第一课 · 一条移动指令的生命周期

## 从场景读到脚本

- project.godot 指定启动场景。archive/single_2d/movement_sandbox.tscn 用 Node2D 组织背景、Ship 和独立的 HUD。Polygon2D 的尖端朝局部 +X，旋转零度时向右。圆形碰撞形状只用作占位。
- archive/single_2d/movement_sandbox.gd 处理未被界面消费的事件。右键按下时，用画布变换的逆矩阵把 event.position 从视口转换到世界。get_global_mouse_position() 也能获取当前鼠标的世界坐标，事件坐标能保留按下瞬间的位置。S 键调用 stop()。
- archive/single_2d/ship.gd 的 move_to() 接收 Vector2，覆盖目标并进入移动状态。每次 _physics_process() 都从当前位置重新计算位移。stop() 同时清空速度和移动标记，保留上次朝向。只有 is_moving 为真时目标才有效。
- 场景的 _process() 读取状态刷新文字，并请求重绘。_draw() 用 to_local() 将世界目标转换到画图节点的局部空间。显示取整不影响物理位置。
- tests/test_movement.gd 实例化同一个场景，向视口发送输入并逐步验证。三个 .gd.uid 文件由 Godot 管理脚本身份，无需手改。

## 用纸笔跟踪一次移动

假定父节点没有旋转和缩放。局部 position 相对父节点，全局 global_position 包含父节点的平移。两个相减的位置必须在同一坐标系。Godot 2D 中 +Y 朝下。

从 (100, 100) 去 (103, 104)，位移为 (3, 4)，长度 5。除以 5 得单位方向 (0.6, 0.8)，用 angle() 得到朝向。速度 240 像素/秒时，velocity 为 (144, 192)。

默认每秒 60 个物理步，delta 约 1/60 秒。第一步 move_and_slide() 在内部乘以时间，到达 (102.4, 103.2)。第二步只剩 1 像素，小于一步的 4 像素，直接落在目标并停止。零距离时无需计算方向。若未来有障碍物，直接赋值会跳过最后一段碰撞检查，需要重新设计到达判定。

## 动手练习

1. 将 Speed 改成 120，先算出上述例子需要几个物理步，再在 _physics_process() 里打断点，观察 offset 和 velocity。
2. 只修改场景脚本，增加剩余距离读数，停止时显示 --。提示：使用 distance_to()。完成后重跑自动测试，检查显示变化是否影响移动。

## Godot 官方资料

[向量](https://docs.godotengine.org/en/stable/tutorials/math/vector_math.html) · [物理与渲染回调](https://docs.godotengine.org/en/stable/tutorials/scripting/idle_and_physics_processing.html) · [CharacterBody2D](https://docs.godotengine.org/en/stable/classes/class_characterbody2d.html) · [画布变换](https://docs.godotengine.org/en/stable/classes/class_canvasitem.html) · [输入事件](https://docs.godotengine.org/en/stable/tutorials/inputs/inputevent.html)
