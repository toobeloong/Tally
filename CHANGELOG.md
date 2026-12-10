# Changelog

本项目遵循 [Keep a Changelog](https://keepachangelog.com/zh-CN/1.1.0/) 与[语义化版本](https://semver.org/lang/zh-CN/)。

## [Unreleased]

## [1.0.0] - 2026-12-09

首个公开发布版本。

### 功能

- 区域 → 项目 → 嵌套子项目 → 任务的层级组织
- 树状视图：区域「全部」与项目视图一致的嵌套显示，支持折叠与缩进引导线
- 列表 / 卡片双视图模式
- 标签、重复任务规则、提醒通知
- 快速录入（⌘N）与 App Intents / Shortcuts 支持
- 统计视图与三套预设主题（经典 / 商务 / 深色）
- JSON / CSV / Markdown 导出，JSON 导入（合并 / 替换），重复数据清理
- 每小时 / 每天 / 每周定时自动备份
- 可选 iCloud 同步（CloudKit），未启用时纯本地运行
- macOS 与 iOS 双平台支持

### 工程

- XcodeGen 工程定义，开箱即构建（无需开发者账号）
- GitHub Actions CI：macOS 构建 + iOS 模拟器构建 + 单元测试
- 自动发布流水线：标签触发 universal macOS 产物构建与 GitHub Release 发布

[Unreleased]: https://github.com/toobeloong/Tally/compare/v1.0.0...HEAD
[1.0.0]: https://github.com/toobeloong/Tally/releases/tag/v1.0.0
