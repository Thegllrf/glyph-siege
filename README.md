# 汉字机甲 · 0.2.0

主菜单可以选三台机体。开局自动攻击最近的敌人，击破 8 台或生存 45 秒触发首次升级。第二波开始出现提前亮线的「刀」和能承受 4 点伤害的重装「甲」。

| 机体 | 初始攻击 | 升级后 |
|---|---|---|
| 弓 | 快速连射 | 加装竖轨变为「引」，每第三箭最多击中 3 台 |
| 光 | 激光直线穿透 2 台 | 加宽光束，最多击中 4 台 |
| 火 | 聚能炮命中后爆炸，最多波及另外 4 台 | 爆炸半径从 2.25 增至 3.25，最多波及另外 7 台 |

![主菜单](preview.png)

## 开始试玩

- macOS 解压后打开「汉字机甲.app」。内测版仅做本机临时签名，未做 Apple 公证。
- Windows x64 解压整个文件夹，双击「汉字机甲.exe」。同名 .pck 必须与程序放在一起。暂未在 Windows 真机上验证。
- 试玩不需要安装 Godot 或 Blender。中文依赖系统字形，建议在带中文字体的桌面系统上运行。

| 操作 | 效果 |
|---|---|
| 点选机体或按 Q / E | 在弓、光、火之间切换，重开时保留选择 |
| 回车 或 1 | 60 秒快速出击 |
| 2 | 180 秒生存挑战，三段敌潮 |
| WASD 或方向键 | 移动。自动瞄准和射击最近的敌机 |
| 强化时点卡片或按 1、2、3 | 第 90 秒选高速装填、破甲弹头或应急护盾 |
| Esc 或 P | 暂停和继续。结算时返回菜单 |
| R | 暂停或结算时重开 |
| M | 切换音效 |

「刀」锁定方向后会亮出一条红线。沿垂直于红线的方向走，让后排追兵也排进贯穿箭的射程。

![生存挑战后半局](field.png)

## 用源码运行

用 Godot 4.5.2 导入 `game/project.godot`，按 F5 进入游戏。要看模型，单独打开 `game/showcase/stage.tscn` 后按 F6。空格切换旋转，Tab 切换展台和静态战场。

在仓库根目录运行回归测试，可把 GODOT 设为本机引擎路径。六个测试依次覆盖移动与瞄准、贯穿命中、敌潮、模型、回合和整局重开。最后两个测试会加速计时。导出需要同版本的官方模板，两个桌面预设见 `game/export_presets.cfg`。

```sh
GODOT="${GODOT:-godot}"
"$GODOT" --headless --path game --import || exit 1
for t in pilot/test_pilot shot/test_weapon wave/tests/test_director glyph/tests/test_factory round/tests/test_run core/tests/test_session
do
    "$GODOT" --headless --fixed-fps 60 --path game --script "res://$t.gd" || exit 1
done
```

## 继续并行开发

开工前先按[协作规则](https://github.com/Thegllrf/glyph-siege/pull/2)推送任务认领，确认没有路径冲突再动手。完成可检查的进度就推送开发分支并提 PR。六个模块已经整合到主场景。新工作树从这个可玩版本开始。[第一轮接口](docs/CONTRACT.md)、[原始任务卡](docs/briefs/)、[两天冲刺表](docs/SPRINT.md) 和 [开发日志调研](docs/RESEARCH.md) 留作记录。项目使用独立制作的模型、场地和界面，与参考视频作者没有关联。

下一轮先用 Windows 实机测试中文显示、冷启动和 60 台敌机时的帧率。美术可以同时尝试竖轨展开和关节联动。将新旧机体放在相同的战斗距离比较，确认轮廓在敌群中仍能读出来，再决定是否扩展到其他字。

## Blender 后续精修

「光」「火」「甲」「刀」由游戏在运行时生成。另三台保留独立模型，直接在 Blender 里通过 glTF 2.0 导入 `game/glyph/models/` 中的 `bow.glb`、`draw.glb` 和 `maw.glb`，对应弓、引、口。文件中的笔画与关节按对象分开。游戏复用 GLB，保留源文件在游戏目录之外。

安装 Blender 后，可在仓库根目录单独启动后台进程，执行下面的 macOS 命令。脚本只用 Blender 内置的 bpy，目标版本为 Blender 4.5 LTS 或更新的兼容版本。

```sh
/Applications/Blender.app/Contents/MacOS/Blender --background --factory-startup --python-exit-code 1 --python blender/prepare_glyphs.py
```

脚本会在 `blender/build_时间戳/` 生成可编辑的 `glyphs.blend` 和带侧甲、散热片、金属导轨的 `draw_detail.glb`，原模型不变。脚本已做 Python 语法检查，未在 Blender 内实际运行。先在独立分支中替换展示版的「引」，在相同相机、曝光与屏幕占比下对比两张图。近景更好、战斗视角却看不出提升时，只在展示界面使用精修模型。

[Godot 导入指南](https://docs.godotengine.org/en/4.5/tutorials/assets_pipeline/importing_3d_scenes/available_formats.html)　[Blender glTF 手册](https://docs.blender.org/manual/en/5.2/addons/scene_gltf2.html)　[Git 工作树](https://git-scm.com/docs/git-worktree)
