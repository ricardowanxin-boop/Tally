import Foundation

struct TextParseService {
    private let calendar: Calendar
    private let categorySuggestService: CategorySuggestService
    private let draftRecordBuilder: DraftRecordBuilder

    init(
        calendar: Calendar = .tallyDefault,
        categorySuggestService: CategorySuggestService = CategorySuggestService(),
        draftRecordBuilder: DraftRecordBuilder = DraftRecordBuilder()
    ) {
        self.calendar = calendar
        self.categorySuggestService = categorySuggestService
        self.draftRecordBuilder = draftRecordBuilder
    }

    func parse(
        _ text: String,
        categories: [Category],
        rules: [CategoryRule],
        referenceDate: Date = Date()
    ) -> ParseResult {
        let originalText = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let normalizedText = Self.normalize(text)
        let kind = categorySuggestService.detectKind(in: normalizedText)
        let suggestion = categorySuggestService.suggestCategory(
            in: normalizedText,
            kind: kind,
            categories: categories,
            rules: rules
        )
        let timeResolution = resolveTime(in: normalizedText, referenceDate: referenceDate)
        let amountCandidates = extractAmountCandidates(from: normalizedText)

        var warnings: [String] = []
        if amountCandidates.isEmpty {
            warnings.append("未识别到明确金额，请手动填写。")
        } else if amountCandidates.count > 1 {
            warnings.append("识别到多个金额候选，请手动确认后再保存。")
        }

        let draft = draftRecordBuilder.build(
            originalText: originalText,
            kind: kind,
            amountCandidates: amountCandidates,
            suggestedCategory: suggestion.category,
            occurredAt: timeResolution.date
        )

        return ParseResult(
            originalText: originalText,
            normalizedText: normalizedText,
            draft: draft,
            suggestedCategory: suggestion.category,
            amountCandidates: amountCandidates,
            matchedKeywords: suggestion.matchedKeywords,
            warnings: warnings,
            resolvedTimeDescription: timeResolution.description
        )
    }

    private func extractAmountCandidates(from text: String) -> [AmountCandidate] {
        let currencyToken = #"¥|￥|\$|€|us\$|hk\$|rmb|cny|usd|eur|hkd|jpy|人民币|美元|美金|欧元|港币|港元|日元|日币"#
        let pattern = #"(?:(?:"# + currencyToken + #")\s*)?(\d{1,6}(?:[.,]\d{1,2})?)(?:\s*(?:"# + currencyToken + #"|元|块钱|块))?"#
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else {
            return []
        }

        let nsText = text as NSString
        let matches = regex.matches(in: text, range: NSRange(location: 0, length: nsText.length))
        let rankedCandidates = matches.compactMap { match -> (AmountCandidate, Int)? in
            let fullRange = match.range(at: 0)
            let numberRange = match.range(at: 1)
            guard fullRange.location != NSNotFound, numberRange.location != NSNotFound else { return nil }
            guard !looksLikeDateOrTime(text: text, numberRange: numberRange) else { return nil }

            let rawText = nsText.substring(with: fullRange)
            let numberText = nsText.substring(with: numberRange)
                .replacingOccurrences(of: ",", with: "")
            guard let amountCents = TallyAmountCodec.cents(from: rawText) ?? DraftRecordBuilder.cents(from: numberText) else {
                return nil
            }

            let tailThreshold = max(0, nsText.length - 6)
            let isNearTail = fullRange.location + fullRange.length >= tailThreshold
            let hasCurrencyUnit = rawText.contains("元")
                || rawText.contains("块")
                || rawText.contains("¥")
                || rawText.contains("￥")
                || rawText.localizedCaseInsensitiveContains("rmb")
                || rawText.localizedCaseInsensitiveContains("cny")
                || rawText.localizedCaseInsensitiveContains("usd")
                || rawText.localizedCaseInsensitiveContains("eur")
                || rawText.localizedCaseInsensitiveContains("hkd")
                || rawText.localizedCaseInsensitiveContains("jpy")
                || rawText.contains("$")
                || rawText.contains("€")

            var score = 0
            if hasCurrencyUnit { score += 40 }
            if rawText.contains(".") { score += 8 }
            if isNearTail { score += 16 }
            if numberText.count >= 3 { score += 4 }

            return (
                AmountCandidate(rawText: rawText, amountCents: amountCents, source: "text"),
                score
            )
        }

        var deduplicated: [String: (AmountCandidate, Int)] = [:]
        for (candidate, score) in rankedCandidates {
            let key = "\(candidate.rawText)-\(candidate.amountCents)"
            if let existing = deduplicated[key], existing.1 >= score {
                continue
            }
            deduplicated[key] = (candidate, score)
        }

        return deduplicated.values
            .sorted { lhs, rhs in
                if lhs.1 == rhs.1 {
                    return lhs.0.amountCents > rhs.0.amountCents
                }
                return lhs.1 > rhs.1
            }
            .map(\.0)
    }

