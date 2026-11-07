# 暗夜幸存者（Dark Before Dawn）

Godot 4 生存类动作游戏。玩家在角斗场中生存 5 分钟，靠自动攻击、升级构筑和走位撑到黎明，击败终局 Boss「蚀雾使·赫岚」。

完整游戏工程位于本仓库的 **`dark-before-dawn/`** 子目录；设计/实现/未开发说明在 **`docs/`**。

## 快速开始

1. 安装 **Godot 4.7.x**（开发与验证使用 4.7.2.stable）
2. 用 Godot 打开 `dark-before-dawn/project.godot`
3. F5 运行

> 注意：`project.godot` 在 `dark-before-dawn/` 子目录里，不要在仓库根目录打开。

## 文档

- [游戏机制与实现文档](<docs/游戏机制与实现.md>)
  - 游戏介绍、核心循环、操作
  - 角斗场/塔镇/武器/升级/Boss/局外成长等机制
  - 各系统实现位置与关键逻辑
  - 最新版文件清单、未开发板块、已知问题、测试清单

## 操作

| 操作 | 输入 |
|---|---|
| 移动 | `W / A / S / D` |
| 瞄准 / 挥剑落点 | 鼠标 |
| 冲刺 | `Space` |
| 暂停 | `Esc` / `P`（角斗场） |
| 管理员 | 战斗内 `F10`，密码 `darkdawn` |

## 最新版本内容

- **角斗场边界修复**：从 TileMap 碰撞瓦片计算围墙内侧矩形，Boss 跳跃/入场/冲撞/召唤小怪、普通刷怪都会被夹回场内；Boss 不会再被物理挤到墙外，小怪也不会卡在场外。
- **角斗场黄昏化**：琥珀地面、青灰石墙、屏幕暗角、暖色尘埃、中央仪式圆环。
- **塔镇夜市化**：冷青石板、暖橙摊位光、暗红金边地毯、青绿萤火虫；关闭原青光灯叠色。
- **文档与资源整理**：游戏机制/实现/未开发文档、改动前后截图、最新版运行清单。

角斗场（改动后）：

![角斗场](docs/images/arena_after.png)

塔镇（改动后）：

![塔镇](docs/images/town_after.png)

改动前后对比见 [docs/images](docs/images)。

## 项目结构

```text
dark-before-dawn/                 # 仓库根（本文）
├─ README.md
├─ docs/                          # 游戏文档与截图
│  ├─ 游戏机制与实现.md
│  └─ images/
└─ dark-before-dawn/              # Godot 游戏工程
   ├─ project.godot
   ├─ scenes/                     # 场景、管理器和游戏节点
   ├─ resources/                  # 升级、职业、主题、TileSet
   ├─ assets/                     # 像素图、音频、特效、着色器
   ├─ scripts/                    # WeightedTable、ArenaBounds
   ├─ shaders/                    # 光柱/剪影等着色器
   ├─ tools/gen_bgm.py            # 开发期 BGM 生成工具（非运行时）
   ├─ export_presets.cfg          # Windows / Web 导出预设
   └─ MEMBER_A_HANDOFF.md         # 早期交接说明（历史文档）
```

运行所需最小内容：`project.godot`、`scenes/`、`resources/`、`assets/`、`scripts/`、`shaders/`、`icon.*`、`default_bus_layout.tres`。`.godot/` 是编辑器导入缓存，不提交；`builds/` 是导出产物，不提交。

## 管理员测试模式

- 进入战斗后按 **F10**，输入密码 `darkdawn`
- 刷怪：史莱姆 / 法师 / 蝙蝠 / 精英 / 赫岚（每次 1/5/10 只）
- 测试人偶：21 亿血、不移动
- 清空场上敌人（Boss 静默移除，不触发胜利）
- 无敌、立即升级
- 局内强化逐项编辑：每项 ± / 全部拉满 / 全部归零（自动扫描 `resources/upgrades/`）
- 只在战斗场景生效；主菜单/塔镇按 F10 无反应

详细说明见 [游戏机制与实现文档](<docs/游戏机制与实现.md>) 的“管理员模式”章节。

## 构建 / 导出

安装 Godot 4.7.x export templates 后，在编辑器的 **Project → Export** 中选择：

- `Dungeon Survivor Windows` → `../builds/DungeonSurvivor/windows/DungeonSurvivor.exe`
- `Web` → `../builds/DungeonSurvivor/web/index.html`

输出实际落在仓库根的 `builds/` 下。

## 分支与远程

- 主分支：`main`
- 远程：`https://github.com/LY-999999/dark-before-dawn.git`

## 许可

代码基于 MIT 许可（原始模板作者 migalvalm），详见 `dark-before-dawn/LICENSE`。美术/音频素材的来源与授权尚未整理成清单，发布前需要补齐第三方素材 credits（见文档“未开发/已知问题”）。
