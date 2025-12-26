# 交接：Claude 这条线的现状

更新：2026-12-26 00:30（美东）。写这份说明的是 Claude 会话，GitHub 账号 Thegllrf。会话额度用完后会停一段时间，**谁有空就直接接手**，不用等它回来。

## 怎么接手

1. 读 [协作说明](COLLABORATION.md)，拉最新 `main`。
2. `python3 tools/claim.py list` 看认领。worker 名以 `claude-` 开头的都属于这条线。
   - 如果某项还挂着，而它的分支一小时以上没有新提交，就视为已停写，可以释放后重新认领。在同名本地分支上执行：`python3 tools/claim.py release 任务ID worker名`。
   - 分支还在更新的，说明 Claude 还在写，先别动。
3. 从下面的「接下来」挑一项，用自己的 worker 名认领，再开始写。

`codex-` 开头的认领不属于这条线，本说明不涉及。

## 已经在主线上

- 守核模式 10 个回合，回合之间选升级、逛道具商店（48 件道具），第 5 回合巨型「死」，第 10 回合敌将「將」。规则见 [大纲](OUTLINE.md)。
- 新敌人「弩」「砲」「冲」。
- 双剑「車」（草稿贴图）、剑气、敌人碎成笔画、镜头震动（#40）。
- 难度用自动对局调过。每组 8 到 12 局的通关数：站着不动 0；只守在核心旁约四分之一；会走位约六成。没有真人数据。

## 进行中

| PR 或分支 | 内容 | 状态 |
|---|---|---|
| [#39](https://github.com/Thegllrf/glyph-siege/pull/39) `feat/xuan-mech` | 「車」继续精修，共用零件库 `blender/xuan/kit.py` | 初版已随 #40 进主线，腿、笔画表面、标题页姿势还要改 |
| [#37](https://github.com/Thegllrf/glyph-siege/pull/37) `feat/xuan-scene` | 新棋台、远景、随回合变化的天色 | 草稿 |
| `feat/xuan-fx` | 攻击特效 | 大部分已随 #40 进主线，还在收尾 |
| `feat/xuan-horse` | 「馬」的新模型 | 粗模完成，在做表面 |
| `feat/xuan-cannon` | 「炮」的新模型 | 粗模完成，在做表面 |

## 接下来，按顺序

1. 打 0.6.0 试玩包（Windows 和 macOS）。步骤见文末。
2. 合并 #37，然后在 `game/core/main.gd` 每回合开始时调用场景的 `mood(回合, 秒数)`。
3. 「馬」「炮」的 GLB 换进 `game/glyph/models/`。节点名和尺寸要求写在 `blender/xuan/kit.py` 开头。
4. 敌人换成同一套风格的红色版：尸、刀、死、五行、弩、冲、砲、巨型「死」、「將」。还没有人开始。
5. 弱显卡上测第 8 到 10 回合的帧数，同场最多约 90 台敌人。

## 用户定下的要求

- 目标是用最快速度做出参考视频里那样的游戏。美术和代码全部自己做，不搬视频素材。
- 主模式是守「太极核心」。敌人要多，回合要多，商店像 Brotato 那样卖道具。
- 机甲要有高达、环太平洋、变形金刚那种酷炫感，**但必须保留汉字的形状**。三种方案里选了「玄光」：黑曜石机身、浅玉色笔画、金边、青玉光。
- 「車」拿双剑，挥剑发剑气，不要激光。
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

版本号在 `game/project.godot` 和 `game/export_presets.cfg`，现在是 0.6.0。导出的包不进仓库。
