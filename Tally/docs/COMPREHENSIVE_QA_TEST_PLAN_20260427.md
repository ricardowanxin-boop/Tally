# Tally 全面 QA 测试用例与执行计划

更新时间：2026-05-01 19:06 Asia/Shanghai
测试目标：把“能点”和“真的可用”分开验证，覆盖首页、快速记账、日期、拍照/账单 OCR、全部流水、统计、我的页、权限、布局和回归。

## 1. 结论口径

- `PASS`：有构建、单元测试、UI 测试、截图、日志或真机证据。
- `PARTIAL`：只验证了 mock、入口或模拟器路径，缺少真实权限/真实硬件/真实系统 UI。
- `FAIL`：核心动作不可用、数据不回填、布局遮挡或日志有明确错误。
- `BLOCKED`：当前环境无法验证，例如真机相机、麦克风权限、App Store Connect 结果。

## 2. P0 核心闭环

| ID | 模块 | 用例 | 预期 | 自动化/证据 |
|---|---|---|---|---|
| P0-001 | 工程 | `xcodebuild -list` | 识别 `Tally`、`TallyTests`、`TallyUITests` | 已自动执行 |
| P0-002 | 构建 | iOS Simulator Debug build | `BUILD SUCCEEDED` | 已自动执行 |
| P0-003 | 文字记账 | 首页 -> 快速记账 -> 输入“奶茶 18” -> 保存 | 首页、全部流水可见记录 | UI 回归 |
| P0-004 | 编辑删除 | 打开记录详情 -> 改金额/备注 -> 保存 -> 删除 | 首页和流水同步更新 | UI 回归 |
| P0-005 | 收入记录 | 从统计页底部 `+` 新增“工资 12000” | 首页收入为正向金额 | UI 回归 |
| P0-006 | 日期落库 | 快速记账选择历史日期后保存 | 详情页、对应月份流水、统计范围一致 | `testQuickAddPersistsPreviousMonthDateToLedger` 已覆盖 |
| P0-007 | 真实账单 OCR | 读取 `/账单/729314be175eee4ff5faedd6e325cf83.jpg` | Vision OCR 非空，解析不误取月度汇总，并可保存到临时账本后读回 | `ReceiptRecognitionTests` 已覆盖 |
| P0-008 | 拍照入口 | 首页/弹窗拍照入口 | mock 入口可生成草稿；真机相机权限待测 | UI 回归 + 真机待测 |
| P0-009 | 相册入口 | 首页/弹窗账单入口 | mock 入口可生成草稿；真实 PhotosPicker 待测 | UI 回归 + 真机待测 |
| P0-010 | 错误兜底 | OCR 无文字/图片读取失败 | 显示可恢复提示，允许手动补金额保存 | `ReceiptRecognitionTests` 失败 fixture 已覆盖 |

## 3. P1 页面与状态

| ID | 模块 | 用例 | 预期 | 自动化/证据 |
|---|---|---|---|---|
| P1-001 | 首页 | 四个快捷入口：文本/语音/拍照/账单 | 打开正确路径，OCR 关闭时提示 | UI 回归 |
| P1-002 | 全部流水 | 月/年切换、搜索、清除、类型筛选、分类筛选、日期折叠 | 列表与空态正确 | UI 回归 |
| P1-003 | 统计 | 首屏“本周”日期入口、分类“查看全部” | DatePicker sheet 可取消/应用；分类明细 sheet 可打开/关闭 | UI 回归 |
| P1-004 | 统计 | 设计稿还原布局 | 主图表、指标卡、分类明细、底部导航首屏比例稳定 | 模拟器截图 `docs/screenshots/tally_stats_se_dark_xxxl_20260501.png` |
| P1-005 | 统计布局 | 小屏首屏、分类明细、底部导航 | 不出现文字挤压、图表硬溢出；分类区域滚动后可读可点 | `docs/screenshots/tally_stats_se_dark_xxxl_20260501.png`、`docs/screenshots/tally_stats_categories_se_dark_xxxl_20260501.png` |
| P1-006 | 我的页 | OCR Beta、触感、紧凑布局开关 | 状态可切换并影响首页入口 | UI 回归 |
| P1-007 | 链接 | 文档/支持/隐私链接 | URL 配置正确；真实外部打开待测 | UI mock + 静态检查 |
| P1-008 | 深色/动态字体 | 首页、快速记账、流水、统计、我的页 | 可读、无遮挡、按钮可点 | iPhone SE 深色系统 + 最大辅助字号截图矩阵已补齐 |

