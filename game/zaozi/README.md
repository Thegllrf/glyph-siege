# 造字（试玩）

自动对战的小模式：在字铺买偏旁部首，摆在田字格纸上拼成汉字，汉字自己上场打。先胜 10 场完成，输满 5 场结束。
标题画面的「造字」（或按 4）进入。这是用来看好不好玩的粗糙版本，画面从简。

## 规则

**字铺。** 每回合发钱（`run.gd` 的 `INCOME`），5 个货位。换一批前三次各 1 文，之后各 2 文；货可以留住；卖掉拿回一半，单数进一。
新货的第一格总能和你已有的部件拼成字；手上什么都没有时，前两格能互相拼成字。贵的部件从后面的回合开始出现（`words.gd` 的 `FROM` 和 `CHANCES`）。

**纸。** 横 5 格、竖 4 格，另有 6 个备用位。位置决定成什么字：木左木右是林，口上木下是呆，木上口下是杏。
囗和门是方框，把部件放进框的那一格里：囗里放木是困。三个部件的字分两行，多数是一个在上、两个在下（森、众、霖），焚是两个在上、一个在下；单独的那个对着另外两个中的任意一个都行。
一个部件只属于一个字。先认三个部件的字，再从上到下、从左到右认，左右结构先于上下结构（`board.gd` 的 `units()`）。
没拼成字的部件按五行给一点小好处。

**五行。** 字和部件都有五行，用 `wuxing/wuxing.gd` 的生克。相邻的字相生，被生的一方出手快 12%，最多算三个。
一方花钱最多的那一行是主行，克主行的字多打 30%。开打前双方的纸和主行都看得见。

**对阵。** 双方各有一个太极核心，字按各自的间隔自动出手，没有血量，只会被定住。30 秒起阴阳失衡，双方核心每秒掉血，越掉越快；最多打 60 秒。
核心的血随回合增加（`fight.gd` 的 `health()`）。

## 文件

| 文件 | 内容 |
| --- | --- |
| `words.gd` | 19 个部件、31 个字的全部数据：结构、五行、间隔、效果、说明 |
| `board.gd` | 纸：认字、提示、阵型码 |
| `fight.gd` | 战斗。只有整数和自己的骰子，两张纸、回合、种子相同，结果就相同；返回事件表 |
| `run.gd` | 一局：钱、货、备用位、胜负、下一个对手；也管没打完的那一局，存在 `user://zaozi_run.json`，铺子里每动一下存一次（`last/slot.gd`） |
| `rivals.gd` | 每回合 5 个对手的阵型，由脚本生成，不要手改 |
| `book.gd` | 字典里已经拼出过的字，存在 `user://zaozi.json` |
| `zaozi.gd` `.tscn` | 场景，在各页之间切换 |
| `shop.gd` `duel.gd` `field.gd` `codex.gd` `finish.gd` `ask.gd` | 字铺、对阵的字幕、对阵的立体画面、字典、结束、确认离开 |
| `paper.gd` | 各页共用的纸、按钮和字格 |

阵型码是一行文字，例如 `字1:木口3/5/2囗[木]1/5`：四行用 `/` 隔开，数字是空格数，`囗[木]` 是框里有木。
`Board.from_text()` 遇到不合格的文字返回 `null`。交换阵型还没有做。

`pictures/` 是给 PR 看的截图，有 `.gdignore`，不会进游戏。

## 改数字以后

改了 `words.gd`、`fight.gd` 或 `run.gd` 里的规则，对手要重新生成（步骤写在 `tests/make_rivals.gd` 开头），再让机器人打一遍：

```sh
godot --headless --path game -s res://zaozi/tests/play_runs.gd -- runs=50 from=1
godot --headless --path game -s res://zaozi/tests/test_zaozi.gd
godot --headless --path game -s res://zaozi/tests/test_zaozi_pages.gd
```

各页的图片：

```sh
xvfb-run -s "-screen 0 1600x900x24" godot --rendering-method gl_compatibility --fixed-fps 60 --resolution 1600x900 \
  --path game -s res://zaozi/tests/preview_zaozi.gd -- 一个空文件夹
```

两种字体里都没有「垚」，所以三个土不成字，用两个土的「圭」和三个石的「磊」。加新字以前先看 `fonts/test_fonts.gd`。
