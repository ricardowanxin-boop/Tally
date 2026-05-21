# 记账 App MVP 完整技术方案（可直接交给 Codex）

> 目标：基于“低阻力记账”定位，产出一套可直接进入开发的 iOS 原生 MVP 技术方案。
> 约束：第一版只做 iOS、只做本地存储、规则优先、原生能力优先、不依赖后端。
> 技术栈：Swift 5.10+、SwiftUI、SQLite（推荐 GRDB）、Speech、Vision、Charts。

---

# 1. 项目目标与边界

## 1.1 产品目标

这个 MVP 不是做专业财务管理，而是验证一个核心假设：

“如果记一笔足够快、足够轻，原本坚持不住的人会不会更愿意持续使用。”

## 1.2 MVP 核心验证指标

1. 首笔记账完成时间 < 10 秒
2. 次日还有再次记录行为
3. 用户主观感受认为“比传统记账 App 更轻松”
4. 文本输入成功解析率 > 80%
5. 默认分类被直接接受比例 > 60%

## 1.3 第一版明确不做

1. 不做账号系统
2. 不做云同步
3. 不做多端同步
4. 不做微信/支付宝自动账单同步
5. 不做复杂预算体系
6. 不做资产负债报表
7. 不做家庭协作
8. 不做重 AI 财务分析
9. 不做 Android

---

# 2. 总体技术路线

## 2.1 总原则

1. 本地优先：所有核心数据默认本地保存
2. iOS 单端优先：只做 iPhone 端 MVP
3. 规则优先：文本解析、分类建议先用规则和历史记忆，不依赖外部 AI
4. 原生能力优先：语音用 Speech，OCR 用 Vision，减少三方依赖和成本
5. 最短链路优先：任何功能都要服务“更快记下一笔”

## 2.2 MVP 架构结论

第一版采用：

SwiftUI 客户端 + 本地 SQLite 数据库 + 原生 Speech/OCR + 本地统计计算

不需要后端。

## 2.3 为什么这条路线最适合 MVP

1. 开发链路短，单人可控
2. 无服务器成本
3. 失败面更小
4. 响应更快，体验更像工具而不是系统
5. 未来如果验证成立，再加同步/账号/云分析也不晚

---

# 3. 技术栈与依赖选型

## 3.1 客户端

- 语言：Swift
- UI：SwiftUI
- 架构：MVVM + Repository + Service
- 并发：Swift Concurrency（async/await）

## 3.2 数据层

推荐优先方案：
- SQLite
- GRDB 作为数据库访问层

推荐原因：
- 比 Core Data 更直观
- SQL 查询和聚合统计更清晰
- 结构化记录、过滤、统计都很适合
- 便于后续导出和迁移

## 3.3 系统能力

- 语音识别：Speech framework
- OCR：Vision framework（VNRecognizeTextRequest）
- 图片选择：PhotosPicker / UIImagePickerController
- 图表：Apple Charts（iOS 16+）
- 埋点/日志：OSLog + 本地事件表

## 3.4 第三方库建议

建议尽量少：
- GRDB：数据库访问
- 可选：swift-format / SwiftLint（代码规范）

不建议首版引入：
- Firebase
- Realm
- 大型状态管理框架
- 网络层框架（首版无后端）

---

# 4. 推荐工程结构

```text
LedgerLite/
  App/
    LedgerLiteApp.swift
    AppCoordinator.swift
  Core/
    Constants/
      AppConstants.swift
    Extensions/
    Utils/
      CurrencyFormatter.swift
      DateHelper.swift
      Logger.swift
    DesignSystem/
      Colors.swift
      Spacing.swift
      Typography.swift
  Data/
    Database/
      DatabaseManager.swift
      Migrations.swift
    Models/
      RecordEntity.swift
      CategoryEntity.swift
      ParseHistoryEntity.swift
      AppSettingEntity.swift
      CategoryRuleEntity.swift
      CategoryAliasEntity.swift
    Repositories/
      RecordRepository.swift
      CategoryRepository.swift
      ParseHistoryRepository.swift
      SettingsRepository.swift
      AnalyticsRepository.swift
  Domain/
    Models/
      Record.swift
      Category.swift
      ParseResult.swift
      DashboardSummary.swift
      FeedbackInsight.swift
    Services/
      TextParseService.swift
      CategorySuggestService.swift
      VoiceInputService.swift
      OCRService.swift
      ReceiptParseService.swift
      StatsService.swift
      FeedbackService.swift
      DraftRecordBuilder.swift
    Protocols/
      RecordRepositoryProtocol.swift
      CategoryRepositoryProtocol.swift
  Features/
    Onboarding/
      OnboardingView.swift
      OnboardingViewModel.swift
    Home/
      HomeView.swift
      HomeViewModel.swift
      Components/
    QuickAdd/
      QuickAddView.swift
      QuickAddViewModel.swift
      Components/
    Records/
      RecordListView.swift
      RecordListViewModel.swift
      RecordDetailView.swift
      RecordDetailViewModel.swift
    Stats/
      StatsView.swift
      StatsViewModel.swift
    Settings/
      SettingsView.swift
      SettingsViewModel.swift
  Resources/
    Seeds/
      CategorySeed.json
      KeywordRules.json
    Localizable/
  Tests/
    Unit/
    Integration/
    UITests/
```