    private func looksLikeDateOrTime(text: String, numberRange: NSRange) -> Bool {
        let nsText = text as NSString
        let lowerIndex = numberRange.location
        let upperIndex = numberRange.location + numberRange.length

        func scalar(at index: Int) -> UnicodeScalar? {
            guard index >= 0, index < nsText.length else { return nil }
            return UnicodeScalar(nsText.character(at: index))
        }

        let previous = scalar(at: lowerIndex - 1).map(String.init)
        let next = scalar(at: upperIndex).map(String.init)

        if previous == ":" || previous == "：" || next == ":" || next == "：" {
            return true
        }

        if next == "点" || next == "分" || next == "月" || next == "日" || next == "号" {
            return true
        }

        if previous == "/" || previous == "-" || next == "/" || next == "-" {
            return true
        }

        if previous == "年" || previous == "月" {
            return true
        }

        return false
    }

    private func resolveTime(in text: String, referenceDate: Date) -> ResolvedTime {
        if text.contains("刚刚") {
            return ResolvedTime(date: referenceDate, description: "刚刚")
        }

        let startOfToday = calendar.startOfDay(for: referenceDate)
        let dayOffset: Int
        let dayDescription: String
        if text.contains("前天") {
            dayOffset = -2
            dayDescription = "前天"
        } else if text.contains("昨天") {
            dayOffset = -1
            dayDescription = "昨天"
        } else {
            dayOffset = 0
            dayDescription = "今天"
        }

        let baseDay = calendar.date(byAdding: .day, value: dayOffset, to: startOfToday) ?? startOfToday
        let period = TimePeriod(text: text)
        let explicitTime = explicitClockTime(in: text, period: period)

        let resolvedDate: Date
        if let explicitTime {
            resolvedDate = calendar.date(
                bySettingHour: explicitTime.hour,
                minute: explicitTime.minute,
                second: 0,
                of: baseDay
            ) ?? baseDay
        } else if let period {
            resolvedDate = calendar.date(
                bySettingHour: period.defaultHour,
                minute: period.defaultMinute,
                second: 0,
                of: baseDay
            ) ?? baseDay
        } else if dayOffset == 0 {
            resolvedDate = referenceDate
        } else {
            resolvedDate = calendar.date(bySettingHour: 12, minute: 0, second: 0, of: baseDay) ?? baseDay
        }

        let description: String
        if let explicitTime {
            description = "\(dayDescription) \(String(format: "%02d:%02d", explicitTime.hour, explicitTime.minute))"
        } else if let period {
            description = "\(dayDescription)\(period.rawValue)"
        } else {
            description = dayDescription
        }

        return ResolvedTime(date: resolvedDate, description: description)
    }

