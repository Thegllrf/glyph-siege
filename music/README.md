# 三首样曲（离线试听，还没有接进游戏）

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

## 游戏用的循环（试听分支 `try/score`）

```sh
for x in a b c; do uv run --with numpy --with scipy python music/demo_$x.py OUT --game; done
blender --background --factory-startup --python-exit-code 1 --python music/ogg.py -- OUT game/audio/score/pieces
```

每首九个文件，共约 7 MB：五个等长循环（`calm`、`battle`、`storm`、`boss`、`title`，A 17 秒、B 15 秒、C 25.6 秒，C 的平静和战斗各有前后两半）和四个只放一次的片段（`win`、`defeat`、升到更强状态的 `rise`、落回的 `fall`）。文件末尾多出 0.1 秒，给 Godot 在接缝处混合。速度和小节写在 `game/audio/score/pieces.gd`。