---

# 5. 架构设计

## 5.1 架构模式

采用 MVVM + Repository + Service 分层。

职责边界：

1. View
   - 只负责界面展示和用户交互
   - 不直接写业务逻辑

2. ViewModel
   - 组织页面状态
   - 调用服务层/仓储层
   - 处理 loading、error、draft、toast 等 UI 状态

3. Service
   - 实现具体业务能力
   - 比如文本解析、OCR 清洗、轻反馈计算、分类建议

4. Repository
   - 封装数据库读写
   - 避免页面直接操作 SQL

5. Database
   - 提供 migrations、表结构、连接管理

## 5.2 数据流

以“文字快速记账”为例：

用户输入文本
→ QuickAddViewModel 接收输入
→ TextParseService 解析 amount / note / category / time
→ CategorySuggestService 补充分类建议和置信度
→ DraftRecordBuilder 生成待确认草稿
→ 用户确认
→ RecordRepository 保存记录
→ StatsService 刷新首页统计
→ FeedbackService 生成轻反馈文案

## 5.3 为什么不直接把所有逻辑塞进 ViewModel

因为后续会有三种输入源：
- 文本
- 语音
- 图片/OCR

如果全部塞进页面层，后面会迅速混乱。分离 Service 后，三种输入都可以统一汇总到 DraftRecordBuilder，代码更稳。

---

# 6. 数据库设计

## 6.1 表清单

MVP 建议至少 6 张表：

1. records：记账记录
2. categories：分类定义
3. category_rules：关键词规则
4. parse_history：解析历史
5. app_settings：设置项
6. analytics_events：本地埋点事件

可选第 7 张：
7. category_alias_memory：用户修正后的分类记忆

## 6.2 records 表

```sql
CREATE TABLE records (
  id TEXT PRIMARY KEY NOT NULL,
  amount_in_cents INTEGER NOT NULL,
  category_id TEXT NOT NULL,
  note TEXT,
  occurred_at TEXT NOT NULL,
  source_type TEXT NOT NULL,
  merchant_name TEXT,
  raw_input TEXT,
  confidence REAL,
  is_deleted INTEGER NOT NULL DEFAULT 0,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL,
  FOREIGN KEY (category_id) REFERENCES categories(id)
);
```

字段说明：
- amount_in_cents：金额统一用分存储，避免浮点误差
- source_type：text / voice / image / manual
- confidence：本次解析置信度
- raw_input：保留原始输入，便于后续迭代规则

## 6.3 categories 表

```sql
CREATE TABLE categories (
  id TEXT PRIMARY KEY NOT NULL,
  name TEXT NOT NULL,
  icon TEXT NOT NULL,
  color_hex TEXT NOT NULL,
  sort_order INTEGER NOT NULL,
  is_default INTEGER NOT NULL DEFAULT 1,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL
);
```

默认分类：
- 餐饮
- 交通
- 购物
- 娱乐
- 日用
- 医疗
- 住房
- 其他

## 6.4 category_rules 表

```sql
CREATE TABLE category_rules (
  id TEXT PRIMARY KEY NOT NULL,
  keyword TEXT NOT NULL,
  category_id TEXT NOT NULL,
  weight INTEGER NOT NULL DEFAULT 1,
  rule_type TEXT NOT NULL,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL,
  FOREIGN KEY (category_id) REFERENCES categories(id)
);
```

rule_type 示例：
- keyword
- merchant
- alias

## 6.5 parse_history 表