    private func explicitClockTime(in text: String, period: TimePeriod?) -> ClockTime? {
        let clockPatterns: [(String, (NSTextCheckingResult, NSString) -> ClockTime?)] = [
            (#"(\d{1,2})\s*[:：]\s*(\d{1,2})"#, { match, nsText in
                guard
                    let hour = Int(nsText.substring(with: match.range(at: 1))),
                    let minute = Int(nsText.substring(with: match.range(at: 2)))
                else {
                    return nil
                }
                return ClockTime(hour: hour, minute: minute).adjusted(for: period)
            }),
            (#"(\d{1,2})\s*点\s*半"#, { match, nsText in
                guard let hour = Int(nsText.substring(with: match.range(at: 1))) else {
                    return nil
                }
                return ClockTime(hour: hour, minute: 30).adjusted(for: period)
            }),
            (#"(\d{1,2})\s*点\s*(\d{1,2})\s*分?"#, { match, nsText in
                guard
                    let hour = Int(nsText.substring(with: match.range(at: 1))),
                    let minute = Int(nsText.substring(with: match.range(at: 2)))
                else {
                    return nil
                }
                return ClockTime(hour: hour, minute: minute).adjusted(for: period)
            }),
            (#"(\d{1,2})\s*点"#, { match, nsText in
                guard let hour = Int(nsText.substring(with: match.range(at: 1))) else {
                    return nil
                }
                return ClockTime(hour: hour, minute: 0).adjusted(for: period)
            })
        ]

        let nsText = text as NSString
        let fullRange = NSRange(location: 0, length: nsText.length)

        for (pattern, transform) in clockPatterns {
            guard let regex = try? NSRegularExpression(pattern: pattern) else { continue }
            if let match = regex.firstMatch(in: text, range: fullRange), let time = transform(match, nsText) {
                return time
            }
        }

        return nil
    }

    private static func normalize(_ text: String) -> String {
        let halfwidth = text.applyingTransform(.fullwidthToHalfwidth, reverse: false) ?? text
        return halfwidth
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
    }
}

struct CategorySuggestService {
    private let incomeKeywords = [
        "工资", "薪资", "奖金", "收入", "收款", "收到", "入账", "到账",
        "报销", "退款", "返现", "分红", "利息", "佣金", "转我", "转给我",
        "卖闲置", "闲置出", "出售", "回款", "收回", "借款还我", "还我"
    ]

    func detectKind(in text: String) -> RecordKind {
        incomeKeywords.contains(where: { text.contains($0) }) ? .income : .expense
    }

    func suggestCategory(
        in text: String,
        kind: RecordKind,
        categories: [Category],
        rules: [CategoryRule]
    ) -> CategorySuggestion {
        let categoryByID = Dictionary(uniqueKeysWithValues: categories.map { ($0.id, $0) })
        var scores: [UUID: Int] = [:]
        var matchedKeywords: [UUID: [String]] = [:]

        for rule in rules {
            guard text.contains(rule.keyword.lowercased()) else { continue }
            guard let category = categoryByID[rule.categoryID], category.kind == kind else { continue }
            scores[category.id, default: 0] += rule.priority
            matchedKeywords[category.id, default: []].append(rule.keyword)
        }

        let bestCategoryID = scores.max { lhs, rhs in
            if lhs.value == rhs.value {
                let lhsSort = categoryByID[lhs.key]?.sortOrder ?? .max
                let rhsSort = categoryByID[rhs.key]?.sortOrder ?? .max
                return lhsSort > rhsSort
            }
            return lhs.value < rhs.value
        }?.key

        if let bestCategoryID, let category = categoryByID[bestCategoryID] {
            return CategorySuggestion(
                category: category,
                matchedKeywords: matchedKeywords[bestCategoryID] ?? []
            )
        }

        let fallbackCategory = defaultCategory(for: kind, categories: categories)
        return CategorySuggestion(
            category: fallbackCategory,
            matchedKeywords: []
        )
    }

    private func defaultCategory(for kind: RecordKind, categories: [Category]) -> Category? {
        let preferredName = kind == .income ? "收入" : "其他"
        return categories.first(where: { $0.kind == kind && $0.name == preferredName })
            ?? categories.first(where: { $0.kind == kind })
    }
}

