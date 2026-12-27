# Steam 商店页面草稿

2026-12-26 写成。要求见 [STEAM.md](STEAM.md) 第 3 节和第 5 节。这里的内容都没有提交到 Steam，也没有填过任何表格。

## 已经定了（2026-12-26，你定的）

| 问题 | 决定 |
|---|---|
| 名字 | **汉字机甲 出战**。图上是笔画字「汉字机甲」加一枚红印「出战」 |
| 主图 | **D1**：雨、奶奶、熙的群像，前面一台小小的車 |

## 还要你决定的事

| 问题 | 建议 |
|---|---|
| 英文名 | **Cinnabar Siege**。图上先用它占位，还没有定 |
| 简介和介绍 | 见第 2 节，改到你满意为止，最后由你自己贴进 Steam |

## 1. 名字

**「汉字机甲 出战」：没有找到同名游戏。** Steam 商店的前几页结果和网页搜索里都没有。

12 月 26 日查过两处：Steam 商店搜索（另用 Steam 社区的游戏列表核对），和一次普通网页搜索。「没有同名」只指这两处没找到，**不等于没有人在用**。没有查：商标局、App Store 和 TapTap 的站内搜索、还没公布的游戏。

**中文副标题**（已定「出战」，下面是当时的候选，留作记录）

| 候选 | 理由 | 查重 |
|---|---|---|
| 出阵 | 当时标题画面上是这枚红印。两个字，缩小了也看得清 | 没有同名。这个词很常见，三国、战国类游戏的介绍里常用 |
| 朱砂压境 | 敌方就是「朱砂军」，和英文名 Cinnabar Siege 对得上 | 没有同名 |
| 笔画成军 | 直接说出特点：笔画拼成一支军队 | 没有同名。相近的有手机游戏《画将军》，玩法不同 |
| 守核 | 主模式的名字，最老实 | 没有同名。「核」容易让人想到核武器 |
| 镇守太极 | 说清楚要守什么 | 没有同名。听起来像武术或仙侠 |

**英文名**

| 候选 | 理由 | 查重 |
|---|---|---|
| **Cinnabar Siege**（推荐） | Cinnabar 是朱砂，敌人就叫「朱砂军」。Siege 是围攻，正好是守核 | 没有同名。Steam 上有 Cinnabar Nights，未发售，是第一人称角色扮演 |
| Radical Siege | Radical 也指汉字的部首 | 没有同名。多数人只会读成「激进」，带政治味 |
| Brushsteel | 毛笔加钢铁，自造词，短 | 没有同名。念起来像拉丝钢板 |
| Strokeforged | 由笔画锻造而成 | 没有同名。stroke 在英文里也是「中风」 |
| Taiji Core | 要守的东西 | 没有同名。Steam 上有解谜游戏 Taiji（2022），容易混 |
| Glyph Siege | 现在的仓库名，意思最准，glyph 就是字形 | **按要求没有查**。想用的话先查 |

查过以后去掉的：Strokebound（itch.io 上有名字几乎一样的试作）、Ironstroke（和 Steam 上的 IRONSTRIKE 太像）、Stroke Order（笔顺，搜出来多是学写字的软件）。

**标题画面已经换掉（#125）。** 对方的标志是宋体的「漢字機甲」，下面一行 `HANZI MECHA`（日志 04，00:04）。我们原来的标题画面也是宋体名字配同一行英文，只差繁简。现在是自己画的笔画字、红印「出战」和新的英文名。炮的「远程聚能」也改成了「重炮轰城」，因为对方有一个「远距聚能」。

## 2. 文字

只写了 `main` 里已经有的东西，12 月 27 日补上了「造字」「永字八法」、手动瞄准和继续上局。没有写价格、日期、奖项、链接和别的游戏。

### 简介

官方文档只说「几百个字符」，没有写明数字。多个第三方资料说编辑器的上限是 300 个字符，贴进去时看一眼编辑器里的计数。

