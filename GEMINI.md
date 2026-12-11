# 武侠回合制战棋 RPG 项目规范（GEMINI.md）

> 本文档为 `D:\megame` 项目的核心开发规范与架构契约，所有后续迭代与 AI 协作开发均需严格遵守。

## 一、项目定位

- **游戏类型**：武侠回合制战棋 RPG
- **美术方向**：参考《侠客风云传》的水墨国风手绘质感（手绘立绘 + 2.5D/3D 水墨立体场景）。前期 MVP 阶段使用纯 3D 白模 / 语义色块验证核心玩法与手感，美术资产后续无痛替换。
- **流程与叙事**：参考《逸剑风云决》，包含贯穿始终的主线剧情，节点间开放自由探索与支线抉择，驱动多路线与多结局。
- **引擎与技术栈**：
  - 引擎：Godot 4.7（Standard 标准版）
  - 脚本语言：强类型 GDScript（Strict Typed GDScript）
  - 渲染器：Forward+

## 二、核心战棋与内功规则

1. **六边形立体地形**（参考《三角战略》）
   - 采用 **尖顶六边形（Pointy-Top）+ 轴向坐标 `(q, r)`**，对应立方坐标 `(q, r, s)` 满足 `q + r + s = 0`。
   - 每个格子包含高度 `height`（整数层高）与地形类型 `terrain_type`（`flat` 平地、`high_ground` 1~3 级高台、`wall` 墙体、`cliff` 悬崖等）。
   - 高低差规则：高打低增伤、低打高受限；高低差影响移动与跳跃。
2. **出手顺序（CTB）**
   - 基于个人速度的行动条（Charge Time Battle），行动值先满先动。
3. **六向朝向与破防**
   - 单位行动结束后可选择 6 个标准六边形朝向之一（`0..5` 对应 `HexMath.DIRECTIONS`）。
   - 正面易招架，侧击触发破防，背击触发高额破防与要害增伤。
4. **击退 / 拉拽与地形互动**
   - 位移撞墙或撞击其他单位时触发额外碰撞伤害与眩晕。
   - 击落高台或悬崖按高度差结算坠落伤害。
5. **轻功越障**
   - 按单位移动力与最大跳跃高度差（及轻功属性）跨越障碍、登上高台或绕后背击。
6. **内功系统（1 主 + 2 辅）**
   - 共 3 个内功槽位（1 主位 + 2 辅位，随成长解锁）。
   - 每门内功均可自由装配在主位或辅位；装在主位时强化数值或解锁专属主位效果。
   - JSON 数据结构需预留前置修习路径字段（如 `prerequisites`）。

## 三、目录结构规范

```text
D:\megame\
├── GEMINI.md                      # 本项目总规范与架构约定
├── .gitignore                     # Git 忽略规则（忽略 .godot 缓存与引擎二进制）
├── tools\                         # 本地开发工具与一键启动脚本（不进导出包）
│   ├── godot_4.7.2\               # Godot 4.7.2-stable 引擎本体
│   ├── open_editor.bat            # 一键打开 Godot 编辑器
│   ├── run_game.bat               # 一键直接运行主场景（等效 F5）
│   └── validate_project.ps1       # 无头导入与编译自检脚本
├── docs\                          # 策划案、数值表、系统设计与迭代记录
├── art_raw\                       # 本地 AI 绘图原稿与参考图（不进导出包）
│   ├── portraits\                 # 角色立绘原稿
│   ├── environments\              # 水墨场景与地形参考原稿
│   └── ui\                        # UI 界面原稿
└── project\                       # Godot 4 工程根目录
    ├── project.godot              # Godot 工程配置（Forward+，主场景配置）
    ├── icon.svg                   # 工程图标
    ├── data\                      # 所有外部数据 JSON（严格按领域分目录）
    │   ├── terrains\              # 地形规则与配色（terrains.json）
    │   ├── maps\                  # 战棋地图数据（map_mvp1_test.json）
    │   ├── units\                 # 角色面板数据（Step 2 起启用）
    │   ├── skills\                # 外功招式数据（Step 3~4 起启用）
    │   └── inner_arts\            # 内功心法主/辅位数据（Step 5 起启用）
    ├── scripts\
    │   ├── core\                  # 纯逻辑层（无场景节点依赖，便于单元测试与复用）
    │   │   ├── hex\               # 六边形数学、地块与地图数据加载
    │   │   └── combat\            # CTB、寻路、朝向破防、击退与内功结算（Step 2~5）
    │   └── battle\                # 表现层、镜头、输入交互与战斗场景控制器
    │       ├── map\               # 3D 网格生成与六边形地图渲染
    │       ├── units\             # 角色 3D 白模表现与移动动画（后续美术资产替换入口）
    │       ├── camera\            # 战术 3D 镜头控制
    │       └── scene\             # 战斗场景主控脚本
    ├── scenes\                    # .tscn 场景文件（按模块分类）
    │   └── battle\                # 战棋战斗主场景（battle_map.tscn）
    └── assets\                    # 游戏内正式资源（materials/shaders/models/textures/ui/audio）
```

## 四、开发红线与工程规范

1. **严格数据驱动**：
   - 所有地图布局、地形属性、角色面板、外功招式、内功主/辅效果必须放在 `project/data/` 下的 JSON 文件中。
   - 禁止在 GDScript 业务代码中硬编码战斗数值或写死地图格子排布。
