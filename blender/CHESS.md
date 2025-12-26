# 象棋机甲模型

从仓库根目录运行 `python3 blender/build_chess.py` 即可重建下表的五份 GLB。生成器只用 Python 标准库，会覆盖对应模型。若已在建模软件里精修，先另存一份。

| 字形 | `game/glyph/models/` 下的文件 | 构造函数 |
| --- | --- | --- |
| 車 | chariot.glb | `chariot` |
| 馬 | horse.glb | `horse` |
| 炮 | cannon.glb | `cannon` |
| 尸 | husk.glb | `hostile` |
| 死 | reaper.glb | `hostile` |

## 一键生成 Blender 展厅

仓库已含模型，无需重新生成。安装 Blender 后，在仓库根目录运行以下命令。

```sh
python3 blender/prepare_chess.py
```

脚本先检查五份 GLB，再在独立后台进程中创建 `blender/build_chess_<随机值>/chess_studio.blend`。每次生成独立目录，保留旧文件和当前打开的工程。脚本查找 PATH、macOS 的应用程序目录和 Windows 的 Blender Foundation 目录。其他安装位置可通过 `BLENDER_BIN` 指定可执行文件。

也可以直接运行 Blender 自带的 Python。

```sh
blender --background --factory-startup --disable-autoexec --python-exit-code 1 --python blender/prepare_chess.py -- --build-chess
```

打开生成的场景后，在大纲视图中展开 `01` 至 `05` 的中文集合。每个集合有独立的机体父对象和可编辑材质。集合 `90` 存放底座与英文名牌，集合 `91` 存放三盏棚灯和全景相机。按 F12 可渲染全景。使用视口右上角的叠加显示按钮恢复辅助线和选择轮廓。

只检查网格、关节、法线与索引时，执行 `python3 blender/prepare_chess.py --check`，无需 Blender。

## 修改装甲

生成器使用 XY 字面，Z 正向朝镜头。修改 `stroke` 和 `path` 的端点即可调字形。装甲由机械总成按材质合批。需要编辑单块甲片时，可在 Blender 的文件菜单中导入 glTF 2.0，选中目标网格，进入编辑模式，选中甲片并按 `L` 扩展到连接面。生成器保留硬边法线，如要整体移动一块甲片，可先在选中范围内按距离合并顶点。建议用生成器直接调整多个相邻笔画。

三台玩家机体包含 `Chassis` 下的 `Armor` 主体、`Iris` 反应炉、`RailL` 和 `RailR` 武器、`FinL` 和 `FinR` 喷口。导回游戏前保持名称、层级和各自原点。后坐、光圈自转和强化展开由 `game/glyph/factory.gd` 中的 `Drive` 运行时驱动。单独在建模软件中打开 GLB 会看到静态装配姿态。

## 验证

重新导入模型后，从项目根目录执行以下命令。

```sh
godot --headless --path game --import
godot --headless --path game --script res://glyph/tests/test_factory.gd
```