struct DraftRecordBuilder {
    func build(
        originalText: String,
        kind: RecordKind,
        amountCandidates: [AmountCandidate],
        suggestedCategory: Category?,
        occurredAt: Date
    ) -> RecordDraft {
        let timestamp = Date()
        return RecordDraft(
            sourceText: originalText,
            kind: kind,
            amountCents: amountCandidates.first?.amountCents,
            categoryID: suggestedCategory?.id,
            suggestedCategoryID: suggestedCategory?.id,
            note: buildNote(
                originalText: originalText,
                amountCandidates: amountCandidates,
                fallbackCategoryName: suggestedCategory?.name
            ),
            occurredAt: occurredAt,
            createdAt: timestamp,
            updatedAt: timestamp
        )
    }

    func buildNote(
        originalText: String,
        amountCandidates: [AmountCandidate],
        fallbackCategoryName: String?
    ) -> String {
        var cleaned = originalText
        let timeTokens = ["今天", "昨天", "前天", "上午", "中午", "下午", "晚上", "今晚", "今早", "早上", "刚刚"]
        let noiseTokens = ["记一笔", "记账", "支出", "消费", "花了", "花费", "收入", "入账", "收到", "付款", "支付", "用了"]

        for candidate in amountCandidates {
            cleaned = cleaned.replacingOccurrences(of: candidate.rawText, with: " ", options: [.caseInsensitive])
        }

        for token in timeTokens + noiseTokens {
            cleaned = cleaned.replacingOccurrences(of: token, with: " ", options: [.caseInsensitive])
        }

        let regexPatterns = [
            #"\d{1,2}\s*[:：]\s*\d{1,2}"#,
            #"\d{1,2}\s*点\s*半"#,
            #"\d{1,2}\s*点\s*\d{1,2}\s*分?"#,
            #"\d{1,2}\s*点"#
        ]

        for pattern in regexPatterns {
            cleaned = cleaned.replacingOccurrences(of: pattern, with: " ", options: [.regularExpression])
        }

        cleaned = cleaned
            .replacingOccurrences(of: #"[，,。.!！?？]+"#, with: " ", options: [.regularExpression])
            .replacingOccurrences(of: #"\s+"#, with: " ", options: [.regularExpression])
            .trimmingCharacters(in: .whitespacesAndNewlines)

        return cleaned.isEmpty ? (fallbackCategoryName ?? "待补充备注") : cleaned
    }

    static func cents(from numberText: String) -> Int64? {
        let sanitized: String
        if numberText.contains(","), !numberText.contains("."),
           numberText.filter({ $0 == "," }).count == 1 {
            sanitized = numberText.replacingOccurrences(of: ",", with: ".")
        } else {
            sanitized = numberText.replacingOccurrences(of: ",", with: "")
        }
        guard let decimal = Decimal(string: sanitized) else { return nil }
        let centsDecimal = decimal * Decimal(100)
        return NSDecimalNumber(decimal: centsDecimal.rounded(scale: 0)).int64Value
    }
}

struct StatsService {
    private let calendar: Calendar
    private let feedbackService: FeedbackService

    init(calendar: Calendar = .tallyDefault, feedbackService: FeedbackService = FeedbackService()) {
        self.calendar = calendar
        self.feedbackService = feedbackService
    }

    func makeDashboardSummary(records: [LedgerRecord], referenceDate: Date) -> DashboardSummary {
        let monthInterval = calendar.dateInterval(of: .month, for: referenceDate)
            ?? DateInterval(start: calendar.startOfDay(for: referenceDate), duration: 24 * 60 * 60)
        let weekInterval = calendar.dateInterval(of: .weekOfYear, for: referenceDate)
            ?? DateInterval(start: calendar.startOfDay(for: referenceDate), duration: 7 * 24 * 60 * 60)
        let todayStart = calendar.startOfDay(for: referenceDate)
        let tomorrowStart = calendar.date(byAdding: .day, value: 1, to: todayStart) ?? referenceDate
        let last7Start = calendar.date(byAdding: .day, value: -6, to: todayStart) ?? todayStart
        let weekEnd = min(weekInterval.end, tomorrowStart)

        let monthRecords = records.filter { $0.occurredAt >= monthInterval.start && $0.occurredAt < tomorrowStart }
        let weekRecords = records.filter { $0.occurredAt >= weekInterval.start && $0.occurredAt < weekEnd }
        let todayRecords = monthRecords.filter { $0.occurredAt >= todayStart && $0.occurredAt < tomorrowStart }
        let recentRecords = records.sorted { $0.occurredAt > $1.occurredAt }.prefix(8)
        let last7Records = records.filter { $0.occurredAt >= last7Start && $0.occurredAt < tomorrowStart }
        let topExpenseCategories = categoryBreakdown(for: monthRecords, kind: .expense)

        return DashboardSummary(
            referenceDate: referenceDate,
            monthIncomeCents: totalAmount(for: monthRecords, kind: .income),
            monthExpenseCents: totalAmount(for: monthRecords, kind: .expense),
            weekIncomeCents: totalAmount(for: weekRecords, kind: .income),
            weekExpenseCents: totalAmount(for: weekRecords, kind: .expense),
            todayIncomeCents: totalAmount(for: todayRecords, kind: .income),
            todayExpenseCents: totalAmount(for: todayRecords, kind: .expense),
            recentRecords: Array(recentRecords),
            last7Days: dailyAmounts(from: last7Records, start: last7Start, end: todayStart),
            topExpenseCategories: topExpenseCategories,
            feedbackInsight: feedbackService.generateDashboardFeedback(
                records: records,
                todayRecords: todayRecords,
                topExpenseCategories: topExpenseCategories,
                referenceDate: referenceDate,
                calendar: calendar
            )
        )
    }

    func makeStatsSnapshot(
        records: [LedgerRecord],
        referenceDate: Date,
        scope: StatsRangeScope = .month
    ) -> StatsSnapshot {
        let rangeInterval = calendar.dateInterval(of: scope.calendarComponent, for: referenceDate)
            ?? DateInterval(start: calendar.startOfDay(for: referenceDate), duration: 24 * 60 * 60)
        let today = Date()
        let isCurrentRange = calendar.isDate(referenceDate, equalTo: today, toGranularity: scope.calendarComponent)
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: today)) ?? rangeInterval.end
        let inclusiveEndDate = isCurrentRange ? min(rangeInterval.end, tomorrow) : rangeInterval.end
        let rangedRecords = records.filter { $0.occurredAt >= rangeInterval.start && $0.occurredAt < inclusiveEndDate }
        let dayCount = max(1, calendar.dateComponents([.day], from: rangeInterval.start, to: inclusiveEndDate).day ?? 1)
        let totalExpense = totalAmount(for: rangedRecords, kind: .expense)
        let highestExpenseRecord = rangedRecords
            .filter { $0.kind == .expense }
            .max {
                if $0.amountCents == $1.amountCents {
                    return $0.occurredAt < $1.occurredAt
                }
                return $0.amountCents < $1.amountCents
            }
        let lastIncludedDay = calendar.date(byAdding: .day, value: -1, to: inclusiveEndDate)
            .map(calendar.startOfDay(for:)) ?? calendar.startOfDay(for: referenceDate)

        return StatsSnapshot(
            referenceDate: referenceDate,
            scope: scope,
            rangeStart: rangeInterval.start,
            rangeEnd: inclusiveEndDate,
            totalIncomeCents: totalAmount(for: rangedRecords, kind: .income),
            totalExpenseCents: totalExpense,
            recordCount: rangedRecords.count,
            averageDailyExpenseCents: totalExpense / Int64(dayCount),
            highestExpenseRecordCents: highestExpenseRecord?.amountCents ?? 0,
            highestExpenseRecordNote: highestExpenseRecord?.note,
            highestExpenseRecordDate: highestExpenseRecord?.occurredAt,
            dailyAmounts: dailyAmounts(
                from: rangedRecords,
                start: rangeInterval.start,
                end: lastIncludedDay
            ),
            expenseByCategory: categoryBreakdown(for: rangedRecords, kind: .expense),
            incomeByCategory: categoryBreakdown(for: rangedRecords, kind: .income)
        )
    }