> 驾驶一台由汉字笔画拼成的机甲，在云海棋台上守住太极核心。敌人也是字：「刀」会冲刺，巨大的「死」一步步逼近。自动开火，也可以自己瞄准。用打仗得来的墨练「永」字八笔，越练越强。还能玩「造字」：买偏旁部首，拼成汉字，让字自己上场打。

（113 个字符）

> Pilot a war machine built from the strokes of a Chinese character and defend the Taiji core. Enemies are characters too: Blade charges, giant Death walks closer. Auto-fire or aim yourself. Practise the eight strokes of 永 for lasting power, or build characters from parts and let them fight.

（290 个字符）

### 详细介绍（中文）

方括号是 Steam 的排版标记，直接粘贴。

```text
[h2]你就是一个字[/h2]
車、馬、炮、象，四台机甲的外形就是它们的字。笔画是装甲的一部分。开局选一台，用它去打一整局。
[list]
[*][b]車[/b]：轮流挥动两把剑，剑气斩穿成列的敌人。
[*][b]馬[/b]：一次射出四道曳光，射速最快，适合对付巨大的敌人。
[*][b]炮[/b]：炮弹在远处炸开，一次清掉一片。
[*][b]象[/b]：抬脚踏地，震开身边所有敌人。走得慢，但更结实。
[/list]

[h2]敌人也是字[/h2]
朱砂军分成两路，一路追你，一路直奔核心。看清是什么字，就知道该怎么躲。
[list]
[*]「刀」亮出红线，然后冲刺。
[*]「弩」在远处瞄准，「砲」轰击地面。
[*]「冲」正面有厚甲，要绕到侧面打。
[*]巨型「死」一步一步走向核心，敌将「將」在第十回合亲自出战。
[*]偶尔会遇到「奶奶」「熙」「雨」。打破「熙」和「雨」的外甲，里面还有另一个字。
[/list]

[h2]十个回合，拼出自己的打法[/h2]
[list]
[*]每回合 30 到 60 秒。默认自动瞄准和开火，你只管走位，和决定什么时候放大招「滅」。
[*]想自己来，就按 T 换成手动瞄准：鼠标指哪打哪，按住左键开火。战斗中随时可以换回来。
[*]回合之间选强化、逛字铺。五十多种道具，不少要用别的能力来换。
[*]最多再装两件副武器：引雷针、月牙刃、箭匣，每件三级。
[*]金、木、水、火、土五种令牌，留着加属性，或者卖掉换钱。比例决定你的命格，也决定命中时的效果。
[*]买到的东西会长在机甲身上，看得见自己变强。
[*]每次进字铺都会自动存一次。关掉游戏，下次从字铺继续这一局。
[/list]

[h2]永字八法[/h2]
打完一局守核挑战就有墨，输了也有。用墨练「永」字的八笔，每笔五层，墨色一层比一层深，机甲在守核挑战里也一层比一层强。八笔都练过，开局先送一件道具，三选一。练错了可以全部退回，想要原来的难度，也可以关掉加成。

[h2]造字（试玩模式）[/h2]
换一种玩法：在字铺买偏旁部首，摆在田字格纸上拼成汉字，字自己上场打。
[list]
[*]19 个部件，能拼出 31 个字，每个字有自己的本事。
[*]摆法不同，字就不同：上木下口是「杏」，上口下木是「呆」。
[*]相邻的字五行相生，出手更快。
[*]先胜 10 场完成，输满 5 场结束。
[/list]

[h2]三块战场[/h2]
云海上的棋台、雪夜里的关城、铁水翻滚的熔炉，一种难度一块战场。打赢一种，开放下一种。守住十个回合以后，还可以继续无尽模式，会一会「龍」。

[h2]两个视角[/h2]
俯视看清包围的方向，低机位看清机甲的气势，战斗中随时切换。

[h2]关于制作[/h2]
受汉字机甲题材启发，代码和美术全部独立制作。制作时使用了 AI 工具：代码、3D 模型、特效、音乐、音效、文字、商店图片和英文翻译都有 AI 帮助，由作者挑选和检查。游戏运行时不会用 AI 生成任何内容。

单人游戏，不需要联网。用键盘操作，也支持鼠标。界面为简体中文。
```

