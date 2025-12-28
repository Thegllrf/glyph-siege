# 世界榜单的服务端

一个 Cloudflare Worker 加一个 D1 数据库，免费套餐就够。地址 `https://board.renxijituan.com/api/board`，三张榜：守核挑战 `siege`、边走边写 `write`、一字长蛇 `train`。

游戏在玩家自己的设备上运行，成绩无法证明真假。服务端只拒绝不可能的数值。
只存昵称和成绩。玩家的密钥只存哈希。不存网络地址：限制次数用的是「地址 + 日期 + 随机盐」的哈希，盐和计数第二天删掉。

| 文件 | 内容 |
| --- | --- |
| `worker.mjs` | 整个服务，一个文件，直接贴进网页编辑器 |
| `schema.sql` | 数据表，可以重复执行 |
| `test.mjs` | `node --test server/board/test.mjs`（Node 22.13 以上） |
| `local.mjs` | 本机试用：`node server/board/local.mjs --port=8788 --free --fill=30`，数据在内存里，关掉就没了 |
| `d1.mjs` | 测试和本机试用时代替 D1 |

## 名次

- 守核挑战：先比难度，再比守住的回合、击破数，最后比用时，短的在前。
- 边走边写、一字长蛇：赢的在前，用时短的在前，用时相同比击破数。没赢的比到了第几阵，再比击破数。边走边写只要及时击倒「死」，用时都是 155 秒，所以主要看击破数。
- 完全相同就并列。每人每张榜只留最好的一次。

## 上线（在 Cloudflare 网页上手工做）

前提：`renxijituan.com` 的 DNS 在这个 Cloudflare 账号里。按钮的名字可能略有不同。

1. **数据库**：Storage & Databases → D1 → Create，名字 `hanzi-board`。
2. **数据表**：打开它的 Console，贴入 `schema.sql` 的全部内容，执行。报错就从上到下一条一条贴。再执行 `SELECT * FROM totals;`，应当有三行，都是 0。
3. **Worker**：Workers & Pages → Create → 从 Hello World 开始，名字 `hanzi-board`，Deploy。再点 Edit code，全部删掉，贴入 `worker.mjs`，Deploy。
4. **绑定**：Worker 的 Settings → Bindings → Add → D1 database，变量名必须是 `DB`，选 `hanzi-board`，Deploy。
5. **日志**：Settings → Observability，关掉 Logs。它可能记下访问者的地址，而我们说过不存。
6. **域名**：Settings → Domains & Routes → Add → Custom domain，填 `board.renxijituan.com`。证书要等一两分钟。
7. **检查**：打开 `https://board.renxijituan.com/api/board?mode=siege`，应当看到 `{"ok":true,"mode":"siege","total":0,"rows":[]}`。看到 `"error":"server"`，就是第 2 步或第 4 步没做好。

## 撤下一行

在数据库的 Console 里先查，看清楚再删：

```sql
SELECT who, mode, name, tier, stage, kills, seconds, datetime(at, 'unixepoch') FROM results WHERE name = '名字';
DELETE FROM results WHERE who = '上面查到的 who' AND mode = 'siege';
UPDATE totals SET n = (SELECT COUNT(*) FROM results WHERE results.mode = totals.mode);
```

昵称可以重复，所以按 `who` 删，不按名字删。去掉 `AND mode = …` 就把这个人从三张榜上都撤下。榜单最多晚 15 秒更新。这个人之后还能再提交，没有封禁功能。

## 退回去

- 新版 Worker 有问题：Worker 的 Deployments 里选上一个版本，Rollback。数据不受影响。
- 整个关掉：在 Domains & Routes 里删掉 `board.renxijituan.com`。游戏照常能玩，只是看不到榜单。数据还在，加回域名就恢复。
- 全部清空：`DELETE FROM results;`，再执行上面的 `UPDATE totals …`。删了就找不回来。

## 以后要改的时候

- 名次由一个数决定，见 `worker.mjs` 的 `score()`，存在每一行里。改了算法，旧的行要重算，否则新旧不能比。
- 改了回合长度、加了机甲或难度，先看文件开头的界限和 `MECHS`：界限太紧会拒绝老实的玩家。
- 免费套餐每天大约 10 万次请求、500 万行读取、10 万行写入。超过以后，当天榜单会报「暂时连不上」，游戏不受影响。