```sql
CREATE TABLE parse_history (
  id TEXT PRIMARY KEY NOT NULL,
  input_text TEXT NOT NULL,
  parsed_amount_in_cents INTEGER,
  parsed_category_id TEXT,
  parsed_note TEXT,
  confidence REAL,
  final_category_id TEXT,
  was_user_modified INTEGER NOT NULL DEFAULT 0,
  created_at TEXT NOT NULL
);
```

用途：
- 观察哪些规则不准
- 记录用户是否修改默认分类
- 作为后续迭代分类建议的重要样本

## 6.6 app_settings 表

```sql
CREATE TABLE app_settings (
  id TEXT PRIMARY KEY NOT NULL,
  key TEXT NOT NULL UNIQUE,
  value TEXT NOT NULL,
  updated_at TEXT NOT NULL
);
```

设置项示例：
- has_completed_onboarding
- default_currency
- enable_haptics
- enable_voice_quick_add
- enable_ocr_beta

## 6.7 analytics_events 表

```sql
CREATE TABLE analytics_events (
  id TEXT PRIMARY KEY NOT NULL,
  event_name TEXT NOT NULL,
  payload_json TEXT,
  created_at TEXT NOT NULL
);
```

用途：
- MVP 阶段做本地行为追踪
- 后续可导出分析，不依赖第三方埋点平台

## 6.8 category_alias_memory 表（推荐）

```sql
CREATE TABLE category_alias_memory (
  id TEXT PRIMARY KEY NOT NULL,
  normalized_text TEXT NOT NULL,
  category_id TEXT NOT NULL,
  hit_count INTEGER NOT NULL DEFAULT 1,
  last_used_at TEXT NOT NULL,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL,
  FOREIGN KEY (category_id) REFERENCES categories(id)
);
```

用途：
- 用户把“瑞幸”从默认类修改成“餐饮”后，下次优先复用
- 这比上来就接 LLM 更便宜也更稳定

---

# 7. 数据模型定义建议

## 7.1 Domain Model

```swift
struct Record: Identifiable, Equatable {
    let id: String
    let amountInCents: Int
    let categoryId: String
    let note: String
    let occurredAt: Date
    let sourceType: RecordSourceType
    let merchantName: String?
    let rawInput: String?
    let confidence: Double?
    let createdAt: Date
    let updatedAt: Date
}

enum RecordSourceType: String, Codable {
    case text
    case voice
    case image
    case manual
}

struct Category: Identifiable, Equatable {
    let id: String
    let name: String
    let icon: String
    let colorHex: String
    let sortOrder: Int
}

struct ParseResult: Equatable {
    let amountInCents: Int?
    let suggestedCategoryId: String?
    let note: String
    let merchantName: String?
    let occurredAt: Date
    let confidence: Double
    let needsManualConfirmation: Bool
}
```

---

# 8. 核心功能实现方案

# 8.1 极速文字记账

## 8.1.1 用户体验目标

用户在输入：
- 奶茶 18
- 午饭 32
- 打车 14

后，应在 1 秒内得到可确认草稿。

## 8.1.2 解析策略

第一版完全使用规则解析，不依赖云端 AI。

解析顺序：

1. 预处理文本
2. 识别金额
3. 识别时间表达
4. 提取剩余备注文本
5. 命中分类规则
6. 用历史记忆增强分类
7. 输出 ParseResult

## 8.1.3 文本预处理

处理逻辑：
- 去空格前后空白
- 全角转半角
- 中文金额符号清洗
- 连续空格合并
- 文本小写化（英文场景兼容）

例子：
- “ 奶茶  18元 ” → “奶茶 18元”
- “Lunch 32” → “lunch 32”

## 8.1.4 金额提取规则

建议支持以下格式：
- 18
- 18.5
- 18.50
- 32元
- ￥28
- 花了 14

优先规则：
1. 匹配显式金额符号（￥、元）
2. 匹配句中最后一个金额样式数字
3. 过滤明显不是金额的数字（如日期中的 2025）

正则建议：

```swift
let amountPatterns = [
    #"(?:(?:¥|￥|rmb)
)?\s*(\d+(?:\.\d{1,2})?)\s*(?:元|块)?"#,
    #"(\d+(?:\.\d{1,2})?)"#
]
```

注意：实际实现时要拆成更稳的多个 pattern，避免误识别。

## 8.1.5 时间提取规则

首版支持：
- 今天
- 昨天
- 刚刚
- 上午
- 下午
- 晚上
- 中午

默认：当前时间。

