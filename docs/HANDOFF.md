# 交接：Claude 这条线的现状

更新：2026-12-26 04:05（美东）。

**现在的状态：Claude 在做。** 每项都有自己的认领，请先看 `claim.py list`，没有被认领的项随时可以拿走。

## 怎么接手

1. 读 [协作说明](COLLABORATION.md)，拉最新 `main`。
2. `python3 tools/claim.py list` 看认领。worker 名以 `claude-` 开头的都属于这条线。
   - 如果某项还挂着，而它的分支一小时以上没有新提交，就视为已停写，可以释放后重新认领。在同名本地分支上执行：`python3 tools/claim.py release 任务ID worker名`。
   - 分支还在更新的，说明 Claude 还在写，先别动。
3. 从下面的「接下来」挑一项，用自己的 worker 名认领，再开始写。

`codex-` 开头的认领不属于这条线，本说明不涉及。

## 已经在主线上（0.8.0）

- 守核模式 10 个回合，回合之间选升级、逛道具商店（48 件道具），第 5 回合巨型「死」，第 10 回合敌将「將」。标题可选困难和炼狱，通关后可继续无尽。规则见 [大纲](OUTLINE.md)。
- 四台机甲的外形都像自己的字：双剑战车「車」、战马「馬」、履带攻城炮「炮」、战象「象」。俯视时只有字板后仰，车身保持水平（节点 `Cart`）。规则和节点名见 [美术说明](ART.md) 和 `blender/xuan/STYLE.md`。
- 敌人全部是黑铁战争机器：12 种小兵（#68）、弩 冲 砲（#80）、死 和 將（#82）。
- 玩家机甲被敌人挡住时，字的笔画会透出来（#83，用 Godot 4.5 的模板缓冲，引擎升级后要再看一次）。
- 正常画质和 `gl_compatibility` 看起来一致（#85）。**新写的空间着色器只要有写死的颜色，就要引用 `game/scene/renderer.gdshaderinc`**，没有测试会提醒。
- 四台机甲守核强度接近（#81）：每台 44 局自动对局，車 29、馬 26、炮 25、象 24。这是换外形之前的数，换外形不改数值。没有真人数据。
- 设置页（O）：音量、全屏、画质、镜头震动；标题页显示每台机甲的最好成绩。
- 显卡跟不上时自动降低 3D 分辨率（`game/core/drive/relief.gd`）。

## 试玩分支，等用户决定，不要合并

| 分支 | 内容 | 等什么 |
|---|---|---|
| `try/elements`（#69） | 五行新规则：令牌是属性、能卖钱，按比例定命格，有生克。能玩了，在调难度和攻击颜色 | 用户玩过并同意 |
| `feat/music-demos`（#74） | 三段音乐小样 A 战鼓国乐、B 赛博国风、C 重装机甲 | 用户选方向 |
| `try/score` | 游戏里可以切换三套音乐，按战况换段 | 同上 |

五行的新规则见 [五行怎么改](plans/FIVE_ELEMENTS.md)。

## 接下来，按顺序

1. 把五行和音乐两个试玩分支合成一个试玩包给用户。
2. 用户选定音乐后，删掉其余两套，接进主线。用户同意五行后，合并 #69，再按四台机甲分别调。
3. 特效着色器（`game/fx`、`game/shot`、`game/boss` 等 22 个不受光的）在 `gl_compatibility` 下可能偏暗，做法同 #85。等 #69 定下来再改，那条分支也在改它们。
4. 在真的老显卡和 Windows 电脑上看画面、测第 8 到 10 回合。`godot --path game --position 30,40 --fixed-fps 60 -s res://core/tests/pace.gd -- 馬 2` 给出每帧耗时。
5. 根据真人反馈调难度。改完用 `tools/balance.py` 和 `game/checks/play_round.gd` 对比。

## 用户定下的要求

- 目标是用最快速度做出参考视频里那样的游戏。美术和代码全部自己做，不搬视频素材。
- 主模式是守「太极核心」。敌人要多，回合要多，商店像 Brotato 那样卖道具。
- 机甲要有高达、环太平洋、变形金刚那种酷炫感，**但必须保留汉字的形状**。三种方案里选了「玄光」：黑曜石机身、浅玉色笔画、金边、青玉光。
- 「車」拿双剑，挥剑发剑气，不要激光。
- 每台机甲的外形要像它的字：馬是战马，車是战车，炮是攻城炮，象是战象。不要都做成人形。
- 五行：令牌留着是属性，卖掉是钱；参考《太吾绘卷》按比例定命格，加入生克。
- 自己的 PR 测试通过、没有冲突就可以合并，不用再问。

## 检查和打包

```sh
sh tools/check.sh /path/to/godot     # 全部测试加整局自动对局，正常约 45 秒
python3 tools/balance.py --help      # 胜率统计
godot --path game --position 30,40 --fixed-fps 60 -s res://core/tests/preview.gd -- 空文件夹   # 截图
```

截图时窗口不能被别的窗口完全盖住，否则 macOS 不给画面，脚本会一直等。

打包用 Godot 4.5.2，从 `main` 导出：

```sh
godot --headless --path game --export-release "Windows Desktop" ../build/Windows/汉字机甲.exe
godot --headless --path game --export-release "macOS" ../build/macOS/汉字机甲.zip
```

版本号在 `game/project.godot` 和 `game/export_presets.cfg`，现在是 0.8.0。导出的包不进仓库。