### 详细介绍（英文）

游戏界面只有中文，所以英文介绍里写明了这一点。「支持语言」只勾简体中文。

```text
[h2]You are a character[/h2]
Chariot 車, Horse 馬, Cannon 炮 and Elephant 象: four machines, each in the shape of its own Chinese character. The strokes are part of the armour. Choose one and take it into the run.
[list]
[*][b]車 Chariot[/b] swings two swords in turn and cuts through enemies in a line.
[*][b]馬 Horse[/b] fires four tracers at once. It has the highest rate of fire and is good against giants.
[*][b]炮 Cannon[/b] drops shells far away and clears a crowd in one blast.
[*][b]象 Elephant[/b] stamps the ground and throws back everything around it. Slow, but tougher.
[/list]

[h2]So are your enemies[/h2]
The Cinnabar army splits in two: one part hunts you, the other marches on the core. Learn the shape of a character and you know how to dodge it.
[list]
[*]刀 Blade shows a red line, then charges.
[*]弩 Crossbow aims from a distance. 砲 Mortar shells the ground.
[*]冲 Ram has heavy armour in front. Hit it from the side.
[*]死 Death, a giant, walks to the core step by step. 將 the General comes in person in round ten.
[*]Now and then you meet 奶奶 Granny, 熙 Radiance or 雨 Rain. Break the armour of the last two and there is another character inside.
[/list]

[h2]Ten rounds, your own build[/h2]
[list]
[*]Rounds of 30 to 60 seconds. By default, aim and fire are automatic. You move, and you decide when to release the great strike 滅.
[*]Prefer to aim yourself? Press T, point with the mouse and hold the left button to fire. Switch back whenever you like.
[*]Between rounds, pick upgrades and visit the shop. More than fifty items, and many of them cost you something else.
[*]Mount up to two extra weapons: lightning rod, crescent blades or arrow box, with three levels each.
[*]Collect tokens of metal, wood, water, fire and earth. Keep them for their bonus or sell them. Their balance decides your fate, and what your hits do.
[*]What you buy grows on your machine, so you can see it become stronger.
[*]The game saves every time you enter the shop. Close it, and continue the same run from there.
[/list]

[h2]The eight strokes of 永[/h2]
Every siege brings you ink, even a lost one. Use it to practise 永, the character with which calligraphers learn the eight basic strokes. Each stroke has five levels. The ink gets darker with every level, and your machine gets stronger in the ten-round siege. Once you have practised all eight, each siege begins with a gift: one item out of three. You can take everything back, or switch the bonuses off.

[h2]Building characters (experimental mode)[/h2]
A different way to play: buy the parts of Chinese characters, place them on a sheet of squared paper, and the characters you form go and fight on their own.
[list]
[*]19 parts form 31 characters, and each has its own skill.
[*]Position matters: 木 above 口 makes 杏, apricot. 口 above 木 makes 呆, dazed.
[*]Neighbours whose elements feed each other act faster.
[*]Ten wins complete the run, five losses end it.
[/list]

[h2]Three battlefields[/h2]
A chessboard above the clouds, a mountain pass in the snow, a foundry full of molten iron: one for each difficulty. Win on one to open the next. After ten rounds you can go on in endless mode and meet 龍, the Dragon.

[h2]Two views[/h2]
From above you see who surrounds you. From below you see how big they are. Switch at any time.

[h2]About the making[/h2]
Inspired by the theme of Chinese character mechs. All code and art were made independently. AI tools were used: the code, 3D models, visual effects, music, sound effects, text, store images and this translation were made with their help, then selected and reviewed by the developer. The game does not generate any content with AI while it is running.

Single-player, no internet connection needed. Played with the keyboard, mouse supported. [b]The interface is in Simplified Chinese only.[/b]
```