2. **逻辑与表现彻底解耦**：
   - `scripts/core/` 下仅放纯数据模型与纯逻辑类（继承 `RefCounted`），不得依赖 `Node3D`、`MeshInstance3D`、`Camera3D` 等渲染节点。
   - 六边形数学、高低差 A* 寻路、CTB 速度条、朝向/破防、击退/碰撞/坠落结算均归属 `scripts/core/`。
   - `scripts/battle/` 负责读取核心层数据、生成 3D 表现、响应鼠标键盘输入与驱动 UI 展示。
3. **强类型 GDScript**：
   - 所有成员变量、局部变量（除显而易见的字面量外建议显式标注）、函数参数、函数返回值均必须显式声明类型（如 `var height: int = 0`、`func get_tile(coord: Vector2i) -> HexTileData:`）。
   - 数组使用类型化数组（如 `Array[Vector2i]`、`Array[HexTileData]`）。
   - 对 JSON 解析出的 `Dictionary` 取值时，使用显式类型转换（`int(...)`、`float(...)`、`String(...)`、`bool(...)`），避免动态类型穿透。
4. **小步可运行**：
   - 每个 MVP Step 完成后必须保证在 Godot 4 中打开 `D:\megame\project\project.godot` 并按 **F5** 可直接运行且无报错。

## 五、坐标与空间约定（Step 1 起冻结）

- **六边形朝向**：尖顶六边形（Pointy-Top），外接圆半径 `HexMath.HEX_RADIUS = 1.0` 米。
- **轴向坐标 `(q, r)` 转 3D 世界坐标 `(x, y, z)`**：
  - `x = HEX_RADIUS * sqrt(3.0) * (float(q) + float(r) * 0.5)`
  - `z = HEX_RADIUS * 1.5 * float(r)`
  - `y = float(height) * HexMath.HEIGHT_STEP`（`HEIGHT_STEP = 0.45` 米，表示每 1 级高度差对应的实际抬升高度）
- **六向顺序（顺时针，俯视 XZ 平面）**：
  - `0`: 东 `(+1, 0)`
  - `1`: 东南 `(0, +1)`
  - `2`: 西南 `(-1, +1)`
  - `3`: 西 `(-1, 0)`
  - `4`: 西北 `(0, -1)`
  - `5`: 东北 `(+1, -1)`
- **10x10 偏移矩形映射**：地图 JSON 中使用标准偶行/奇行右移（`odd-r`）矩形生成 10x10 战棋盘面，再转换为标准轴向坐标 `(q, r)` 存储，确保棋盘在视觉上规整对称且底层算法完全统一使用轴向坐标。

## 六、MVP 1 分步路线图

- [x] **Step 1**：10x10 六边形高低差立体白模地图（JSON 驱动，含平地 / 1~3 级高台 / 墙体 / 悬崖）+ 鼠标悬停高亮 + 镜头旋转缩放平移。
- [x] **Step 2**：生成 2v2 白模单位 + 个人速度条（CTB）+ 高低差移动范围高亮与轻功越障。
- [x] **Step 3**：六向朝向选择 + 基础攻击 + 正面 / 侧击 / 背击破防判定与伤害飘字。
- [x] **Step 4**：击退掌法与拉拽招式 + 撞墙碰撞 / 眩晕 + 高台坠落伤害。
- [x] **Step 5**：1 主 2 辅内功切换演示（4 门测试内功，验证主位与辅位效果差异）。

## 七、2.5D 手绘纵向长卷探索模式（`explore_scroll.tscn`）

- **数据层（`project/scripts/core/explore/scroll_map_data.gd`）**：
  - `ScrollMapData`（继承 `RefCounted`，零场景节点依赖）解析 `project/data/maps/scroll_maps.json` 中的纵向长卷配置（`design_size`、`walk_polygons`、`water_polygons`、`occluders`、`lanterns`、`portals`、`encounters`）。
  - 所有几何坐标采用归一化 `[0.0, 1.0]` 存储，提供 `is_point_walkable`、`slide_move` 与 `find_triggered_portal` 等纯数学判定方法。
- **2D 着色器（`project/assets/shaders/`）**：
  - `scroll_water_2d.gdshader`：在溪流多边形上叠加微幅正弦波纹与碧/暖白流光细纹，保留手绘厚涂笔触。
  - `tilt_shift_dof_2d.gdshader`：基于 `hint_screen_texture` 对屏幕顶部约 11% 与底部约 9% 做柔和移轴景深模糊，中间主视野保持锐利，支持 HUD 一键开关。
- **表现与交互层（`project/scenes/explore/explore_scroll.tscn` + `project/scripts/explore/scroll_explore_scene.gd` + `scroll_actor_2d.gd`）**：
  - **多层与原生 Y-Sort 遮挡**：`MapSprite` 底图 → `WaterRoot` 动态溪水 → `YSortRoot`（`y_sort_enabled = true`：前景屋檐/桥栏/古松 `Polygon2D` 切片以 `threshold_y` 定位并复用原图 `texture_offset`，与四向手绘角色队伍和遇敌 NPC 自然遮挡）→ `AtmosphereRoot`（灯笼加法呼吸光晕 + 落叶 `CPUParticles2D`）。
  - **操作与联动**：`WASD`/方向键八向移动、`Shift` 轻功疾行、鼠标左键点击可行走区移动（金色涟漪提示）、同伴按足迹队列平滑跟随、山门传送门 0.35s 水墨淡入淡出无缝切图、`Tab` 切换领队、`C`/`I` 呼出全屏 `MenuHub`、`F` 遇敌切入 `battle_map.tscn`。
  - 原有 3D 探索场景 `project/scenes/explore/explore_forest.tscn` 完整保留，当前默认主场景为 `res://scenes/explore/explore_scroll.tscn`。
