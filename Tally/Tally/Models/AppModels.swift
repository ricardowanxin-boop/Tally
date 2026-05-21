import Foundation
import SwiftUI

enum AppAppearance: String, Codable, CaseIterable, Identifiable {
    case system
    case light
    case dark

    var id: String { rawValue }

    var title: String {
        switch self {
        case .system:
            return L10n.string("appearance.system", fallback: "跟随系统")
        case .light:
            return L10n.string("appearance.light", fallback: "浅色")
        case .dark:
            return L10n.string("appearance.dark", fallback: "深色")
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .system:
            return nil
        case .light:
            return .light
        case .dark:
            return .dark
        }
    }
}

enum TallyCurrencyUnit: String, Codable, CaseIterable, Identifiable, Sendable {
    case cny
    case usd
    case rub
    case jpy
    case krw
    case hkd
    case eur
    case gbp
    case sgd
    case aud
    case cad
    case chf
    case nzd
    case inr
    case thb
    case myr
    case idr
    case php
    case vnd
    case aed
    case sar
    case zar
    case brl
    case mxn
    case twd

    var id: String { rawValue }

    var code: String {
        rawValue.uppercased()
    }

    var symbol: String {
        switch self {
        case .cny:
            return "¥"
        case .usd:
            return "$"
        case .rub:
            return "₽"
        case .jpy:
            return "¥"
        case .krw:
            return "₩"
        case .hkd:
            return "HK$"
        case .eur:
            return "€"
        case .gbp:
            return "£"
        case .sgd:
            return "S$"
        case .aud:
            return "A$"
        case .cad:
            return "C$"
        case .chf:
            return "CHF"
        case .nzd:
            return "NZ$"
        case .inr:
            return "₹"
        case .thb:
            return "฿"
        case .myr:
            return "RM"
        case .idr:
            return "Rp"
        case .php:
            return "₱"
        case .vnd:
            return "₫"
        case .aed:
            return "AED"
        case .sar:
            return "SAR"
        case .zar:
            return "R"
        case .brl:
            return "R$"
        case .mxn:
            return "MX$"
        case .twd:
            return "NT$"
        }
    }

    var localizedName: String {
        switch self {
        case .cny:
            return L10n.string("currency.cny", fallback: "人民币")
        case .usd:
            return L10n.string("currency.usd", fallback: "美元")
        case .rub:
            return L10n.string("currency.rub", fallback: "俄罗斯卢布")
        case .jpy:
            return L10n.string("currency.jpy", fallback: "日元")
        case .krw:
            return L10n.string("currency.krw", fallback: "韩元")
        case .hkd:
            return L10n.string("currency.hkd", fallback: "港币")
        case .eur:
            return L10n.string("currency.eur", fallback: "欧元")
        case .gbp:
            return L10n.string("currency.gbp", fallback: "英镑")
        case .sgd:
            return L10n.string("currency.sgd", fallback: "新加坡元")
        case .aud:
            return L10n.string("currency.aud", fallback: "澳元")
        case .cad:
            return L10n.string("currency.cad", fallback: "加拿大元")
        case .chf:
            return L10n.string("currency.chf", fallback: "瑞士法郎")
        case .nzd:
            return L10n.string("currency.nzd", fallback: "新西兰元")
        case .inr:
            return L10n.string("currency.inr", fallback: "印度卢比")
        case .thb:
            return L10n.string("currency.thb", fallback: "泰铢")
        case .myr:
            return L10n.string("currency.myr", fallback: "马来西亚林吉特")
        case .idr:
            return L10n.string("currency.idr", fallback: "印尼盾")
        case .php:
            return L10n.string("currency.php", fallback: "菲律宾比索")
        case .vnd:
            return L10n.string("currency.vnd", fallback: "越南盾")
        case .aed:
            return L10n.string("currency.aed", fallback: "阿联酋迪拉姆")
        case .sar:
            return L10n.string("currency.sar", fallback: "沙特里亚尔")
        case .zar:
            return L10n.string("currency.zar", fallback: "南非兰特")
        case .brl:
            return L10n.string("currency.brl", fallback: "巴西雷亚尔")
        case .mxn:
            return L10n.string("currency.mxn", fallback: "墨西哥比索")
        case .twd:
            return L10n.string("currency.twd", fallback: "新台币")
        }
    }