### 标签（按顺序）

前 5 个最重要，有些商店筛选只看前 15 个，最多 20 个有用。名字是 Steam 标签表里的原文。

| | 英文 | 中文 | | 英文 | 中文 |
|---|---|---|---|---|---|
| 1 | Mechs | 机甲 | 11 | Stylized | 风格化 |
| 2 | Bullet Heaven | 逆弹幕射击 | 12 | Third Person | 第三人称 |
| 3 | Action Roguelike | 动作类 Rogue | 13 | Fast-Paced | 快节奏 |
| 4 | Arena Shooter | 竞技场射击 | 14 | Atmospheric | 氛围 |
| 5 | Robots | 机器人 | 15 | Combat | 战斗 |
| 6 | Top-Down Shooter | 俯视射击 | 16 | Replay Value | 重玩价值 |
| 7 | Mythology | 神话 | 17 | PvE | 玩家对战环境 |
| 8 | Roguelite | 轻度 Rogue | 18 | Indie | 独立 |
| 9 | Shoot 'Em Up | 清版射击 | 19 | Singleplayer | 单人 |
| 10 | 3D | 3D | 20 | Action | 动作 |

故意没用的：Base Building（没有建造）、Tower Defense（没有塔）、Chess（只有棋盘的样子，下棋的人会失望）、Zombies（「尸」是机器）。

### AI 说明

内容问卷里填这一段，选「预先生成」。它比 STEAM.md 的草稿多了商店图片和英文翻译。**每一句都要属实，请你看过再用。**

> 本作的代码、3D 模型、特效、音乐、音效和文字是在 AI 工具帮助下制作的，商店页面的图片和英文翻译也是。模型由脚本生成，音乐和音效由程序合成，由作者挑选和检查。游戏运行时不会用 AI 生成任何内容。

> The code, 3D models, visual effects, music, sound effects and text were made with the help of AI tools, and so were the store images and the English translation. Models are built by scripts, and music and sounds are synthesised by programs, then selected and reviewed by the developer. The game does not generate any content with AI while it is running.

详细介绍的「关于制作」一段把「受汉字机甲题材启发，代码和美术全部独立制作」和 AI 说明放在一起。不要只留前一句。

### 系统要求

【待测】表示没有数据，**不要把引擎的底线当成我们的要求填进去**。目前只在 M4 Pro 的 Mac 上量过帧率。

| | 最低配置（Windows） | 推荐配置（Windows） |
|---|---|---|
| 操作系统 | 【待测】，引擎的底线是 Windows 10 | 【待测】 |
| 处理器 | 【待测】 | 【待测】 |
| 内存 | 【待测】，引擎的底线是 2 GB，我们会更高 | 【待测】 |
| 显卡 | 【待测】，引擎的底线是支持 Vulkan 1.0 或 Direct3D 12 | 【待测】 |
| 存储空间 | 【待测】，看正式安装包的大小 | 【待测】 |
| 附注 | 需要键盘，支持鼠标，不支持手柄 | 同左 |

| | Minimum (Windows) | Recommended (Windows) |
|---|---|---|
| OS | [to be measured; the engine needs Windows 10] | [to be measured] |
| Processor | [to be measured] | [to be measured] |
| Memory | [to be measured] | [to be measured] |
| Graphics | [to be measured; the engine needs Vulkan 1.0 or Direct3D 12] | [to be measured] |
| Storage | [to be measured] | [to be measured] |
| Additional notes | Keyboard required, mouse supported, no controller support | Same |

## 3. 商店图片

`store/capsule.gd` 用游戏里的模型和场景直接渲染。`store/lettering.gd` 是我们自己画的 22 笔装甲字，没有用任何字体。副标题和英文名用游戏自带的 OFL 字体，换名字只改 `game/core/names.gd`。