## 4. P2 发布与边界

| ID | 模块 | 用例 | 预期 | 自动化/证据 |
|---|---|---|---|---|
| P2-001 | 更新检查 | App Store 无版本/有版本 | 提示可关闭；有版本可跳转商店 | App Store Connect 待测 |
| P2-002 | 外链网络 | Notion 文档 HTTP 可达 | 2xx/3xx | 脚本/网络检查 |
| P2-003 | 多语言 | 中/英/日/韩文案 | 无明显缺 key、无按钮截断 | 待专项 |
| P2-004 | 发布配置 | Bundle ID、权限文案、支持邮箱 | 无模板占位 | `scripts/preflight.sh` |

## 5. 当前执行记录

| 命令/路径 | 结果 |
|---|---|
| `xcodebuild -list -project Tally.xcodeproj` | 通过，已识别 `Tally`、`TallyTests`、`TallyUITests` |
| `xcodebuild build -project Tally.xcodeproj -scheme Tally -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO` | 通过 |
| `xcodebuild test ... -only-testing:TallyTests/ReceiptRecognitionTests` | 通过，6/6；真实账单图已覆盖 OCR、解析、保存临时 SQLite、读回记录，并覆盖 unreadable/empty image 失败兜底 |
| `xcodebuild test ... -only-testing:TallyUITests/TallyUITests/testQuickAddPersistsPreviousMonthDateToLedger` | 通过；快速记账 DatePicker 选择 2026-03-23，保存后可在 2026 年 3 月流水里读回 |
| `xcodebuild test ... -only-testing:TallyUITests/TallyUITests/testStatsOverviewDatePickerAndProfileTogglesAreClickable -only-testing:TallyUITests/TallyUITests/testStatsRangePickerSheetCanCancelAndReturnToStats` | 通过，2/2；统计页首屏、“本周”日期入口、DatePicker sheet、取消/应用返回已覆盖 |
| `xcodebuild test ... -only-testing:TallyUITests/TallyUITests/testStatsOverviewDatePickerAndProfileTogglesAreClickable` | 通过；新增覆盖统计页分类“查看全部”打开 `stats-all-categories-sheet` 并关闭返回 |
| `xcodebuild test ... -only-testing:TallyUITests/TallyUITests/testProfileActionRowsLinksAndUpdateCheckAreClickable` | 通过；我的页 Pro、刷新、开关、文档/支持/隐私、检查更新、重置欢迎页入口均可点击 |
| `TALLY_SIMULATOR_NAME='iPhone 17' scripts/preflight.sh` | 通过；UI 测试 17/17、单元测试 6/6，iOS Simulator build 与 generic iOS device build 均通过 |
| iPhone SE 深色系统 + `accessibility-extra-extra-extra-large` 截图矩阵 | 已补齐：首页 `docs/screenshots/tally_home_se_dark_xxxl_20260501.png`、快速记账 `docs/screenshots/tally_quickadd_se_dark_xxxl_20260501.png`、全部流水 `docs/screenshots/tally_ledger_se_dark_xxxl_20260501.png`、统计首屏 `docs/screenshots/tally_stats_se_dark_xxxl_20260501.png`、统计分类 `docs/screenshots/tally_stats_categories_se_dark_xxxl_20260501.png`、统计分类 sheet `docs/screenshots/tally_stats_categories_sheet_se_dark_xxxl_20260501.png`、我的页 `docs/screenshots/tally_profile_se_dark_xxxl_20260501.png` |

## 6. 仍需真机确认

- 相机首次授权允许/拒绝、真实拍照、取消拍照。
- PhotosPicker 真实相册选择、选择用户提供账单图后的 UI 回填。
- 麦克风和 Speech 首次授权允许/拒绝、空语音、嘈杂环境。
- 外部浏览器跳转、App Store 更新检查真实结果。
- 本轮已检测到已配对真机 `李嘉图的 iPhone`（iPhone 16 Pro Max），但未自动触碰真实相机/相册/语音权限弹窗；这些仍需要真人确认。
- 当前 App 强制浅色主题，深色系统截图验证的是“深色系统环境下浅色 App 的可读性”，不等同于完整暗色主题适配。