    private func totalAmount(for records: [LedgerRecord], kind: RecordKind) -> Int64 {
        records
            .filter { $0.kind == kind }
            .reduce(into: Int64.zero) { partialResult, record in
                partialResult += record.amountCents
            }
    }

    private func dailyAmounts(from records: [LedgerRecord], start: Date, end: Date) -> [DailyAmount] {
        var grouped: [Date: DailyAmount] = [:]
        for record in records {
            let bucketDate = calendar.startOfDay(for: record.occurredAt)
            var bucket = grouped[bucketDate] ?? DailyAmount(date: bucketDate, incomeCents: 0, expenseCents: 0)
            if record.kind == .income {
                bucket.incomeCents += record.amountCents
            } else {
                bucket.expenseCents += record.amountCents
            }
            grouped[bucketDate] = bucket
        }

        var dates: [Date] = []
        var cursor = calendar.startOfDay(for: start)
        let endDate = calendar.startOfDay(for: end)

        while cursor <= endDate {
            dates.append(cursor)
            cursor = calendar.date(byAdding: .day, value: 1, to: cursor) ?? cursor.addingTimeInterval(24 * 60 * 60)
        }

        return dates.map { grouped[$0] ?? DailyAmount(date: $0, incomeCents: 0, expenseCents: 0) }
    }

