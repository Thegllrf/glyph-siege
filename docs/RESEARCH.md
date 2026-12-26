# 参考日志和取舍

按公开简介、评论和实机片段抽查。以下时间为视频位置。各条的末段为本轮计划。

## [作者合集](https://space.bilibili.com/23884271/lists/9320981?type=season)

合集，_仁熙_。独立游戏《漢字機甲》开发日志合集，共 5 条，包括 4 期日志和 1 条模型展示。

区分实机玩法与模型展示。只取战斗机制作为题材参考，设计独立的机体和场景。

## [日志 01](https://www.bilibili.com/video/BV1F1j96FEFF/)

2026 年 6 月，约 00:56。初版能看到玩家在斜视场地走位，发光的字形敌人密集追击，上方有回合计时。

优先验证移动、火力、敌潮是否配合。先用一个无障碍场地。

## [日志 02 和评论](https://www.bilibili.com/video/BV1n1Ym6XExH/)

2026 年 9 月，02:21、05:06。第二回合的追击和第三回合的围堵形成不同压力。作者回复提及俯角过大会遮住汉字正面。

固定斜视镜头，让机体正面朝向镜头，炮口单独转。D1 先在运动中测试辨字。

## [日志 03](https://www.bilibili.com/video/BV1uYWA6DEAe/)

2026 年 10 月，02:57、04:46。简介列出新增武器、特效、小怪和精英。实机有成片能量攻击与地面提示。

首包只留一种主武器。以每第三发贯穿产生变化，弹道亮度不能盖住敌人。

## [3D 单位展示](https://www.bilibili.com/video/BV1zmS8zxEuU/)

2026 年 12 月，约 00:05、03:15。展台上能看见有厚度的笔画。正侧面变化时，笔画会互相遮挡。

用原创硬表面笔画搭机体，横竖承担结构或武器功能。暂缓机库和全套模型。

## [日志 04](https://www.bilibili.com/video/BV14YSuzLEeB/)

2026 年 12 月，00:06、11:48、17:08。可选择車、馬、炮，分别展示激光、连射、聚能。画面可见五行切换、分回合战斗和核心受袭提示。

新版本范围更大。把多机体、五行和守核放到后续冲刺。先试一局能否让人主动再开。

## [Epic 性能统计](https://dev.epicgames.com/documentation/unreal-engine/stat-commands-in-unreal-engine?lang=en-US)

引擎推断，日志 04 右侧。调试栏的 Frame、Game、Draw、RHIT、GPU 等与 Epic 的 stat unit 说明吻合。选机画面另有 GAS 字样。

高度疑似使用 Unreal Engine。公开片段未确认具体版本。首包由谁最能快速打包来决定引擎。

## [项目导出说明](https://docs.godotengine.org/en/4.5/tutorials/export/exporting_projects.html)

导出准备，Godot 4.5。本机有 Godot 4.5.2，检查时默认导出模板目录为空。官方文档说明打包需要导出模板。

在指定打包机准备匹配模板，设 Windows Desktop 预设。H+2 前让队友冷启动空包。

## [Windows 导出](https://docs.godotengine.org/en/4.5/tutorials/export/exporting_for_windows.html)

交付检查，Windows。官方文档列出 Windows 可执行文件及项目数据的打包方式。

压缩整个导出文件夹。确认独立 PCK 随包分发或已内嵌。测试机无需安装编辑器。

## [Godot 模型导入](https://docs.godotengine.org/en/4.5/tutorials/assets_pipeline/importing_3d_scenes/available_formats.html)

模型管线，Godot 4.5。Godot 支持导入 glTF 2.0。二进制 GLB 可把网格与贴图放在一个文件里。

B2 直接接入已有的三个模型。后续将 Blender 源文件放在游戏项目外，按角色导出 GLB。

## [Blender glTF 手册](https://docs.blender.org/manual/en/5.2/addons/scene_gltf2.html)

精修测试，Blender。glTF 支持金属度、粗糙度和自发光等材质属性。复杂节点效果仍需回引擎核实。

只精修一台「引」。在相同摄像机、曝光和显示尺寸下对比。战斗距离看不出区别时保留简版。
