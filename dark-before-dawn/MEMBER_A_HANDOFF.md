# 成员甲交接说明

## 已完成

- T1：剑、斧、铁砧和弓使用鼠标方向自动攻击；鼠标没有有效方向时回退到最近敌人方向。
- T1：`ArenaTimeManager` 保留旧的 `arena_difficulty_increased`，并新增 `dawn_progress(progress)`、`minute_elapsed(minute)` 与 `dawn_reached` 信号。
- T1：顶部 HUD 由单纯计时改为计时加黎明进度条。
- T7：每个整分钟生成一只精英敌人，拥有更高生命和速度。
- T7：黎明时生成终局 Boss「蚀雾使·赫岚」；击败 Boss 后调用既有结算界面。

## 对其他成员的接口

- 丙可以订阅 `EnemyManager.boss_reveal_requested(localization_key)`，当前发送的 key 是 `boss.heran.reveal`，用于显示真相揭示文案并播放对应音效或音乐。
- 丙可以订阅 `EnemyManager.boss_spawned(boss)`，用于触发 Boss 登场音效、镜头或视觉演出。
- 乙可以订阅 `ArenaTimeManager.minute_elapsed(minute)` 和 `ArenaTimeManager.dawn_reached`，不需要修改 `arena_time_manager.gd`；Boss 奖励仍待乙的 weapon/passive 数据 schema 接入。
- 新增 UI 文案没有直接写入场景。进度条标题和 Boss 揭示文案应由丙在集中字符串表中登记并显示。

## 文件归属

成员甲修改的重点文件：`scenes/manager/arena_time_manager.gd`、`scenes/manager/enemy_manager.gd`、`scenes/ability/` 下武器控制器，以及 `scenes/ui/arena_time_ui.*` 的进度条节点。