| 构图 | 内容 | 看法 |
|---|---|---|
| A | 双剑的車在前，敌将「將」在后，红月 | 颜色对比强。两个字靠得近，要多看一眼 |
| B | 馬、車、炮、象排成一行，黄昏 | 一眼看懂有四台机甲，但比较静，没有敌人 |
| **C** | 名字分两行在左，小小的車在巨型「死」脚下，低角度 | 最能说明玩什么：一个字对付一个巨大的字。名字也最大 |
| D1 | 「雨」居中，「奶奶」在左，「熙」在右，車很小，黄昏 | 像戏台上的群像，三个字都读得出 |
| D2 | 「奶奶」和「雨」在前，「熙」在后面，夜里 | 比 D1 更大更近，但没有我方机甲 |
| **D3** | 「雨」的脸，左半完好，右半裂开、露出钢牙，红月 | 最抓眼球。但看不出这是机甲对战 |

- 各种构图的小图在 120 × 45 下都能读出「汉字机甲」。
- 对方的标志是繁体宋体、黑底、背后叠一枚印章。我们的是简体、切角的装甲板、青玉色光缝，明显不同。
- **D1 上有「熙」，提醒一次：** 对方作者的名字里有这个字，两个游戏的名字又很像，外人可能看成在讽刺。想换的话，改 `TROUPE` 一处就行。
- 「奶奶」「熙」「雨」一局各只出现一次（第 3、6、8 回合，顺序随机）。封面用了他们，截图里就要有他们，否则玩家会觉得货不对板。

```sh
G=/Applications/Godot-4.5.2.app/Contents/MacOS/Godot
"$G" --headless --path game --import   # 只需一次
"$G" --path game --resolution 480x270 -s "$PWD/store/capsule.gd" -- 输出文件夹 plan=d1 size=main,small,header,vertical,library,library_header,hero,background,logo,icon,app_icon 
```

**D1 的全部尺寸都已经能渲染**，尺寸和 STEAM.md 第 3 节的表一致。竖图用另一种站位：雨在上，奶奶和熙在两边。标志是透明 PNG。图标是車的正面近景。还要注意：

- 库·大图和页面背景没有游戏名，但机甲身上的字还在，因为机甲本身就是字。官方规定库·大图「不能有任何文字」，审核时可能被问到。真被退回，就换成只有战场的画面。
- 库·大图里三个角色比官方建议的中间 860 × 380 宽，窗口很窄时两边会被裁掉，雨始终在中间。
- 小图标脚本直接出 JPG。Mac 的 ICNS 用的还是游戏原来的图标，没有换成这一张。

## 4. 截图

`store/shots.gd` 让 `checks/play_round.gd` 的机器人真的玩一局，到了指定的回合，等画面里有足够多的敌人再拍，尺寸 1920 × 1080。没有加血、没有跳关、没有摆拍，只有走位不是人。

```sh
"$G" --path game --resolution 1920x1080 --fixed-fps 60 --disable-vsync -s "$PWD/store/shots.gd" -- --out=输出文件夹 --run=clouds --burst=3
```

| `--run` | 机甲、难度 | 场景 |
|---|---|---|
| `clouds` | 車，普通 | 标题、第 4 回合俯视大场面、巨型「死」 |
| `late` | 象，普通 | 字铺、第 8 回合敌群、长满装备的机甲、敌将「將」 |
| `rare` | 象，普通 | 熙、雨 |
| `granny` | 象，普通 | 奶奶 |
| `aim` | 炮，普通 | 手动瞄准，准星压在敌人身上，俯视和低机位各一张 |
| `snow` | 馬，困难 | 雪夜关城三张 |
| `foundry` | 炮，炼狱 | 熔炉三张 |

「造字」和「永字八法」由另一个脚本拍，约 10 秒：

