# Glyph Siege | 汉字机甲生存战原型

目前可以运行两个 3D 观察视角。战斗、AI 与胜负是本轮待开发任务。模型、场景及演示代码均为原创。

![三台机体](preview.png)

## 先看样片

用 Godot 4.5.2 导入 `game/project.godot`，按 F5。空格开始或停止旋转，Tab 切换展台与 40 台敌机的静态战场，Esc 退出。展示用独立笔画和多材质，量产前按同一材质合并敌人的静态网格。战场用于校验字形与构图，尚未测 Windows 帧率。

![静态战斗视角](field.png)

## 两天冲刺

两人每天各投入 8 小时，H+ 是两人同步工作的累计时间，不叠加人时。第 3 人有空时接测试、特效和压测。独自开三路时先做 A1、A2、B1，再轮换 A3、B3、B2，预计 3 天。以团队已能打包为前提。

| 时间 | 合并目标 | 验收 |
|---|---|---|
| H+0 至 0.5 | 同一基线与目录边界 | 确认 Windows 测试机、Godot 版本和导出模板。分发任务卡。 |
| H+2 | 空包 | Windows 电脑无需编辑器即可运行。 |
| H+4 | 首次战斗 | 移动、射击、杀敌、阵亡和重开。 |
| H+6 | 弓变引 | 第 8 杀或第 45 秒先到者触发，右侧加竖轨，每第三箭贯穿。 |
| H+8 | 60 秒试玩 | 实测两种结局，保留可回退的包。 |
| H+10 | 180 秒试玩 | 三段敌潮。若延误先撤三选一，再撤冲刺敌人。 |
| H+12 | 功能冻结 | 3 人中至少 2 人能读出字形和改装效果。目标机 1080p、60 敌、30 秒均帧目标 55。必要时降到 40 敌并记录实测。 |
| H+16 | Windows x64 包 | 5 次重开无残留，第二台电脑解压跑完一局。附上操作、配置、已知问题。 |

## 并行开工

1. 把整个文件夹作为独立项目。先建立团队共用的初始提交。基线不含远程地址或身份配置。
2. 读 [接口约定](docs/CONTRACT.md)，每个会话在自己的工作树中打开仓库根目录。把 [任务卡](docs/briefs/) 中一个文件的全文交给一个会话。工具分配可换。进入第一轮后仅 A1 修改主场景和项目配置。
3. 两个人分两台电脑时，分别在同一提交运行 `sh tools/lanes.sh A` 和 `sh tools/lanes.sh B`。第三人可运行 `sh tools/lanes.sh C`。一台电脑开六路用 `sh tools/lanes.sh AB`。脚本只创建本地分支和相邻目录，不会登录、推送或启动任何 AI 工具。
4. 各路在自己的目录用假对象测试，交付改动范围、接口、测试证据和剩余问题。先合 A2、B1、A3、B3，再合 B2。A1 接线。积压超过两项时先测合并版本，保留最近可运行的提交。
5. 首版不排联机、完整五行、多机体选角、复杂守核和局外成长。[开发日志与取舍](docs/RESEARCH.md) 记录来源与原因。

## Blender 后续精修

直接在 Blender 里通过 glTF 2.0 导入 `game/glyph/models/` 中的 `bow.glb`、`draw.glb` 和 `maw.glb`，对应弓、引、口。文件中的笔画与关节按对象分开。游戏复用 GLB，保留源文件在游戏目录之外。

安装 Blender 后，可在仓库根目录单独启动后台进程，执行下面的 macOS 命令。脚本只用 Blender 内置的 bpy，目标版本为 Blender 4.5 LTS 或更新的兼容版本。

```sh
/Applications/Blender.app/Contents/MacOS/Blender --background --factory-startup --python-exit-code 1 --python blender/prepare_glyphs.py
```

脚本会在 `blender/build_时间戳/` 生成可编辑的 `glyphs.blend` 和带侧甲、散热片、金属导轨的 `draw_detail.glb`，原模型不变。脚本已做 Python 语法检查，未在 Blender 内实际运行。先在独立分支中替换展示版的「引」，在相同相机、曝光与屏幕占比下对比两张图。近景更好、战斗视角却看不出提升时，只在展示界面使用精修模型。

[Godot 导入指南](https://docs.godotengine.org/en/4.5/tutorials/assets_pipeline/importing_3d_scenes/available_formats.html)　[Blender glTF 手册](https://docs.blender.org/manual/en/5.2/addons/scene_gltf2.html)　[Git 工作树](https://git-scm.com/docs/git-worktree)
