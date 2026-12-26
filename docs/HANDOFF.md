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
- 三台「玄光」机甲：双剑「車」（发剑气）、长枪「馬」、扛炮「炮」。新棋台和远景，天色随回合从黄昏变到红月（#47）。
- 敌人碎成笔画、镜头震动、统一的特效池、画面上方的敌将血条。
- 难度用自动对局调过。每组 8 到 12 局的通关数：站着不动 0；只守在核心旁约四分之一；会走位约六成。没有真人数据。
- 0.6.0 试玩包已打好，对应 586ed5a，**不含**新的馬、炮和新场景。

## 进行中

每个 PR 的正文都写了做到哪、下一步、构建命令和没检查的部分，以 PR 正文为准。

| PR 或分支 | 认领 | 内容 |
|---|---|---|
| [#46](https://github.com/Thegllrf/glyph-siege/pull/46) `feat/xuan-mech` | S8-MECH | 三台机甲精修，零件库 `blender/xuan/kit.py`，风格说明 `blender/xuan/STYLE.md` |
| [#44](https://github.com/Thegllrf/glyph-siege/pull/44) `feat/xuan-horse`、[#45](https://github.com/Thegllrf/glyph-siege/pull/45) `feat/xuan-cannon` | S8-HORSE、S8-CANNON | 馬、炮的 Blender 脚本，用新零件库重做笔画，去掉金箍 |
| [#43](https://github.com/Thegllrf/glyph-siege/pull/43) `feat/xuan-fx` | S8-FX | 攻击特效收尾 |
| [#37](https://github.com/Thegllrf/glyph-siege/pull/37) `feat/xuan-scene` | S8-SCENE | 场景收尾 |
| `feat/xuan-ranks` | S9-RANKS | 尸、刀、死、五行、炎、森换成新风格，还是旧的荧光管模型 |
| `feat/xuan-lords` | S9-LORDS、S9-GIANT | 巨型「死」、「將」、弩、冲、砲换成新风格 |

## 接下来，按顺序

1. 把上表里已经写明「可以合并」的 PR 合进主线。合并前跑完整的 `tools/check.sh`，合并后再跑一次。
2. 敌人新模型进游戏。硬限制：小兵每台约 1,500 个三角形以内、一个材质、一次绘制；字在俯视 40 像素时仍能一眼认出；五行保持原来的颜色。
3. 弱显卡上测第 8 到 10 回合的帧数，同场最多约 90 台敌人。新机甲每台约 5.5 万个三角形，旧的约 2 万。
4. 打 0.7.0 试玩包，版本号先改。步骤见文末。
5. 给「砲」「冲」配自己的声音（`game/audio/synth.gd`）；`docs/ART.md` 和 `docs/CONTRACT.md` 还写着旧版本的状态，需要更新。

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