    var title: String {
        "\(localizedName) \(code)"
    }

    var cnyPerUnit: Decimal {
        switch self {
        case .cny:
            return Decimal(1)
        case .usd:
            return Self.decimal("7.25")
        case .rub:
            return Self.decimal("0.08")
        case .jpy:
            return Self.decimal("0.05")
        case .krw:
            return Self.decimal("0.0052")
        case .hkd:
            return Self.decimal("0.93")
        case .eur:
            return Self.decimal("7.85")
        case .gbp:
            return Self.decimal("9.15")
        case .sgd:
            return Self.decimal("5.40")
        case .aud:
            return Self.decimal("4.70")
        case .cad:
            return Self.decimal("5.30")
        case .chf:
            return Self.decimal("8.05")
        case .nzd:
            return Self.decimal("4.35")
        case .inr:
            return Self.decimal("0.087")
        case .thb:
            return Self.decimal("0.20")
        case .myr:
            return Self.decimal("1.55")
        case .idr:
            return Self.decimal("0.00045")
        case .php:
            return Self.decimal("0.13")
        case .vnd:
            return Self.decimal("0.000285")
        case .aed:
            return Self.decimal("1.98")
        case .sar:
            return Self.decimal("1.93")
        case .zar:
            return Self.decimal("0.40")
        case .brl:
            return Self.decimal("1.35")
        case .mxn:
            return Self.decimal("0.42")
        case .twd:
            return Self.decimal("0.22")
        }
    }

    var markers: [String] {
        switch self {
        case .cny:
            return ["CNY", "RMB", "人民币", "¥", "￥", "元", "块", "块钱"]
        case .usd:
            return ["USD", "US$", "$", "美元", "美金"]
        case .rub:
            return ["RUB", "₽", "俄罗斯卢布", "卢布"]
        case .jpy:
            return ["JPY", "日元", "円", "日币"]
        case .krw:
            return ["KRW", "₩", "韩元", "韩币"]
        case .hkd:
            return ["HKD", "HK$", "港币", "港元"]
        case .eur:
            return ["EUR", "€", "欧元"]
        case .gbp:
            return ["GBP", "£", "英镑"]
        case .sgd:
            return ["SGD", "S$", "新加坡元", "新币"]
        case .aud:
            return ["AUD", "A$", "澳元"]
        case .cad:
            return ["CAD", "C$", "加拿大元", "加元"]
        case .chf:
            return ["CHF", "瑞士法郎", "瑞郎"]
        case .nzd:
            return ["NZD", "NZ$", "新西兰元", "纽币"]
        case .inr:
            return ["INR", "₹", "印度卢比", "卢比"]
        case .thb:
            return ["THB", "฿", "泰铢"]
        case .myr:
            return ["MYR", "RM", "马来西亚林吉特", "林吉特", "马币"]
        case .idr:
            return ["IDR", "Rp", "印尼盾"]
        case .php:
            return ["PHP", "₱", "菲律宾比索", "菲币"]
        case .vnd:
            return ["VND", "₫", "越南盾"]
        case .aed:
            return ["AED", "阿联酋迪拉姆", "迪拉姆"]
        case .sar:
            return ["SAR", "沙特里亚尔", "里亚尔"]
        case .zar:
            return ["ZAR", "南非兰特", "兰特"]
        case .brl:
            return ["BRL", "R$", "巴西雷亚尔", "雷亚尔"]
        case .mxn:
            return ["MXN", "MX$", "墨西哥比索"]
        case .twd:
            return ["TWD", "NT$", "新台币", "台币"]
        }
    }

    var previous: TallyCurrencyUnit {
        let values = Self.allCases
        guard let index = values.firstIndex(of: self) else { return self }
        return values[(index + values.count - 1) % values.count]
    }

    var next: TallyCurrencyUnit {
        let values = Self.allCases
        guard let index = values.firstIndex(of: self) else { return self }
        return values[(index + 1) % values.count]
    }

    static func detected(in input: String) -> TallyCurrencyUnit? {
        let lowered = input.lowercased()
        let candidates = Self.allCases.flatMap { unit in
            unit.markers.map { marker in (unit, marker) }
        }
        .sorted { lhs, rhs in lhs.1.count > rhs.1.count }

        return candidates.first { _, marker in
            lowered.contains(marker.lowercased())
        }?.0
    }