```sh
"$G" --path game --resolution 1920x1080 --fixed-fps 60 -s "$PWD/store/pages.gd" -- 输出文件夹
```

- 造字：机器人从第 1 回合起自己买、自己摆，拍的是第 9 回合，20 格全满，13 个字。只是前面的战斗不放出来。
- 永字八法：**八笔的层数和剩下的墨是脚本直接设好的，不是玩出来的**。一共 40 层，练了 20 层。页面本身就是游戏里的页面。

**试拍结果（12 月 27 日，0.12.0）：** 所有场景和两个新页面都拍过，每张都看过。「雨」前面没有东西挡着了。第 1 回合太空，改成了第 4 回合。用表里的默认种子，机器人都能活到最后一张。

游戏窗口被挡住或缩小时，macOS 可能不画它。脚本会让游戏停住，等能画了再拍，不会重复拍，也不会漏拍。

- **正式的一套由你从候选里挑，不够再补拍。** 用 `--burst=3` 每个场景拍三张来挑，不满意就换 `--seed`。机器人可能中途输掉，可以先加 `--headless` 空跑几个种子。空跑和真拍的结果不完全一样，只能当参考。
- 至少交 5 张，其中至少 4 张标成「适合所有年龄」，否则有些地方不显示。标题和字铺最多各用一张，其余都用战斗。
- 游戏平时按 1600 × 900 画，再放大到窗口（`window/stretch/mode="viewport"`）。脚本改成按窗口大小画，所以截图比玩家在 1080p 屏幕上看到的更清楚。最好让游戏本身也这样画，两边才一致。

## 5. 预告片分镜

目标 56 秒，1920 × 1080，60 帧，全部是实机画面。字幕卡做中文和英文两个版本。开头不放标志，先打起来。

| 时间 | 画面 | 音乐 | 中文字幕 | 英文字幕 |
|---|---|---|---|---|
| 0–4 秒 | 低机位，車冲进敌群，剑气斩开一列 | A `start`，开战的鼓 | 无 | 无 |
| 4–8 | 机库，四台机甲各一秒，跟着鼓点切 | A `theme` | 你就是一个字 | You are a character. |
| 8–14 | 俯视，敌人从棋盘两边涌来，核心在中间 | A `theme` | 敌人也是字 | So are your enemies. |
| 14–22 | 刀冲刺、弩亮红线、砲落地、冲撞核心，各两秒 | B `battle` | 看清是什么字，就知道怎么躲 | Know the character. Know the danger. |
| 22–30 | 字铺里买副武器，下一回合它在机甲上开火。再接机甲身上长出部件 | B `calm`，再用 `rise` 转强 | 拼出自己的打法 | Make your own build. |
| 30–37 | 三块战场，云海、雪夜、熔炉，同一个动作连着切 | B `storm` | 三块战场 | Three battlefields. |
| 37–43 | 安静一秒，巨型「死」落地，低机位，車在它脚下 | C `rise`，再接 `walk` | 守住核心 | Defend the core. |
| 43–50 | 「將」登场，三个阶段各一下。放大招「滅」 | C `general`，再接 `hymn` | 无 | 无 |
| 50–56 | 笔画从四面飞来拼成「汉字机甲」，副标题和英文名亮起 | A `win` | 汉字机甲 出战 | CINNABAR SIEGE |

- 画面和音乐都用游戏里现成的，音效保留。曲名见 [配乐说明](../music/README.md)。
- 不写日期、价格、「首款」、「历时多久」。
- 结尾不放「加入愿望单」的按钮样式，Steam 不允许模仿它的界面。
- 新敌人和「雨」的四个阶段已经在游戏里，14–22 秒可以换成它们。
- 「造字」和「永字八法」没有放进来，56 秒里讲不清楚。想要的话，22–30 秒换成练一笔「永」加一场「造字」，字幕改成「一笔一画，都是战力 / Every stroke counts.」。
