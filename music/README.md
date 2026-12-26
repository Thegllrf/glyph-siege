# 音乐方向小样（离线试听）

三首独立合成的 44.1 kHz 立体声战斗音乐小样（均以 -14.0 LUFS、真峰值 ≤ -1.0 dBTP 母带输出，附带 `.wav`、`.mp3`、结构 `.json` 及可选分轨 `--stems`）。**选定方向后再接入游戏**，渲染产物不提交进仓库。

| 小样 | 方向 | 调性 / 速度 | 核心编制 |
|---|---|---|---|
| `demo_a.py` | **A 战鼓国乐** | D 小调五声 / 112.5 BPM | 大鼓、堂鼓、板鼓、大锣/小锣/钹、琵琶、古筝、笛子、唢呐、弦乐与铜管 |
| `demo_b.py` | **B 赛博国风** | E 小调五声 / 128.0 BPM | 电子底鼓/军鼓/踩镲、脉冲合成贝斯、侧链铺底与 16 分音符琶音、琵琶、古筝、笛子 |
| `demo_c.py` | **C 重装机甲** | C 小调 / 110.0 BPM | 巨型机甲铜管/号角、重失真吉他 riff、铁砧打击与战鼓群、史诗合唱、琵琶与唢呐点睛 |

## 渲染与对比（可直接复制运行）

依赖 `uv`（自动拉取 `numpy`、`scipy`、`pillow`）以及系统 `lame`（导出 MP3）。

```sh
# 1. 分别渲染三首小样到 /tmp/music-demos-out（加 --stems 同时输出各声部分轨）
uv run --with numpy --with scipy python music/demo_a.py /tmp/music-demos-out/a --stems
uv run --with numpy --with scipy python music/demo_b.py /tmp/music-demos-out/b --stems
uv run --with numpy --with scipy python music/demo_c.py /tmp/music-demos-out/c --stems

# 2. 用 look.py 一次性对比响度、动态、频谱、声场与分轨分离度（并生成频谱波形图 .png）
uv run --with numpy --with scipy --with pillow python music/look.py \
  /tmp/music-demos-out/a/A.wav \
  /tmp/music-demos-out/b/B.wav \
  /tmp/music-demos-out/c/C.wav
```

无网络环境可给每条 `uv run` 加上 `--offline`（前提是本地已有缓存）。

## 试听输出位置

渲染完成后可直接播放：

- `/tmp/music-demos-out/a/A.wav`（或 `A.mp3`）— 战鼓国乐
- `/tmp/music-demos-out/b/B.wav`（或 `B.mp3`）— 赛博国风
- `/tmp/music-demos-out/c/C.wav`（或 `C.mp3`）— 重装机甲
