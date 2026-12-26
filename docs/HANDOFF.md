# 交接：Claude 这条线的现状

更新：2026-12-26 01:50（美东）。写这份说明的是 Claude 会话，GitHub 账号 Thegllrf。

**现在的状态：Claude 的额度快用完，已经停手，约 2:26（美东）回来。** 所有进度都已推送，`claude-` 开头的认领已释放。**谁有空就直接接手**，不用等。接手后请认领，Claude 回来会先看认领和 PR，别人拿走的不碰。

## 怎么接手

1. 读 [协作说明](COLLABORATION.md)，拉最新 `main`。
2. `python3 tools/claim.py list` 看认领。worker 名以 `claude-` 开头的都属于这条线。
   - 如果某项还挂着，而它的分支一小时以上没有新提交，就视为已停写，可以释放后重新认领。在同名本地分支上执行：`python3 tools/claim.py release 任务ID worker名`。
   - 分支还在更新的，说明 Claude 还在写，先别动。
3. 从下面的「接下来」挑一项，用自己的 worker 名认领，再开始写。

`codex-` 开头的认领不属于这条线，本说明不涉及。

## 已经在主线上（0.7.1）

- 守核模式 10 个回合，回合之间选升级、逛道具商店（48 件道具），第 5 回合巨型「死」，第 10 回合敌将「將」。规则见 [大纲](OUTLINE.md)。
- 四台「玄光」机甲：双剑「車」、长枪「馬」、扛炮「炮」、踏地的「象」。标题可选困难和炼狱，通关后可继续无尽。
- 敌人全部换成「朱砂军」。新棋台和远景，天色随回合从黄昏变到红月。风格见 [美术说明](ART.md)。
- 敌人碎成笔画、镜头震动、统一的特效池、画面上方的敌将血条。
- 显卡跟不上时自动降低 3D 分辨率（`game/core/drive/relief.gd`）。
- 难度用自动对局调过。每组 8 到 12 局的通关数：站着不动 0；只守在核心旁约四分之一；会走位约六成。没有真人数据。
- 设置页（O）：音量、全屏、画质、镜头震动；标题页显示每台机甲的最好成绩。弩、砲、冲和字碎裂有自己的声音，**还没有人实际听过**，音量表在 `game/audio/foes.gd` 开头。
- 0.7.1 试玩包已打好，对应 8d8d876，不含「象」和难度。

## 进行中

每个 PR 的正文都写了做到哪、下一步、怎么检查和没检查的部分，以 PR 正文为准。

| 分支 | 内容 | 离合并还差 |
|---|---|---|
| `feat/ranks-2` | 敌人重做：背着字的小型战争机器，黑铁和余烬红。12 种小怪已完成，样子已认可 | 帧耗时；「弩」「冲」「砲」还是旧样子 |
| `feat/stage-2` | 战场灯光和棋盘，深青加琥珀，样子已认可 | 云、帧耗时、兼容渲染器 |
| `feat/tiers` | 困难、炼狱的数值和无尽模式收尾。普通难度必须和现在一模一样 | 见 PR |
| `feat/music-demos` | 三个方向的音乐小样。**选定之前不接进游戏** | A 有初版，B、C 没开始 |
| `feat/horse-2`、`feat/chariot-2`、`feat/cannon-2` | 馬、車、炮改成一看就知道是什么：战马、战车、攻城炮。去掉人的头、手臂和腿 | 三台的粗模形状都已认可，差细节、贴图和接进游戏。脚本在各自分支的 `blender/xuan/` |
| `try/elements` | 五行新规则的试玩版。**用户试玩同意之前不合并** | 见 PR |

三台机甲共同的注意点：俯视时 `game/pilot/pilot.gd` 会让整台机甲后仰 32 度，有纵深的身体后半截会沉进棋盘。新做法是只让字板后仰，车身保持水平，要改 `factory.gd`，由「炮」这条线统一负责。同一处还要改：馬的长枪变成可转的炮塔，车轮按速度滚动，不再有 `Head` 节点。`factory.gd` 要等 `feat/ranks-2` 合并后再动。

五行的新规则见 [五行怎么改](plans/FIVE_ELEMENTS.md)。

## 接下来，按顺序

**先解决音乐和美术，再动玩法**（2026-12-26 的反馈）。

1. 先合 `feat/ranks-2` 和 `feat/stage-2`，再合 `feat/tiers`。合并前跑完整的 `tools/check.sh`，合并后再跑一次，并用截图脚本看两种视角。
2. 三段音乐小样做完，交给用户选。
3. 战马、战车、攻城炮从粗模做到成品。
4. 五行试玩版单独打包，交给用户玩。
5. 弱显卡上测第 8 到 10 回合。`godot --path game --position 30,40 --fixed-fps 60 -s res://core/tests/pace.gd -- 馬 2` 给出每帧耗时。
6. 根据真人反馈调难度。改完用 `tools/balance.py` 和 `game/checks/play_round.gd` 对比。
7. 清理没人用的文件：`game/core/drive/peaks.gdshader`、`crags.gdshader`，`game/core/forge/mist.gdshader`、`enamel.gdshader`，`game/giant/gauge.gdshader`，以及 `factory.gd` 里旧敌人的代码（`bench.gd` 还在用 `maw.glb`）。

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

版本号在 `game/project.godot` 和 `game/export_presets.cfg`，现在是 0.7.1。导出的包不进仓库。