时间识别结果只影响 occurredAt，不影响 note。

## 8.1.6 分类建议规则

优先级：
1. 用户历史 alias memory
2. merchant 关键词命中
3. note 关键词命中
4. 默认“其他”

示例关键词：
- 奶茶 / 咖啡 / 午饭 / 晚饭 / 外卖 / 瑞幸 / 星巴克 → 餐饮
- 打车 / 地铁 / 公交 / 滴滴 / 高德 → 交通
- 电影 / KTV / 游戏 → 娱乐
- 牙刷 / 纸巾 / 洗衣液 → 日用

## 8.1.7 置信度策略

示例：
- 金额识别成功 + 分类强命中：0.9
- 金额识别成功 + 分类弱命中：0.7
- 金额识别成功 + 无分类命中：0.5
- 金额未识别：0.2

当 confidence < 0.7 时：
- UI 上默认展示为“待确认草稿”
- 分类高亮提示可改

## 8.1.8 TextParseService 接口设计

```swift
protocol TextParseServiceProtocol {
    func parse(_ input: String, now: Date) -> ParseResult
}
```

建议拆分内部方法：
- normalizeText
- extractAmount
- extractTime
- extractMerchant
- extractCandidateKeywords
- scoreCategory
- buildParseResult

---

# 8.2 语音记账

## 8.2.1 技术路线

语音输入只负责把话变成文本，然后复用 TextParseService。

链路：
语音录入 → Speech 转文字 → TextParseService → 草稿确认 → 保存

## 8.2.2 框架选择

- 使用 Apple Speech framework
- 首版不做长时间后台录音
- 只做点击录音、实时转写、松手/停止确认

## 8.2.3 权限需求

Info.plist：
- NSSpeechRecognitionUsageDescription
- NSMicrophoneUsageDescription

## 8.2.4 VoiceInputService 设计

```swift
protocol VoiceInputServiceProtocol {
    func requestPermissions() async -> Bool
    func startTranscribing() async throws
    func stopTranscribing() async
    var transcriptPublisher: AsyncStream<String> { get }
}
```

## 8.2.5 交互要求

1. 用户点击麦克风
2. 开始录音并实时展示转写文本
3. 用户点击完成
4. 自动走文本解析
5. 出现待确认草稿
6. 一键保存

## 8.2.6 MVP 限制

- 不做连续免唤醒语音
- 不做语义修正模型
- 不做多句批量拆单

---

# 8.3 截图 / 小票识别（MVP 1.5）

## 8.3.1 技术路线

图片输入 → Vision OCR → 文本清洗 → ReceiptParseService → 生成草稿 → 用户确认保存

## 8.3.2 OCR 能力范围

首版只追求以下几种场景：
1. 微信/支付宝支付完成截图
2. 简单票据照片
3. 外卖/便利店小票中的总金额识别

## 8.3.3 不做的复杂能力

- 多商品结构化解析
- 复杂表格识别
- 发票级字段全提取
- 自动拆分多笔消费

## 8.3.4 OCRService 设计

```swift
protocol OCRServiceProtocol {
    func recognizeText(from imageData: Data) async throws -> [String]
}
```

输出是文本行数组，不直接耦合业务。

## 8.3.5 ReceiptParseService 设计

```swift
protocol ReceiptParseServiceProtocol {
    func parse(lines: [String], now: Date) -> ParseResult
}
```

## 8.3.6 图片解析规则

优先提取：
1. 金额（优先总计/支付金额）
2. 商户名
3. 时间
4. 分类建议

金额关键词优先：
- 支付金额
- 合计
- 总计
- 实付
- ¥
- ￥

---

# 8.4 智能分类

## 8.4.1 第一版原则

不做 LLM 分类。

使用：
1. 关键词字典
2. 商户关键词字典
3. 用户历史修正记忆
4. 最近分类复用

## 8.4.2 建议打分模型

类别得分 =
- alias 命中 +5
- merchant 命中 +4
- keyword 强命中 +3
- keyword 弱命中 +1
- 最近相同输入历史命中 +4

分数最高者为 suggestedCategoryId。

## 8.4.3 分类纠错闭环

如果用户修改了系统建议分类：
1. 把原始文本做 normalized
2. 存入 category_alias_memory
3. hit_count +1
4. 下次优先命中

这是 MVP 非常关键的一步，因为它会让产品越用越顺手，而不需要接任何云端 AI。

---

# 8.5 首页统计

