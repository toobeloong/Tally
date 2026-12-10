# Tally

[![CI](https://github.com/toobeloong/Tally/actions/workflows/ci.yml/badge.svg)](https://github.com/toobeloong/Tally/actions/workflows/ci.yml)

一款 Things 3 风格的任务管理应用，使用 SwiftUI + SwiftData 构建，同时支持 macOS 与 iOS。

## 功能特性

- **层级组织**：区域（Area）→ 项目（Project）→ 子项目（无限嵌套）→ 任务
- **树状视图**：区域「全部」与项目视图一致的树状显示，支持折叠、缩进引导线、任务嵌套
- **快捷录入**：⌘N 快速添加任务
- **双视图模式**：列表 / 卡片切换
- **标签系统**：为任务打标签并按标签筛选
- **提醒通知**：基于截止日期的本地提醒
- **统计视图**：完成趋势与分布统计
- **主题系统**：三套预设主题（经典 / 商务 / 深色）
- **数据安全**：JSON / CSV / Markdown 导出、JSON 导入（合并或替换）、重复自动去重、定时自动备份
- **iCloud 同步（可选）**：通过 CloudKit 在设备间同步，未启用时纯本地运行
- **平台适配**：macOS 原生窗口与工具栏、iOS 响应式布局

## 系统要求

- macOS 15.0+ / iOS 18.0+
- Xcode 16+（Swift 6）
- [XcodeGen](https://github.com/yonaskolb/XcodeGen)（工程文件由 `project.yml` 生成）

## 安装（无需编译）

从 [Releases](https://github.com/toobeloong/Tally/releases) 下载最新的 `Tally-*.zip`：

1. 解压并将 `Tally.app` 拖入「应用程序」
2. 首次打开若提示「无法验证开发者」（应用为 ad-hoc 签名、未经 Apple 公证），右键点击 Tally.app → 打开
3. 或执行：`xattr -cr /Applications/Tally.app`

发布产物为 universal 二进制，支持 Apple Silicon 与 Intel Mac。

## 从源码构建

```bash
git clone https://github.com/toobeloong/Tally.git
cd Tally
xcodegen generate
open Tally.xcodeproj
```

选择 `Tally` scheme，macOS 或 iOS 模拟器直接运行。工程默认关闭代码签名，**无需开发者账号**即可本地构建运行。

### 命令行构建

```bash
# macOS
xcodebuild -project Tally.xcodeproj -scheme Tally -destination 'platform=macOS' build

# iOS 模拟器
xcodebuild -project Tally.xcodeproj -scheme Tally \
  -destination 'platform=iOS Simulator,name=iPhone 16' build
```

## iCloud 同步（可选）

应用默认仅本机存储。代码中不包含任何开发者敏感信息（Team ID 与 iCloud 容器均未硬编码），启用步骤：

1. 在 [Apple Developer](https://developer.apple.com) 门户创建一个 iCloud 容器：`iCloud.<你的 Bundle ID>`。默认 Bundle ID 为 `com.toobeloong.tally`，建议 fork 后改成你自己的（在 `project.yml` 中修改 `PRODUCT_BUNDLE_IDENTIFIER` 后重新 `xcodegen generate`）
2. 用你自己的 Team 签名工程（Xcode → Signing & Capabilities 选择 Team）。`Configs/Tally.iCloud.entitlements` 已在 `project.yml` 中挂载，容器名通过 `$(PRODUCT_BUNDLE_IDENTIFIER)` 自动派生，无需硬编码
3. 打开应用 → 设置 → 存储与同步 → 选择「iCloud 同步」→ 重启应用生效

说明：

- iCloud 同步需要付费 Apple Developer 账号
- 若 entitlement 不可用（未签名构建、未登录 iCloud 等），`cloudKitDatabase: .automatic` 会自动回退为仅本机存储，应用不会崩溃
- 本地数据与 iCloud 容器中的既有数据不会自动合并，切换前请先在设置中导出 JSON 备份

## 数据与备份

- 本地数据库（macOS）：`~/Library/Application Support/Tally/Tally.store`
- 设置 → 存储与同步：在「仅本机 / iCloud 同步」之间切换（重启生效）
- 设置 → 备份：可启用每小时 / 每天 / 每周自动备份，备份文件为 JSON，文件名按日期生成、同日覆盖
- 支持 JSON / CSV / Markdown 导出，JSON 导入（合并或替换模式），导入时自动去重

## 测试

```bash
xcodebuild test -project Tally.xcodeproj -scheme Tally \
  -destination 'platform=macOS' -only-testing:TallyTests
```

- 单元测试覆盖模型排序与进度、容器与持久化、完成引擎、备份调度、导入导出、去重
- `TallyUITests` 为 macOS UI 测试（运行时会启动应用实例）

## 项目结构

```
Configs/                 # iCloud entitlements（参数化，无敏感信息）
Tally/
  App/                   # 应用入口、根视图、全局状态
  Models/                # SwiftData 模型（Todo / Project / Area / Tag / ChecklistItem）
  Data/                  # 容器工厂、完成引擎、去重、演示数据
  Design/                # 设计系统与通用组件
  Features/              # 功能模块（侧边栏、任务列表、区域总览、详情、设置、统计、快捷录入…）
  Services/              # 备份、导入导出、通知、统计服务
  Intents/               # App Intents
  Resources/             # 资源目录与 App 图标
TallyTests/              # 单元测试
TallyUITests/            # UI 测试（仅 macOS）
Tools/                   # 图标生成脚本
project.yml              # XcodeGen 工程定义
```

## 技术栈

- SwiftUI + SwiftData
- Swift 6 / Swift Concurrency
- XcodeGen 工程生成
- App Intents、UserNotifications

## 贡献

欢迎提交 Issue 与 PR，开发环境、构建方式与代码约定见 [CONTRIBUTING.md](CONTRIBUTING.md)，版本变更记录见 [CHANGELOG.md](CHANGELOG.md)。

## License

[MIT](LICENSE)