    private func categoryBreakdown(for records: [LedgerRecord], kind: RecordKind) -> [CategoryBreakdown] {
        let targetRecords = records.filter { $0.kind == kind }
        let total = max(Int64(1), targetRecords.reduce(into: Int64.zero) { $0 += $1.amountCents })

        var grouped: [UUID: (Category, Int64, Int)] = [:]
        for record in targetRecords {
            let existing = grouped[record.category.id] ?? (record.category, 0, 0)
            grouped[record.category.id] = (
                existing.0,
                existing.1 + record.amountCents,
                existing.2 + 1
            )
        }

        return grouped.values
            .map { category, amount, count in
                CategoryBreakdown(
                    category: category,
                    amountCents: amount,
                    recordCount: count,
                    ratio: Double(amount) / Double(total)
                )
            }
            .sorted {
                if $0.amountCents == $1.amountCents {
                    return $0.category.sortOrder < $1.category.sortOrder
                }
                return $0.amountCents > $1.amountCents
            }
    }
}

struct FeedbackService {
    func generateDashboardFeedback(
        records: [LedgerRecord],
        todayRecords: [LedgerRecord],
        topExpenseCategories: [CategoryBreakdown],
        referenceDate: Date,
        calendar: Calendar = .tallyDefault
    ) -> FeedbackInsight {
        let activeRecords = records.filter { !$0.isDeleted }
        guard !activeRecords.isEmpty else {
            return .empty
        }

        let streak = currentRecordStreak(records: activeRecords, referenceDate: referenceDate, calendar: calendar)
        if streak >= 2 {
            return FeedbackInsight(
                kind: .streak,
                message: L10n.string(
                    "feedback.streak",
                    fallback: "已经连续记录 \(streak) 天，账本正在变清楚。"
                )
            )
        }

        if !todayRecords.isEmpty {
            return FeedbackInsight(
                kind: .todayCount,
                message: L10n.string(
                    "feedback.today_count",
                    fallback: "今天已经记了 \(todayRecords.count) 笔，继续保持这个轻量节奏。"
                )
            )
        }

        if let topCategory = topExpenseCategories.first {
            return FeedbackInsight(
                kind: .topCategory,
                message: L10n.string(
                    "feedback.top_category",
                    fallback: "这月主要花在 \(topCategory.category.localizedName)，先把节奏记清楚。"
                )
            )
        }

        return FeedbackInsight(
            kind: .encouragement,
            message: L10n.string("feedback.encouragement", fallback: "继续记几笔，Tally 会慢慢给出更有用的本地反馈。")
        )
    }