    private static func decimal(_ rawValue: String) -> Decimal {
        Decimal(string: rawValue, locale: Locale(identifier: "en_US_POSIX")) ?? Decimal(1)
    }
}

enum StatsRangeScope: String, Codable, CaseIterable, Identifiable, Sendable {
    case week
    case month
    case year

    var id: String { rawValue }

    var title: String {
        switch self {
        case .week:
            return L10n.string("stats.scope.week", fallback: "周")
        case .month:
            return L10n.string("stats.scope.month", fallback: "月")
        case .year:
            return L10n.string("stats.scope.year", fallback: "年")
        }
    }

    var currentTitle: String {
        switch self {
        case .week:
            return L10n.string("stats.scope.current_week", fallback: "本周")
        case .month:
            return L10n.string("stats.scope.current_month", fallback: "本月")
        case .year:
            return L10n.string("stats.scope.current_year", fallback: "本年")
        }
    }

    var previousTitle: String {
        switch self {
        case .week:
            return L10n.string("stats.scope.previous_week", fallback: "上一周")
        case .month:
            return L10n.string("stats.scope.previous_month", fallback: "上一月")
        case .year:
            return L10n.string("stats.scope.previous_year", fallback: "上一年")
        }
    }

    var nextTitle: String {
        switch self {
        case .week:
            return L10n.string("stats.scope.next_week", fallback: "下一周")
        case .month:
            return L10n.string("stats.scope.next_month", fallback: "下一月")
        case .year:
            return L10n.string("stats.scope.next_year", fallback: "下一年")
        }
    }

    var calendarComponent: Calendar.Component {
        switch self {
        case .week:
            return .weekOfYear
        case .month:
            return .month
        case .year:
            return .year
        }
    }
}

struct AppSettings: Codable, Equatable {
    var appearance: AppAppearance = .system
    var compactMetrics = false
    var autoRefreshOnLaunch = true
    var enableHaptics = true
    var enableOCRBeta = true
    var hasSeenWelcome = false
    var displayCurrency: TallyCurrencyUnit = .cny
    var exchangeReferenceCurrency: TallyCurrencyUnit = .usd
    var profileAvatarFilename: String?

    init() {}

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        appearance = try container.decodeIfPresent(AppAppearance.self, forKey: .appearance) ?? .system
        compactMetrics = try container.decodeIfPresent(Bool.self, forKey: .compactMetrics) ?? false
        autoRefreshOnLaunch = try container.decodeIfPresent(Bool.self, forKey: .autoRefreshOnLaunch) ?? true
        enableHaptics = try container.decodeIfPresent(Bool.self, forKey: .enableHaptics) ?? true
        enableOCRBeta = try container.decodeIfPresent(Bool.self, forKey: .enableOCRBeta) ?? true
        hasSeenWelcome = try container.decodeIfPresent(Bool.self, forKey: .hasSeenWelcome) ?? false
        displayCurrency = try container.decodeIfPresent(TallyCurrencyUnit.self, forKey: .displayCurrency) ?? .cny
        exchangeReferenceCurrency = try container.decodeIfPresent(TallyCurrencyUnit.self, forKey: .exchangeReferenceCurrency) ?? .usd
        profileAvatarFilename = try container.decodeIfPresent(String.self, forKey: .profileAvatarFilename)
    }
}

struct FeatureFlags: Codable, Equatable {
    var showsComponentLab = true
    var enablesAppUpdateCheck = true
    var usesPersistentSnapshotCache = true
}

enum RecordKind: String, Codable, CaseIterable, Identifiable, Sendable {
    case expense
    case income

    var id: String { rawValue }

    var title: String {
        switch self {
        case .expense:
            return L10n.string("record.kind.expense", fallback: "支出")
        case .income:
            return L10n.string("record.kind.income", fallback: "收入")
        }
    }

    var sign: String {
        switch self {
        case .expense:
            return "-"
        case .income:
            return "+"
        }
    }
}

struct Category: Identifiable, Codable, Equatable, Sendable {
    var id: UUID
    var name: String
    var icon: String
    var tintHex: String
    var kind: RecordKind
    var sortOrder: Int
    var isSystem: Bool
    var createdAt: Date
    var updatedAt: Date

