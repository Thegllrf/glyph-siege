# 第一轮接口约定

以下为待实现的 Godot 4.5.2 GDScript 接口。所有路径以 game/ 为根。首轮只提交自己目录内的场景、脚本、配套 .uid 和测试。主场景与项目设置由 A1 独占。相邻模块未合并时使用本地测试替身，避免全局单例和跨目录预加载。

- A1 创建 core/main.tscn。负责组装、信号、暂停与重载，保留 showcase/stage.tscn 独立可运行。输入动作 move_left、move_right、move_up、move_down 对应 A、D、W、S。地面 XZ，向上 +Y，朝屏幕上方移动为 -Z，场地 x 和 z 各限制在 ±14。游戏逻辑以地面中心为锚点，机体独立抬高，射击按 XZ 投影结算。
- A2 提供 pilot/pilot.tscn，根 Node3D，信号 fire(origin: Vector3, direction: Vector3)。用组 mobs 找存活最近敌人。属性 fire_interval 初值 0.36 秒。固定斜视镜头跟随，炮口朝向与字面分离。空场不射击。
- A3 提供 shot/weapon.tscn，根 Node3D。shoot(origin: Vector3, direction: Vector3) 取 mobs 中位于前方 16 单位、横向偏移不超过 0.55 的敌人，按投影距离排序，单发至多命中一次。damage 初值 1。upgrade() 幂等，首次升级时清零发射计数，此后每第 3 发最多贯穿 3 个不同目标。击中时调用敌人的 take_hit(amount: int)。
- B1 提供 wave/director.tscn，根 Node3D。start(player: Node3D, duration: int) 开始，信号 enemy_down()、player_hit(amount: int)、spawned(body: Node3D, glyph: String)。敌人进入 mobs 组，死亡立即退组且仅计分一次。D1 只有「口」直追。D2 每 60 秒提高密度。可选「刀」先亮线预警 0.6 秒再突进。
- B2 提供 glyph/factory.gd，继承 RefCounted，static func make(text: String) -> Node3D，支持弓、引、口。可选刀。模型子节点在地面锚点上方显示，玩家约高 2.0，敌人约高 1.25。原始 GLB 正面为 +Z。展示场景只读。朝向和配色优先于装饰。
- B3 提供 round/run.tscn，根 CanvasLayer。begin(duration: int)、add_kill()、hurt(amount: int)，信号 evolved()、ended(won: bool)、retry()。起始 5 血，受伤后 0.5 秒无敌。第 8 杀或 45 秒先到者触发一次 evolved。战斗满时且仍存活即胜利，死亡与超时同帧先判死亡。D2 可选在第 90 秒发出 offer()，选定后发出 picked(kind: String)，枚举 speed、power、shield。盾由 B3 抵消下一次伤害。
- A1 接线。fire 调 shoot，enemy_down 调 add_kill，player_hit 调 hurt。spawned 挂对应字形，evolved 同时换字和调 upgrade。D1 duration 为 60，D2 为 180。暂停时 HUD 和重开输入仍有效，计时、刷怪、移动与射击停止。选择 speed 后射击间隔乘 0.75，power 使 damage 加 1，shield 由 B3 执行。retry 清除暂停后重新加载主场景。
- C1、C2、C3 可选。仅写 checks/、fx/、bench/。C2 输出 fx/impact.tscn，自播后释放。C3 的帧率记录必须区分静态展示与实际战斗。测试和特效缺席不影响主工程启动。
