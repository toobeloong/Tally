# 贡献指南

感谢你愿意为 Tally 做贡献！本文档说明开发环境、构建方式与协作流程。

## 环境准备

- macOS 15+ 与 Xcode 16+
- [XcodeGen](https://github.com/yonaskolb/XcodeGen)：`brew install xcodegen`

## 构建与测试

```bash
xcodegen generate
open Tally.xcodeproj
```

`Tally.xcodeproj` 由 `project.yml` 生成，**不要直接修改或提交 `.xcodeproj`**（已在 `.gitignore` 中忽略）。需要调整工程配置时，修改 `project.yml` 后重新运行 `xcodegen generate`。

运行单元测试：

```bash
xcodebuild test -project Tally.xcodeproj -scheme Tally \
  -destination 'platform=macOS' \
  -only-testing:TallyTests
```

CI 在每次 push 与 PR 时自动运行（macOS 构建、iOS 模拟器构建、单元测试），PR 需要 CI 通过才能合并。

## 代码约定

- SwiftUI + SwiftData；界面优先复用现有设计系统（`Tally/Design/Theme.swift`）与通用组件
- 修改数据模型时必须考虑已有用户数据的兼容性（SwiftData 迁移），避免升级即崩溃或丢数据
- 注释只用于解释不明显的意图，代码本身应尽量自解释
- 不提交构建产物、签名文件、个人数据或任何凭据

## 提交与 PR 流程

1. Fork 仓库并从 `main` 创建功能分支
2. 提交前确保双平台构建通过、单元测试通过
3. PR 描述中说明变更目的与验证方式
4. PR 保持小而聚焦，一个 PR 只做一件事

## 发布流程（维护者）

1. 更新 `project.yml` 中的 `MARKETING_VERSION`
2. 在 `CHANGELOG.md` 中补充本次变更
3. 提交并推送
4. 打标签并推送：

   ```bash
   git tag v1.x.x
   git push origin v1.x.x
   ```

5. GitHub Actions 会自动完成：Release 构建（universal 二进制）→ ad-hoc 签名 → 打包 zip → 创建 GitHub Release 并上传附件