## 8.5.1 统计数据

首页需要的统计：
- 今日支出
- 本周支出
- 本月支出
- 最近记录
- 本月分类占比
- 一条轻反馈

## 8.5.2 统计实现方式

全部本地查询和计算。

StatsService 提供统一接口：

```swift
protocol StatsServiceProtocol {
    func buildDashboardSummary(now: Date) async throws -> DashboardSummary
    func buildStatsSnapshot(now: Date) async throws -> StatsSnapshot
}
```

## 8.5.3 DashboardSummary 示例

```swift
struct DashboardSummary {
    let todayAmountInCents: Int
    let weekAmountInCents: Int
    let monthAmountInCents: Int
    let recentRecords: [Record]
    let categoryBreakdown: [CategoryAmount]
    let feedbackMessage: String
}
```

## 8.5.4 SQL 查询建议

- 今日：按日期区间 sum
- 本周：按本周起止时间 sum
- 本月：按月份区间 sum
- 分类占比：group by category_id
- 最近记录：order by occurred_at desc limit 20

---

# 8.6 轻反馈系统

## 8.6.1 目标

不是做复杂理财分析，而是给用户一点点“继续记”的反馈。

## 8.6.2 反馈类型

1. 行为反馈
   - 今天已记录 3 笔
   - 连续记录 4 天

2. 轻洞察反馈
   - 本周餐饮支出最高
   - 本月奶茶消费比上周少 15%

3. 鼓励反馈
   - 已经比上周多记了 2 笔

## 8.6.3 FeedbackService 策略

采用本地规则模板：

```swift
protocol FeedbackServiceProtocol {
    func generateFeedback(from stats: StatsSnapshot, now: Date) -> FeedbackInsight
}
```

## 8.6.4 反馈优先级

建议优先输出：
1. 连续记录
2. 最近行为变化
3. 类别支出变化
4. 普通鼓励文案

避免输出：
- 太像说教
- 太像预算告警
- 带羞辱感的文案

---

# 9. 页面与交互技术方案

# 9.1 欢迎页 / 首次引导

目标：
- 用 1 屏讲清价值
- 降低首次使用门槛

内容：
- 3 秒记一笔
- 你不用学会理财，只要先记下来
- 支持文字 / 语音

交互：
- “开始体验”按钮
- 可选申请语音权限引导

## 9.2 首页

模块：
1. 本月总支出大卡片
2. 今日 / 本周 / 本月 3 卡片
3. 快速记账入口
4. 最近记录列表
5. 分类占比图
6. 反馈提示

技术要点：
- 首页首屏尽量无复杂滚动阻力
- 快速记账入口必须非常显眼
- 最近记录支持直接点击进入详情编辑

## 9.3 快速记账页

这是 MVP 核心页。

元素：
- 文本输入框
- 麦克风按钮
- 识别草稿卡片
- 分类切换 chips
- 保存按钮
- 后续预留拍照入口

交互原则：
- 一眼看懂怎么记一笔
- 少跳页
- 少弹窗
- 保存动作清晰

## 9.4 记录详情页

支持：
- 改金额
- 改分类
- 改时间
- 改备注
- 删除记录

技术原则：
- 编辑页不做太多字段
- 避免变成传统记账软件的复杂表单

## 9.5 统计页

只做轻统计：
- 本月分类占比
- 最近 7 天趋势
- 高频消费类别

不做复杂筛选器、不做年度报表。

## 9.6 设置页

MVP 内容：
- 分类管理
- 语音权限状态
- OCR Beta 开关预留
- 数据导出预留
- App 版本信息

---

# 10. ViewModel 设计建议

## 10.1 HomeViewModel

职责：
- 加载 DashboardSummary
- 响应新增记录后的刷新
- 管理首页 loading/error

关键状态：

```swift
@Published var summary: DashboardSummary?
@Published var isLoading = false
@Published var errorMessage: String?
```

## 10.2 QuickAddViewModel

职责：
- 管理文本输入
- 驱动解析草稿
- 调用语音转写
- 保存记录

关键状态：

```swift
@Published var inputText: String = ""
@Published var draft: ParseResult?
@Published var selectedCategoryId: String?
@Published var isSaving = false
@Published var isRecording = false
@Published var parseError: String?
```

关键动作：
- parseInput()
- startVoiceInput()
- stopVoiceInput()
- saveDraft()
- reset()

## 10.3 RecordDetailViewModel