    var localizedName: String {
        guard isSystem else { return name }
        if let seed = SeedCatalog.defaultCategories.first(where: { $0.id == id }),
           seed.name != name {
            return name
        }

        switch id {
        case SeedCatalog.diningCategoryID:
            return L10n.string("category.dining", fallback: "餐饮")
        case SeedCatalog.commuteCategoryID:
            return L10n.string("category.commute", fallback: "通勤")
        case SeedCatalog.shoppingCategoryID:
            return L10n.string("category.shopping", fallback: "购物")
        case SeedCatalog.entertainmentCategoryID:
            return L10n.string("category.entertainment", fallback: "娱乐")
        case SeedCatalog.homeCategoryID:
            return L10n.string("category.home", fallback: "居家")
        case SeedCatalog.medicalCategoryID:
            return L10n.string("category.medical", fallback: "医疗")
        case SeedCatalog.incomeCategoryID:
            return L10n.string("category.income", fallback: "收入")
        case SeedCatalog.otherCategoryID:
            return L10n.string("category.other", fallback: "其他")
        default:
            return name
        }
    }
}

struct CategoryRule: Identifiable, Codable, Equatable, Sendable {
    var id: UUID
    var categoryID: UUID
    var keyword: String
    var priority: Int
    var createdAt: Date
    var updatedAt: Date
}

struct AmountCandidate: Identifiable, Codable, Equatable, Sendable {
    var id: UUID = UUID()
    var rawText: String
    var amountCents: Int64
    var source: String
}

struct RecordDraft: Codable, Equatable, Sendable {
    var sourceText: String
    var kind: RecordKind
    var amountCents: Int64?
    var categoryID: UUID?
    var suggestedCategoryID: UUID?
    var note: String
    var occurredAt: Date
    var createdAt: Date
    var updatedAt: Date

    init(
        sourceText: String = "",
        kind: RecordKind,
        amountCents: Int64? = nil,
        categoryID: UUID? = nil,
        suggestedCategoryID: UUID? = nil,
        note: String = "",
        occurredAt: Date = Date(),
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.sourceText = sourceText
        self.kind = kind
        self.amountCents = amountCents
        self.categoryID = categoryID
        self.suggestedCategoryID = suggestedCategoryID
        self.note = note
        self.occurredAt = occurredAt
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}

struct ParseResult: Codable, Equatable, Sendable {
    var originalText: String
    var normalizedText: String
    var draft: RecordDraft
    var suggestedCategory: Category?
    var amountCandidates: [AmountCandidate]
    var matchedKeywords: [String]
    var warnings: [String]
    var resolvedTimeDescription: String?

    var needsUserConfirmation: Bool {
        draft.amountCents == nil || amountCandidates.count > 1 || !warnings.isEmpty
    }

    var confidence: Double {
        guard draft.amountCents != nil else { return 0.25 }
        if amountCandidates.count > 1 { return 0.55 }
        if !matchedKeywords.isEmpty { return warnings.isEmpty ? 0.94 : 0.72 }
        return warnings.isEmpty ? 0.82 : 0.64
    }
}

struct LedgerRecord: Identifiable, Codable, Equatable, Sendable {
    var id: UUID
    var kind: RecordKind
    var amountCents: Int64
    var note: String
    var occurredAt: Date
    var category: Category
    var sourceText: String
    var createdAt: Date
    var updatedAt: Date
    var deletedAt: Date?

    var signedAmountCents: Int64 {
        kind == .expense ? -amountCents : amountCents
    }

    var isDeleted: Bool {
        deletedAt != nil
    }
}

struct DailyAmount: Identifiable, Codable, Equatable, Sendable {
    var date: Date
    var incomeCents: Int64
    var expenseCents: Int64

    var id: Date { date }

    var netCents: Int64 {
        incomeCents - expenseCents
    }
}

struct CategoryBreakdown: Identifiable, Codable, Equatable, Sendable {
    var category: Category
    var amountCents: Int64
    var recordCount: Int
    var ratio: Double

    var id: UUID { category.id }
}

struct FeedbackInsight: Codable, Equatable, Sendable {
    enum Kind: String, Codable, Sendable {
        case empty
        case streak
        case todayCount
        case topCategory
        case encouragement
    }

