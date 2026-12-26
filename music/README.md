# 游戏的配乐

三首曲子，全部由这里的脚本合成。标题和胜利用 A，回合和商店用 B，「死」和「將」在场时用 C。每个脚本既出一首完整的样曲，也出游戏用的循环。

| 样曲 | 速度与调 | 主题（各有各的） | 时间感 | 高潮处新加的东西 |
|---|---|---|---|---|
| **A 战鼓国乐** `demo_a.py` | 112.5，D 小调五声 | 附点，向上跳五度；琵琶先奏，唢呐再现 | 人打的鼓，有松有紧 | 唢呐主奏、笛子独立的高音线、铜管 |
| **B 赛博国风** `demo_b.py` | 128，E 小调五声 | 3+3+2 切分，向下四度再弹回来，留空；古筝 | 机器绝对准，只有弦、笛、皮鼓有呼吸 | 锯齿波齐奏主题、三三二和弦、滚动贝斯、笛子对旋律 |
| **C 重装机甲** `demo_c.py` | 75（半速），C 小调带降二级和三全音 | 低音失真 riff，不是五声；铜管在上方五度唱同样的走向 | 重拍很准，太鼓三连音填充 | 铜管长音旋律、全体合唱、后半铁砧和太鼓加密 |

低频分工（从下往上）：B 底鼓 50 Hz，贝斯最低 65 Hz，而且空出底鼓的位置；C 底鼓 46 Hz，贝斯 52–78 Hz，吉他 100 Hz 以上，太鼓 86–142 Hz。

## 渲染与检查

```sh
uv run --with numpy --with scipy python music/demo_a.py OUT --stems     # demo_b.py、demo_c.py 相同
uv run --with numpy --with scipy --with pillow python music/look.py OUT/A.wav OUT/A_loop_*.wav
```

每次渲染得到：

- `A.wav`、`A.mp3`：完整样曲，约 56–59 秒，-14 LUFS。
- `A_loop_calm|battle|storm|boss.wav`：四种战况的无缝循环，同速同调，按小节对齐。混响尾音绕回开头，压缩器和限幅器已经先转过一圈。
- `A_loops.mp3`：四种战况依次各放两遍，在小节线上切换，用来听接缝。
- `A_loops.json`：每个循环的小节、样本数、用到的声部。

`look.py` 给出响度、频段、立体声、每个声部有没有被盖住，画出频谱图；对循环检查接缝处是否比别的小节线更突兀。它听不出好不好听。

渲染结果不提交进仓库。

## 游戏用的循环

```sh
for x in a b c; do uv run --with numpy --with scipy python music/demo_$x.py OUT --game; done
blender --background --factory-startup --python-exit-code 1 --python music/ogg.py -- OUT game/audio/score/pieces
```

共 18 个文件，约 4.5 MB。同一首的循环等长（A 17 秒、B 15 秒、C 25.6 秒），同时播放，换状态只是在小节线上换成听另一个。

| 曲子 | 循环（从静到强） | 只放一次的片段 |
|---|---|---|
| A | `calm` 筝和笛、`theme` 琵琶主题加少量鼓、`bright` 铜管高潮，不带鼓组 | `start` 开战前的鼓，`win` 胜利（三记收门，再奏主题最后两小节） |
| B | `calm` 商店，也用在首领回合开头、`battle` 战斗、`storm` 后半回合或敌人很多时 | `rise` 转强，`fall` 转弱，也用在首领登场前的停顿 |
| C | `walk` 死、`storm` 死半血以下、`hymn` 將 | `rise` 死登场，`general` 將登场（多一小节，只有低音铜管），`down` 首领倒下，`away` 首领没倒就离开，`defeat` 失败 |

- 什么时候放什么：`game/audio/score/stage.gd`，每帧读一次游戏状态。整个程序只有一份，重新载入场景时音乐不断。
- 首领登场的重音落在它落地的那一刻，所以片段提前 1.6 秒开始。
- 文件末尾多出 0.1 秒，给 Godot 在接缝处混合。速度、小节和每个片段的提前量写在 `game/audio/score/pieces.gd`。
