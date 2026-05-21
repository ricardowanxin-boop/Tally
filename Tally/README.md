# Tally 记账 App

Tally 是一个 iOS 原生本地记账 MVP，当前主线是把“快速文本记账 -> 本地 SQLite 落库 -> 首页/统计/流水查看 -> 记录编辑删除”跑通。项目仍保留一部分通用模板能力，但业务方向已经切到记账应用。

## 当前阶段

- 主阶段：测试收口
- 辅助阶段：MVP 功能补齐
- 当前状态：核心本地记账闭环可用，UI 回归已覆盖主要路径
- 提测状态：模拟器 Debug 包已可跑通完整 UI 回归；正式 TestFlight 前仍需补齐签名、Provisioning Profile 和 App Store Connect 配置

## 已完成能力

- SwiftUI 三 Tab 根结构：首页、统计、我的
- 文本快速记账：支持类似“奶茶 18”“工资 12000”的输入解析
- 本地数据底座：SQLite schema、系统分类、关键词分类规则、记录保存
- 首页摘要：本月支出/收入、今日/本周指标、最近记录
- 全部流水：按月查看记录、月切换、搜索、收入/支出筛选、分类筛选、按日折叠/展开、月收入/支出/结余汇总
- 记录详情：编辑备注、金额、分类、时间，支持删除
- 统计页：本月概览、近 7 天趋势、分类占比
- 语音快速记账：使用系统 Speech/麦克风权限，支持语音转文字后生成草稿
- 拍照/账单截图识别：使用相机、PhotosPicker 和 Vision OCR 生成待确认草稿
- UI 测试：新增、查看全部流水、流水搜索/类型筛选/分类筛选/折叠、编辑、删除、收入记录、语音 mock、账单 mock、年份切换、底部遮挡、我的页反馈入口
- 提测保护：我的页反馈方式不再展示模板邮箱；App Store 更新检查在 App Store Connect 未建档前会给出可恢复提示

## 当前限制

- `AppConfig.bundleIdentifier` 已切到 `com.ricardowanxin.Tally`
- 正式支持邮箱、文档页、支持页、隐私页已配置；内测包反馈方式使用 `ricardowanxin@gmail.com`
- App Store 更新检查已接真实 Bundle ID；App Store Connect 未建档或无版本时会显示可恢复提示
- 语音、相机、相册和 OCR 已接入，但真机提测时仍需要重点验证权限弹窗、嘈杂环境、模糊账单图和识别失败兜底
- 系统级静态启动页仍是 iOS 默认首帧，进入 App 后会展示品牌启动动效

## 项目结构

```text
Tally
├── Tally.xcodeproj
├── Tally
│   ├── App
│   ├── Models
│   ├── Resources
│   ├── Services
│   ├── Support
│   ├── ViewModels
│   └── Views
└── TallyUITests
```

## 常用命令

提测预检：

```bash
scripts/preflight.sh
```

构建：

```bash
xcodebuild -project Tally.xcodeproj \
  -scheme Tally \
  -destination 'generic/platform=iOS Simulator' \
  CODE_SIGNING_ALLOWED=NO \
  build
```

完整 UI 回归：

```bash
xcodebuild test -project Tally.xcodeproj \
  -scheme Tally \
  -destination 'platform=iOS Simulator,name=iPhone 17' \
  CODE_SIGNING_ALLOWED=NO
```

单跑快速记账主流程：

```bash
xcodebuild test -project Tally.xcodeproj \
  -scheme Tally \
  -destination 'platform=iOS Simulator,name=iPhone 17' \
  CODE_SIGNING_ALLOWED=NO \
  -only-testing:TallyUITests/TallyUITests/testQuickAddCreatesRecordAndShowsOnHome
```

## 下一步建议

### P0

- 确定团队签名、Provisioning Profile 和 App Store Connect 信息
- 清理仓库重命名状态：确认 `UniversalAppTemplate` -> `Tally` 的删除/新增是否作为一次正式重命名提交
- 补 `TallyTests` 单元测试 target，覆盖文本解析、OCR 解析、分类别名记忆和金额边界
- 产出第一版 TestFlight/内部分发包，并用真机完成新增、编辑、删除、统计、我的页反馈入口烟测

### P1

- 补齐全部流水的时间范围筛选、自定义排序等更细粒度查询
- 补充更多文本解析样例：多金额、退款、报销、相对日期
- 给统计页增加空状态和多月份对比
- 增加语音、OCR、分类别名记忆的单元测试和真机专项用例

### P2

- 优化 OCR 解析噪音、商户名提取和低置信度确认体验
- 替换更多正式品牌素材和商店截图
- 上架前做多语言文案总检

## 提测交接

- 第一轮 QA 交接材料：`docs/QA_HANDOFF.md`
- 一键预检脚本：`scripts/preflight.sh`
