---
name: godot-ui-polish
description: >-
  Godot 4 UI craftsmanship and engineering checklist for D:\megame.
  Use when authoring .tscn UI scenes, Theme resources, StyleBoxFlat/StyleBoxTexture styles,
  and GDScript UI controllers to ensure crisp rendering, clean hierarchy, and zero warnings.
---

# Godot 4 UI 精修工程规范（godot-ui-polish）

## 一、布局与响应式契约
- 全屏页面根节点使用 `Control` + `anchors_preset = 15`（`anchor_right = 1.0`, `anchor_bottom = 1.0`），内部通过 `MarginContainer` 控制留白，避免写死像素偏移导致不同 16:9 分辨率裁切。
- 列表与背包区域使用 `ScrollContainer` + `GridContainer`（2 列宽卡，单卡有充足内边距与留白），避免文字截断和 `...` 省略号。

## 二、Theme 与 StyleBox 细节
- 所有按钮必须将 `focus` 设为 `StyleBoxEmpty`，消除引擎默认难看的蓝色虚线焦点框。
- 卡片边框严格控制在 `1px`（仅选中态可加粗左侧 `3px` 朱砂竖条或细金边），圆角克制在 `2~4px`。
- 数值对比必须使用 `RichTextLabel`（`bbcode_enabled = true`）呈现清晰的色阶对比。

## 三、贴图与字体自动接入约定
- 字体使用正式 `FontFile`（`res://assets/fonts/LXGWWenKai-Regular.ttf` / `LXGWWenKai-Medium.ttf`）。
- 贴图加载统一经由缓存辅助函数校验 `ResourceLoader.exists(path)`；当贴图路径为空或文件尚未提供时，优雅降级为宣纸留白占位，绝不报错。

## 四、验收红线
- 每次 UI 修改后必须运行 `D:\megame\tools\validate_project.ps1`，确认资产导入与无头运行 0 报错、0 警告。