职责：
- 加载单条记录
- 保存编辑
- 删除记录

## 10.4 StatsViewModel

职责：
- 加载趋势数据
- 构造图表展示数据

---

# 11. Repository 设计建议

建议所有 Repository 都暴露清晰接口，不在 ViewModel 中直接写 SQL。

## 11.1 RecordRepository

核心接口：

```swift
protocol RecordRepositoryProtocol {
    func insert(_ record: Record) async throws
    func update(_ record: Record) async throws
    func softDelete(recordId: String) async throws
    func fetchRecent(limit: Int) async throws -> [Record]
    func fetchById(_ id: String) async throws -> Record?
    func fetchSum(from start: Date, to end: Date) async throws -> Int
    func fetchCategoryBreakdown(from start: Date, to end: Date) async throws -> [CategoryAmount]
    func fetchDailySeries(days: Int, until endDate: Date) async throws -> [DailyAmount]
}
```

## 11.2 CategoryRepository

核心接口：
- 获取所有分类
- 获取默认分类
- 根据 id 查询分类
- 查询分类规则
- 更新分类排序

## 11.3 ParseHistoryRepository

核心接口：
- 记录解析历史
- 记录用户是否手动改分类
- 获取高频修正文本

---

# 12. 首版关键实现细节

# 12.1 金额统一使用分

不要用 Double 存金额。

统一策略：
- UI 输入时可以是字符串/小数
- 入库前统一转为 amountInCents: Int
- 展示时再格式化为人民币字符串

## 12.2 时间统一 ISO8601 存储

SQLite 中推荐存 TEXT，格式为 ISO8601。

原因：
- 调试友好
- 可读性高
- 跨层转换简单

## 12.3 删除使用软删除

首版建议 records 加 is_deleted。

原因：
- 用户误删可恢复空间更大
- 分析数据时可以保留痕迹
- 后续做撤销更容易

## 12.4 关键路径必须无网络依赖

打开 App、输入一句话、保存一条记录，这条链路不能依赖网络。

这是整个 MVP 的核心体验底线。

---

# 13. 权限与系统配置

## 13.1 Info.plist 需要添加

```xml
<key>NSMicrophoneUsageDescription</key>
<string>用于语音输入快速记账</string>
<key>NSSpeechRecognitionUsageDescription</key>
<string>用于将语音转换为记账文本</string>
<key>NSPhotoLibraryUsageDescription</key>
<string>用于选择支付截图或小票图片进行识别</string>
<key>NSCameraUsageDescription</key>
<string>用于拍摄小票进行识别</string>
```

## 13.2 首次权限策略

不要一打开 App 就连续弹权限。

建议：
- 首次引导页只解释语音能力
- 用户第一次点击麦克风时再请求权限
- OCR 同理，第一次使用图片导入时再请求

---

# 14. 本地埋点与验证数据设计

MVP 虽然不做后端，但一定要留验证数据。

## 14.1 建议埋点事件

- app_opened
- onboarding_completed
- quick_add_opened
- quick_add_parse_succeeded
- quick_add_parse_failed
- record_saved
- record_deleted
- category_changed_after_parse
- voice_input_started
- voice_input_finished
- ocr_started
- ocr_parse_succeeded

## 14.2 payload 示例

```json
{
  "source": "text",
  "input_length": 6,
  "confidence": 0.84,
  "suggested_category": "food",
  "was_category_modified": false
}
```

## 14.3 为什么本地埋点很重要

因为你需要知道：
- 用户到底卡在哪一步
- 规则解析到底准不准
- 语音有没有带来更快输入
- OCR 是否值得继续投入

---

# 15. 测试策略

首版建议至少覆盖三层：单元测试、集成测试、UI 测试。

## 15.1 单元测试

重点测：
1. TextParseService
2. CategorySuggestService
3. StatsService
4. FeedbackService
5. 金额格式化工具
6. 日期区间工具

重点 case：
- 奶茶 18
- 午饭32
- 打车 14
- 昨天咖啡 25
- 瑞幸 28
- 滴滴打车 16.5
- 无金额输入
- 多数字输入
- OCR 噪音文本

## 15.2 集成测试

测试链路：
- 文本输入 → 解析 → 保存 → 首页刷新
- 语音转文字 mock → 解析 → 保存
- OCR mock lines → 生成草稿 → 保存

## 15.3 UI 测试

至少覆盖：
- 首次启动
- 首页打开
- 快速新增一条记录
- 编辑一条记录
- 删除一条记录

