# 《汉字机甲》并行协作

每个 worker 先把认领推到 GitHub，确认成功后再写代码。交付能评审的改动就开 PR，继续修改时向同一分支推送。CC、Codex、AGY 和人工开发者都用这套流程。一个人开多个会话时，分别给它们起唯一的 worker 名称。

## 1. 先认领

在仓库根目录用 Python 3.9+ 和 Git 操作。[在线认领表](https://github.com/Thegllrf/glyph-siege/blob/swarm/claims/claims.json) 是独立分支。开发分支从最新的目标分支拉出，每个独立任务用一个工作树。先确认 `origin` 指向 `Thegllrf/glyph-siege`，`gh api user --jq .login` 返回预期的 GitHub 账号。

```sh
git fetch origin
git worktree add -b feat/laser-tuning ../laser-tuning origin/main
cd ../laser-tuning
python3 tools/claim.py list
python3 tools/claim.py claim R3-LASER codex-02 game/shot
```

- 最后一行成功打印 `OK claim` 才能编辑。它会立即提交并推送任务 ID、worker 名、开发分支、UTC 时间及路径到 `swarm/claims`，不碰当前工作树或暂存区。不要向认领分支提产品 PR。
- 一次列出所有要写的目录和文件，可追加多个路径。目录包含子目录。相同 ID、相同路径、父子路径都互斥，比较忽略大小写。增加范围时先用补充 ID 认领新路径。只读依赖不用认领。
- 两人同时抢占时，普通快进推送只接受一条更新。失败方重新读取，冲突时报告已有负责人。断网、认证失败或竞争重试用尽时先停写，执行 `list` 核对结果。登记表依赖大家使用脚本，无法阻止绕过脚本直接编辑。
- 共享工作树仅用于紧耦合改动。集成人可以代没有远端权限的 worker 逐项登记，各 worker 只修改自己的范围。由一位集成人操作暂存区、统一提交和开 PR。主场景和项目配置同时只交给一人。

## 2. 同步代码并提 PR

测试已有可检查的结果就推自己的分支。跨模块未接完时先开 Draft PR 标明依赖。之后每个可验证的节点都提交并推送，更新 PR 正文里的进展、测试和剩余问题。不要在本地攒到冲刺结束，也不要直推 main 或强推共享分支。

```sh
git diff --check
git add -- game/shot
git diff --cached --stat
git commit -m "feat(shot): 调整光束命中范围"
git push -u origin HEAD
gh pr create --repo Thegllrf/glyph-siege --base main --head feat/laser-tuning --draft
```

同一任务只维护一个打开的 PR。提交时附上认领 ID、可复现步骤、检查结果、未验证的平台以及必要的画面证据。PR 就绪后用 `gh pr ready`。依赖未合入的 PR 时以其分支为基线，在正文标注顺序，上游合并后核对目标分支与差异。提交源码、可编辑资产和导入元数据，排除缓存、凭据、本地导出包。

项目负责人已授权合并时，提交者负责把自己的 PR 合完。先核对目标分支、最新提交、冲突和检查结果，按依赖顺序合并，再确认改动已进入 main。只合自己负责的 PR，保留仍被其他任务依赖的分支。若有必须通过的检查或评审，等待完成并处理反馈。合并后拉取最新主线复测，再释放认领。

## 3. 释放与交接

PR 合并或决定放弃任务时，原 worker 在登记分支对应的工作树里释放认领，再移除工作树。评审期间保留认领。更换 worker 时由原负责人释放，接手者重新认领成功后开始。记录不会按时间自动过期。会话异常中断时先核对 PR 和未推提交，确认原 worker 停写后，集成人在同名本地分支用登记的 worker 名释放并在 PR 留下交接记录。

```sh
python3 tools/claim.py release R3-LASER codex-02
python3 tools/claim.py list
```

只允许快进更新认领表。不要删除或强推该分支。分支名和 worker 名用于防误操作，权限由私有仓库管理。改登记脚本后执行 `python3 tools/test_claim.py`，它用临时本地远端测试两个 worker 的并发竞争。

## 4. 机体与敌人的设计约定

先看[当前版本调研与分工](ART.md)，再查阅[早期调研记录](RESEARCH.md)。设计新单位先说清玩家要怎么走位、何时攻击、怎么识别危险，再做原创字形、轮廓、武器和动作。不要直接搬用视频中的模型、界面或关卡。

| 战斗分工 | 本项目的实现方向 | PR 要验证的内容 |
|---|---|---|
| 连射、直线激光、聚能攻击 | 馬四发连射、車发射多束激光、炮远距离引爆 | 同一波敌人下能看出攻击节奏和命中范围的差别 |
| 追击、突进、重装精英 | 尸追击、刀亮线后突进、死承受多次命中 | 用斜视镜头看得清字，密集时仍能识别预警 |
| 模型精修 | 先在 Godot 里校验战斗视角，必要时用 Blender 拆装甲和关节 | 比较同机位截图和帧率，避免近景细节遮挡笔画 |


## 5. 五行联调

先确认最新主线的版本。使用 `game/stock` 管理战场令牌，`game/phases` 负责法阵与资源栏，`game/workshop` 只显示报价并发出交易请求。`game/core/drive/forge.gd` 统一结算资源、技能、货币和时效。切换视角用 F，C 留给水。修改任一项前照常认领，提交时用 `game/core/tests/test_economy.gd` 回归实际按键、预算、护盾和重开。

并行研究请在 PR 中区分视频中可直接观察的行为、尚未证实的推断和本项目的设计。原型阶段的任务卡和压测报告保留其当时的机体名称，不能据此恢复旧选机。
