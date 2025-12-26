# 汉字机甲 · 战斗美术

## 0.4.0 的范围

主角采用传统象棋的「車」「馬」「炮」。[第 4 期开发日志](https://www.bilibili.com/video/BV14YSuzLEeB/?t=7) 约 00:07 的选机画面能确认三种攻击分别为多束激光、四发连射、远程聚能。开局可见低视角和云海。早期「弓 → 引」是本项目原型的自选设计，不再用于选机和升级。美术按本项目独立造型制作，不导入参考游戏的图像、模型、音频或关卡。

- 机体用完整的汉字作机械构架。战斗和机库共用同一套网格。升级后不换字，靠装甲或发射器展开来表达变化。
- 低机位能看清笔画的厚度和立面。高机位观察包围方向，切换时不改变移动轴、射程和命中判定。
- 近处的墨色金属和远处的暖色云雾分层。远景不参与碰撞，雷达把身后的普通敌机也显示出来。
- 主武器按一次齐射结算伤害。束数和曳光数是表现层参数，不按光线数量重复扣血。0.5.0 起三分钟模式改为守核 3 回合，保留快速出击和三个指定彩蛋。

## 检查路线

从标题画面依次选三台机体，分别检查机库、出生、升级、近距离开火、切换视角、被包围、暂停、选择强化和重开。机库必须能读出字，战斗中要能看清危险红线。实机截图和视频必须用正常游戏渲染路径，单独记录使用自动走位或跳段的情况。

```sh
sh tools/check.sh "$GODOT"
mkdir -p /tmp/hanzi-capture
"$GODOT" --path game --fixed-fps 60 --script res://core/tests/preview.gd -- /tmp/hanzi-capture
```


## 给并行开发者的观看索引

[仁熙主页](https://space.bilibili.com/23884271) · [日志合集](https://space.bilibili.com/23884271/lists/9320981?type=season) · [机体展示](https://www.bilibili.com/video/BV1zmS8zxEuU/) · [开发日志 04](https://www.bilibili.com/video/BV14YSuzLEeB/)

| 第 4 期时间 | 可以观察到什么 | 当前试玩版如何处理 |
|---|---|---|
| [00:07](https://www.bilibili.com/video/BV14YSuzLEeB/?t=7) | 选机和三种主要射击形式 | 三台原创分件机体，用同一组实战模型预览 |
| [00:20](https://www.bilibili.com/video/BV14YSuzLEeB/?t=20) | 低视角、立体字形、场地远景 | 墨钢棋台、山峦、塔楼、云海和双机位 |
| [00:30](https://www.bilibili.com/video/BV14YSuzLEeB/?t=30) | 战斗中可切五行，界面与脚下颜色变化 | Z X C V B 切属性，同类双收，消耗材料主动施放 |
| [03:45](https://www.bilibili.com/video/BV14YSuzLEeB/?t=225) | 清敌后出现提前结束战斗和交易的提示 | 回合满 60 秒自动结束并进入整备，未做提前结束 |
| [03:50](https://www.bilibili.com/video/BV14YSuzLEeB/?t=230) | 五种独立库存和可用货币，同一资源连续出售后报价下调 | 五种都能卖，使用自己的计量单位、价格和刷新规则 |
| [04:09](https://www.bilibili.com/video/BV14YSuzLEeB/?t=249) | 货币用于五常升级 | 工坊提供局内伤害、射速、修理三项，整备第二步另选一项升级，未做五常树 |
| [04:14](https://www.bilibili.com/video/BV14YSuzLEeB/?t=254) | 单独的部署阶段 | 整备第三步，命、援、令三选一 |
| [11:50](https://www.bilibili.com/video/BV14YSuzLEeB/?t=710) | 混合敌群与技能效果 | 战斗镜头和雷达同时校验 |
| [19:46](https://www.bilibili.com/video/BV14YSuzLEeB/?t=1186) | 角色仍有耐久，核心归零导致战败 | 核心归零或机体损毁都判负 |

一次实际交易中，水库存从 300 降到 100，余额由 673 文增加至 2 两 973 文。可以确认资源和货币分开记账，单批售价会变化。观察不足以确定完整定价公式、掉落概率、五行相克倍率或跨局继承规则。不要把推测写成原作事实。当前程序的具体实现见[大纲](OUTLINE.md)。