---

# 16. 性能目标

1. App 冷启动 < 2 秒
2. 文本解析 < 100ms
3. 保存记录 < 150ms
4. 首页统计加载 < 300ms（1000 条记录内）
5. 最近记录列表滚动流畅无卡顿

---

# 17. 错误处理与降级策略

## 17.1 文本解析失败

场景：用户只输入“奶茶”没有金额。

处理：
- 不报硬错误
- 提示“还差金额”
- 保留原文本，允许手动补录

## 17.2 语音权限被拒绝

处理：
- 展示说明文案
- 提供跳设置入口
- 不影响文字记账主链路

## 17.3 OCR 识别失败

处理：
- 提示“没识别到明确金额，可手动补充”
- 把 OCR 文本带入 note 供用户编辑

## 17.4 数据库异常

处理：
- 首页和列表页显示兜底错误态
- 使用 OSLog 记录错误
- 不让应用闪退

---

# 18. 版本规划

## 18.1 V0.1（核心可用版）

范围：
- 欢迎页
- 首页
- 文本快速记账
- 默认分类
- 记录列表
- 详情编辑
- 基础统计

## 18.2 V0.2（增强体验版）

范围：
- 语音输入
- 分类记忆
- 轻反馈
- 埋点事件
- 空状态优化

## 18.3 V0.3（MVP 1.5）

范围：
- 图片 OCR
- 支付截图识别
- 小票初版识别
- 数据导出预留

---

# 19. 4 周开发排期建议

## 第 1 周：基础工程与数据层

目标：搭好能跑通的工程底座。

交付：
1. SwiftUI 项目初始化
2. 路由和 Tab 结构
3. GRDB 集成
4. migrations 建立
5. categories / records 等基础表
6. 默认分类 seed 导入
7. 首页和快速记账页基础 UI 壳子

## 第 2 周：核心记账链路

目标：让文字记账完整跑通。

交付：
1. TextParseService
2. CategorySuggestService
3. Draft 草稿生成
4. 记录保存
5. 最近记录列表
6. 记录详情编辑/删除
7. 首页今日/本周/本月统计

## 第 3 周：体验增强

目标：提高可用性和留存验证能力。

交付：
1. 语音输入
2. 分类记忆
3. 轻反馈
4. 首次引导
5. 设置页
6. 本地埋点
7. 单元测试补齐

## 第 4 周：MVP 1.5 + 打磨

目标：准备 TestFlight 内测。

交付：
1. OCR 初版
2. OCR 失败兜底
3. UI 细节打磨
4. 空状态与错误态
5. UI 测试
6. TestFlight 发布准备

---

# 20. Codex 执行开发指令（可直接复制）

以下内容可直接给 Codex 作为实现说明：

```text
你要为一个 iOS 原生 SwiftUI 项目实现“低阻力记账 App”的 MVP。

目标不是做复杂财务软件，而是做一个让用户能用文本/语音快速记下一笔消费的极简记账工具。

请严格遵守以下技术约束：
1. 只做 iOS，不做 Android
2. 首版不接后端，不做账号，不做同步
3. 数据全部本地存储
4. 使用 SwiftUI + SQLite（优先 GRDB）
5. 文本解析、分类建议、轻反馈全部优先用规则实现，不接云端 AI
6. 语音识别使用 Apple Speech framework
7. OCR 使用 Apple Vision framework
8. 金额统一用 Int amountInCents 存储，不允许用 Double 直接入库
9. 架构采用 MVVM + Repository + Service
10. 所有关键链路必须可离线工作

请按以下优先级实现：
A. 基础工程结构
B. 数据库与 migration
C. 默认分类 seed
D. 文本快速记账链路
E. 记录列表与编辑
F. 首页统计
G. 语音输入
H. 轻反馈
I. OCR 初版

请先创建以下核心模块：
- DatabaseManager
- Migrations
- RecordRepository
- CategoryRepository
- TextParseService
- CategorySuggestService
- StatsService
- FeedbackService
- VoiceInputService
- OCRService
- QuickAddViewModel
- HomeViewModel

功能要求：
1. 用户输入“奶茶 18”“午饭 32”“打车 14”时，系统能自动解析金额、默认分类、备注、时间
2. 默认分类只需要：餐饮、交通、购物、娱乐、日用、医疗、住房、其他
3. 用户可以修改分类，修改后应记录到本地 alias memory，供后续复用
4. 首页展示今日、本周、本月支出，最近记录，分类占比，一条轻反馈
5. 所有统计都在本地完成
6. 语音输入转文字后复用文本解析逻辑
7. OCR 只做截图/小票初版识别，不追求复杂结构化识别

代码要求：
1. 模块边界清晰
2. 每个 Service 尽量保持单一职责
3. 给关键解析逻辑写单元测试
4. 避免过度设计，不要提前引入后端抽象
5. 保留后续扩展云同步和 AI 周报的空间，但首版不要实现

请先输出：
1. 项目目录结构
2. 数据表结构
3. 核心 model 定义
4. Service 接口设计
5. 首批应实现的文件清单
6. 然后开始分步骤实现
```

