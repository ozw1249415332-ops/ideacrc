---
name: wuxia-art-pipeline
description: >-
  Art asset specification and integration pipeline for D:\megame.
  Use when preparing, staging, or requesting portraits, UI textures, item icons,
  and fonts between art_raw/ and project/assets/.
---

# 武侠美术资产接入规范（wuxia-art-pipeline）

## 一、目录映射
- 原始稿件与参考图：`D:\megame\art_raw\`（`portraits/`, `ui/`, `environments/`）
- 正式进包资源：`D:\megame\project\assets\`
  - 角色立绘：`assets/textures/portraits/portrait_<id>.png|jpg`
  - 装备/物品图标：`assets/ui/icons/icon_<id>.png`
  - UI 背景与九宫格切图：`assets/ui/backgrounds/`、`assets/ui/frames/`
  - 正式字体：`assets/fonts/`

## 二、视觉统一规格（以女主「赵灵犀」为基准）
1. **角色立绘**：`3:4` 竖图，明亮清透的**宣纸浅底工笔水墨风**（底色 `#F5F2EA` 左右，无文字、无边框），放入 `units_mvp1.json` 的 `portrait_path` 字段自动生效。
2. **全屏菜单底图**：`1920×1080` 暖宣纸浅底（`#F4EFE4`）+ 极淡远山墨韵，85% 画面保持纯净留白。
3. **装备/物品图标**：`256×256` 正方形 PNG（透明底或浅宣纸底），工笔水墨手绘风格，填入 `equipment_mvp1.json` 的 `icon_path` 字段自动生效。