    var kind: Kind
    var message: String

    static let empty = FeedbackInsight(
        kind: .empty,
        message: L10n.string("feedback.empty", fallback: "先记下第一笔，首页就会开始变得有内容。")
    )
}

struct DashboardSummary: Codable, Equatable, Sendable {
    var referenceDate: Date
    var monthIncomeCents: Int64
    var monthExpenseCents: Int64
    var weekIncomeCents: Int64
    var weekExpenseCents: Int64
    var todayIncomeCents: Int64
    var todayExpenseCents: Int64
    var recentRecords: [LedgerRecord]
    var last7Days: [DailyAmount]
    var topExpenseCategories: [CategoryBreakdown]
    var feedbackInsight: FeedbackInsight

    var monthNetCents: Int64 {
        monthIncomeCents - monthExpenseCents
    }

    static func empty(referenceDate: Date) -> DashboardSummary {
        DashboardSummary(
            referenceDate: referenceDate,
            monthIncomeCents: 0,
            monthExpenseCents: 0,
            weekIncomeCents: 0,
            weekExpenseCents: 0,
            todayIncomeCents: 0,
            todayExpenseCents: 0,
            recentRecords: [],
            last7Days: [],
            topExpenseCategories: [],
            feedbackInsight: .empty
        )
    }
}

struct StatsSnapshot: Codable, Equatable, Sendable {
    var referenceDate: Date
    var scope: StatsRangeScope
    var rangeStart: Date
    var rangeEnd: Date
    var totalIncomeCents: Int64
    var totalExpenseCents: Int64
    var recordCount: Int
    var averageDailyExpenseCents: Int64
    var highestExpenseRecordCents: Int64
    var highestExpenseRecordNote: String?
    var highestExpenseRecordDate: Date?
    var dailyAmounts: [DailyAmount]
    var expenseByCategory: [CategoryBreakdown]
    var incomeByCategory: [CategoryBreakdown]

    var netCents: Int64 {
        totalIncomeCents - totalExpenseCents
    }

    static func empty(referenceDate: Date, scope: StatsRangeScope = .month) -> StatsSnapshot {
        StatsSnapshot(
            referenceDate: referenceDate,
            scope: scope,
            rangeStart: referenceDate,
            rangeEnd: referenceDate,
            totalIncomeCents: 0,
            totalExpenseCents: 0,
            recordCount: 0,
            averageDailyExpenseCents: 0,
            highestExpenseRecordCents: 0,
            highestExpenseRecordNote: nil,
            highestExpenseRecordDate: nil,
            dailyAmounts: [],
            expenseByCategory: [],
            incomeByCategory: []
        )
    }
}

enum SnapshotStatus: String, Codable, CaseIterable {
    case ready
    case syncing
    case offline

    var title: String {
        switch self {
        case .ready:
            return L10n.string("snapshot.status.ready", fallback: "已就绪")
        case .syncing:
            return L10n.string("snapshot.status.syncing", fallback: "刷新中")
        case .offline:
            return L10n.string("snapshot.status.offline", fallback: "离线可用")
        }
    }

    var detail: String {
        switch self {
        case .ready:
            return L10n.string("snapshot.detail.ready", fallback: "本地账本已连接 SQLite，可直接完成输入解析、保存和统计。")
        case .syncing:
            return L10n.string("snapshot.detail.syncing", fallback: "正在刷新首页摘要。")
        case .offline:
            return L10n.string("snapshot.detail.offline", fallback: "当前展示本地持久化结果，无需联网。")
        }
    }
}

struct DashboardMetric: Identifiable, Codable, Equatable {
    let id: String
    let title: String
    let value: String
    let tintHex: String
}

struct QuickActionItem: Identifiable, Codable, Equatable {
    let id: String
    let title: String
    let subtitle: String
    let systemImage: String
    let feedbackMessage: String
}

struct ActivityItem: Identifiable, Codable, Equatable {
    let id: String
    let title: String
    let detail: String
    let timestamp: Date
}

struct TemplateSnapshot: Codable, Equatable {
    var headline: String
    var subheadline: String
    var status: SnapshotStatus
    var metrics: [DashboardMetric]
    var quickActions: [QuickActionItem]
    var timeline: [ActivityItem]
    var featuredNote: String
    var updatedAt: Date
}