    private func currentRecordStreak(
        records: [LedgerRecord],
        referenceDate: Date,
        calendar: Calendar
    ) -> Int {
        let recordDays = Set(records.map { calendar.startOfDay(for: $0.occurredAt) })
        var cursor = calendar.startOfDay(for: referenceDate)
        var streak = 0

        while recordDays.contains(cursor) {
            streak += 1
            guard let previousDay = calendar.date(byAdding: .day, value: -1, to: cursor) else {
                break
            }
            cursor = previousDay
        }

        return streak
    }
}

actor LedgerSnapshotRepository {
    private let store: LedgerStore

    init(store: LedgerStore = LedgerStore()) {
        self.store = store
    }

    func loadSnapshot() async -> TemplateSnapshot {
        try? await store.bootstrap()
        return await makeSnapshot(status: .ready)
    }

    func refreshSnapshot(current: TemplateSnapshot?) async -> TemplateSnapshot {
        try? await store.bootstrap()
        try? await Task.sleep(for: .milliseconds(180))
        return await makeSnapshot(status: .ready)
    }

    func resetSnapshot() async -> TemplateSnapshot {
        try? await store.bootstrap()
        return await makeSnapshot(status: .ready)
    }

    private func makeSnapshot(status: SnapshotStatus) async -> TemplateSnapshot {
        let referenceDate = Date()
        guard let summary = try? await store.dashboardSummary(referenceDate: referenceDate) else {
            return emptyLedgerSnapshot(status: .offline, referenceDate: referenceDate)
        }

        let headline: String
        let featuredNote: String
        if summary.recentRecords.isEmpty {
            headline = "记下第一笔，首页就能读到真实数据"
            featuredNote = "试试输入：今天午饭 32，昨天下午打车 26.5，工资入账 12000。"
        } else {
            headline = "本月已记录 \(summary.recentRecords.count) 笔最近流水"
            featuredNote = summary.feedbackInsight.message
        }

        return TemplateSnapshot(
            headline: headline,
            subheadline: "文字输入会先生成解析草稿，再由 SQLite 本地账本提供首页摘要与统计结果。",
            status: status,
            metrics: [
                DashboardMetric(id: "expense", title: "本月支出", value: JSONFileStore.yuanString(from: summary.monthExpenseCents), tintHex: "#F97316"),
                DashboardMetric(id: "income", title: "本月收入", value: JSONFileStore.yuanString(from: summary.monthIncomeCents), tintHex: "#22C55E"),
                DashboardMetric(id: "today", title: "今日支出", value: JSONFileStore.yuanString(from: summary.todayExpenseCents), tintHex: "#0EA5E9")
            ],
            quickActions: [
                QuickActionItem(
                    id: "refresh-data",
                    title: "刷新首页摘要",
                    subtitle: "重新聚合本地 SQLite 流水",
                    systemImage: "arrow.clockwise",
                    feedbackMessage: "首页摘要已刷新。"
                ),
                QuickActionItem(
                    id: "open-components",
                    title: "查看组件页",
                    subtitle: "继续联调旧模板页和新数据模型",
                    systemImage: "square.grid.2x2",
                    feedbackMessage: "已经切换到组件页。"
                ),
                QuickActionItem(
                    id: "open-settings",
                    title: "打开设置",
                    subtitle: "检查调试开关和外观偏好",
                    systemImage: "gearshape.2",
                    feedbackMessage: "已经切换到设置页。"
                )
            ],
            timeline: makeTimeline(from: summary.recentRecords),
            featuredNote: featuredNote,
            updatedAt: referenceDate
        )
    }

    private func makeTimeline(from records: [LedgerRecord]) -> [ActivityItem] {
        if records.isEmpty {
            return []
        }

        return records.prefix(5).map { record in
            ActivityItem(
                id: record.id.uuidString,
                title: "\(record.category.name) \(record.kind.sign)\(JSONFileStore.yuanString(from: record.amountCents))",
                detail: record.note,
                timestamp: record.occurredAt
            )
        }
    }

    private func emptyLedgerSnapshot(status: SnapshotStatus, referenceDate: Date) -> TemplateSnapshot {
        TemplateSnapshot(
            headline: "本地账本暂无记录",
            subheadline: "添加第一笔收支后，这里会展示 SQLite 本地账本聚合出的真实摘要。",
            status: status,
            metrics: [
                DashboardMetric(id: "expense", title: "本月支出", value: JSONFileStore.yuanString(from: 0), tintHex: "#F97316"),
                DashboardMetric(id: "income", title: "本月收入", value: JSONFileStore.yuanString(from: 0), tintHex: "#22C55E"),
                DashboardMetric(id: "today", title: "今日支出", value: JSONFileStore.yuanString(from: 0), tintHex: "#0EA5E9")
            ],
            quickActions: [
                QuickActionItem(
                    id: "refresh-data",
                    title: "刷新首页摘要",
                    subtitle: "重新聚合本地 SQLite 流水",
                    systemImage: "arrow.clockwise",
                    feedbackMessage: "首页摘要已刷新。"
                ),
                QuickActionItem(
                    id: "open-settings",
                    title: "打开设置",
                    subtitle: "检查本地账本和应用偏好",
                    systemImage: "gearshape.2",
                    feedbackMessage: "已经切换到设置页。"
                )
            ],
            timeline: [],
            featuredNote: "没有可读取的本地流水时，时间线保持为空。",
            updatedAt: referenceDate
        )
    }
}