---

# 21. 首批文件清单建议

Codex 第一轮建议优先创建这些文件：

```text
LedgerLiteApp.swift
AppCoordinator.swift

Data/Database/DatabaseManager.swift
Data/Database/Migrations.swift

Data/Models/RecordEntity.swift
Data/Models/CategoryEntity.swift
Data/Models/ParseHistoryEntity.swift
Data/Models/AppSettingEntity.swift
Data/Models/CategoryRuleEntity.swift
Data/Models/CategoryAliasEntity.swift

Data/Repositories/RecordRepository.swift
Data/Repositories/CategoryRepository.swift
Data/Repositories/ParseHistoryRepository.swift
Data/Repositories/SettingsRepository.swift
Data/Repositories/AnalyticsRepository.swift

Domain/Models/Record.swift
Domain/Models/Category.swift
Domain/Models/ParseResult.swift
Domain/Models/DashboardSummary.swift
Domain/Models/FeedbackInsight.swift

Domain/Services/TextParseService.swift
Domain/Services/CategorySuggestService.swift
Domain/Services/StatsService.swift
Domain/Services/FeedbackService.swift
Domain/Services/VoiceInputService.swift
Domain/Services/OCRService.swift
Domain/Services/ReceiptParseService.swift
Domain/Services/DraftRecordBuilder.swift

Features/Home/HomeView.swift
Features/Home/HomeViewModel.swift
Features/QuickAdd/QuickAddView.swift
Features/QuickAdd/QuickAddViewModel.swift
Features/Records/RecordListView.swift
Features/Records/RecordDetailView.swift
Features/Stats/StatsView.swift
Features/Settings/SettingsView.swift
Features/Onboarding/OnboardingView.swift

Resources/Seeds/CategorySeed.json
Resources/Seeds/KeywordRules.json

Tests/Unit/TextParseServiceTests.swift
Tests/Unit/CategorySuggestServiceTests.swift
Tests/Unit/StatsServiceTests.swift
Tests/Unit/FeedbackServiceTests.swift
```

---

# 22. 未来扩展接口预留建议

虽然 MVP 不做后端，但建议接口层保留扩展空间。

## 22.1 可扩展方向

后续再做：
- iCloud 同步
- 自建后端同步
- AI 周报/月报
- 更复杂账单识别
- 多设备同步

## 22.2 当前只需要的预留方式

不是上来抽象一大层，而是：
1. Repository 接口清晰
2. Service 输入输出结构稳定
3. event 和 parse_history 保留原始数据

这样未来要扩展时，不需要推翻 MVP。

---

# 23. 风险与技术判断

## 23.1 最大风险不是技术，而是体验阻力

如果快速记账页做得像复杂表单，这个产品就失败了。

## 23.2 OCR 很容易投入过高

所以 OCR 必须放在 MVP 后半段，不要影响主链路。

## 23.3 分类精度早期不要追求完美

MVP 只要做到“多数情况能给出可接受默认值”，并支持一键修正，就够了。

## 23.4 不要为了未来扩展提前复杂化

你现在需要的是：
“最快验证低阻力记账是否成立。”

不是做一个完整的财务平台地基。

---

# 24. 最终技术路线结论

这个记账 App 的第一版，最优技术路线就是：

SwiftUI + SQLite/GRDB + 本地规则解析 + Apple Speech + Apple Vision + 本地统计 + 本地轻反馈

重点不是：
- AI 多强
- 报表多复杂
- 同步多完整

重点是：
- 能不能让用户 3 秒记下一笔
- 能不能比传统记账工具更不烦
- 能不能在单人开发和低成本下快速验证

如果这个核心成立，第二阶段再加后端、同步、AI 分析，才有意义。