struct CategorySuggestion {
    let category: Category?
    let matchedKeywords: [String]
}

private struct ResolvedTime {
    let date: Date
    let description: String
}

private struct ClockTime {
    let hour: Int
    let minute: Int

    func adjusted(for period: TimePeriod?) -> ClockTime {
        guard let period else { return self }

        switch period {
        case .morning:
            return ClockTime(hour: hour == 12 ? 0 : hour, minute: minute)
        case .noon:
            if hour < 11 {
                return ClockTime(hour: hour + 12, minute: minute)
            }
            return self
        case .afternoon, .evening:
            if hour < 12 {
                return ClockTime(hour: hour + 12, minute: minute)
            }
            return self
        }
    }
}

private enum TimePeriod: String {
    case morning = "上午"
    case noon = "中午"
    case afternoon = "下午"
    case evening = "晚上"

    init?(text: String) {
        if text.contains("上午") || text.contains("早上") || text.contains("今早") {
            self = .morning
        } else if text.contains("中午") {
            self = .noon
        } else if text.contains("下午") {
            self = .afternoon
        } else if text.contains("晚上") || text.contains("今晚") {
            self = .evening
        } else {
            return nil
        }
    }

    var defaultHour: Int {
        switch self {
        case .morning:
            return 9
        case .noon:
            return 12
        case .afternoon:
            return 15
        case .evening:
            return 20
        }
    }

    var defaultMinute: Int {
        switch self {
        case .noon:
            return 30
        default:
            return 0
        }
    }
}

extension Calendar {
    static var tallyDefault: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = Locale(identifier: "zh_CN")
        calendar.timeZone = .autoupdatingCurrent
        return calendar
    }
}

private extension Decimal {
    func rounded(scale: Int) -> Decimal {
        var source = self
        var result = Decimal()
        NSDecimalRound(&result, &source, scale, .plain)
        return result
    }
}
