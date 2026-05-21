import Foundation

enum TallyLedgerEnvironment {
    static let sharedStore = LedgerStore()
}

enum TallyAmountCodec {
    private static let parsingLocale = Locale.autoupdatingCurrent

    static func display(cents: Int64) -> String {
        display(cents: cents, currency: SharedDefaults.loadSettings().displayCurrency)
    }

    static func signedDisplay(cents: Int64, kind: RecordKind) -> String {
        let absoluteCents = abs(cents)
        let signedCents = kind == .income ? absoluteCents : -absoluteCents
        return display(cents: signedCents, currency: SharedDefaults.loadSettings().displayCurrency, showsPositiveSign: kind == .income)
    }

    static func zeroDisplay(kind: RecordKind) -> String {
        display(cents: 0)
    }

    static func editorText(from cents: Int64) -> String {
        let amount = NSDecimalNumber(decimal: JSONFileStore.decimal(from: cents))
        let formatter = NumberFormatter()
        formatter.locale = parsingLocale
        formatter.numberStyle = .decimal
        formatter.usesGroupingSeparator = false
        formatter.maximumFractionDigits = 2
        formatter.minimumFractionDigits = 0
        formatter.generatesDecimalNumbers = true

        return formatter.string(from: amount) ?? amount.stringValue
    }

    static func cents(from input: String) -> Int64? {
        guard let normalized = normalizedAmountString(from: input) else { return nil }
        guard let amount = parseDecimal(from: normalized) else { return nil }
        let sourceCurrency = TallyCurrencyUnit.detected(in: input) ?? .cny
        let cents = baseCNYCents(from: amount, currency: sourceCurrency)
        return cents > 0 ? cents : nil
    }

    static func conversionSummary(for currency: TallyCurrencyUnit) -> String {
        guard currency != .cny else {
            return "1 CNY = ¥1.00"
        }

        return "1 \(currency.code) ≈ \(display(cents: baseCNYCents(from: Decimal(1), currency: currency), currency: .cny))"
    }

    private static func display(
        cents: Int64,
        currency: TallyCurrencyUnit,
        showsPositiveSign: Bool = false
    ) -> String {
        let amount = convertedAmount(fromBaseCNYCents: cents, to: currency)
        let formatter = currencyFormatter(currency: currency, showsPositiveSign: showsPositiveSign && cents > 0)

        if let formatted = formatter.string(from: NSDecimalNumber(decimal: amount)) {
            return formatted
        }

        let sign = cents < 0 ? "-" : (showsPositiveSign && cents > 0 ? "+" : "")
        return "\(sign)\(currency.symbol)\(NSDecimalNumber(decimal: abs(amount)).stringValue)"
    }

    private static func convertedAmount(fromBaseCNYCents cents: Int64, to currency: TallyCurrencyUnit) -> Decimal {
        let baseCNYAmount = JSONFileStore.decimal(from: cents)
        return baseCNYAmount / currency.cnyPerUnit
    }

    private static func baseCNYCents(from amount: Decimal, currency: TallyCurrencyUnit) -> Int64 {
        let centsDecimal = amount * currency.cnyPerUnit * Decimal(100)
        let rounded = NSDecimalNumber(decimal: centsDecimal).rounding(
            accordingToBehavior: NSDecimalNumberHandler(
                roundingMode: .plain,
                scale: 0,
                raiseOnExactness: false,
                raiseOnOverflow: false,
                raiseOnUnderflow: false,
                raiseOnDivideByZero: false
            )
        )
        return rounded.int64Value
    }

    private static func parseDecimal(from input: String) -> Decimal? {
        for locale in parsingLocales {
            if let decimal = decimal(from: input, locale: locale) {
                return decimal
            }
        }

        guard let canonical = canonicalNumericString(from: input) else {
            return nil
        }

        return Decimal(string: canonical, locale: Locale(identifier: "en_US_POSIX"))
    }

    private static func decimal(from input: String, locale: Locale) -> Decimal? {
        if let decimal = Decimal(string: input, locale: locale) {
            return decimal
        }

        let formatter = NumberFormatter()
        formatter.locale = locale
        formatter.numberStyle = .decimal
        formatter.generatesDecimalNumbers = true

        if let number = formatter.number(from: input) as? NSDecimalNumber {
            return number.decimalValue
        }

        if let number = formatter.number(from: input) {
            return number.decimalValue
        }

        return nil
    }

    private static func normalizedAmountString(from input: String) -> String? {
        let strippedCurrency = stripCurrencyMarkers(from: input)
        let normalizedSpaces = strippedCurrency
            .replacingOccurrences(of: "\u{00A0}", with: "")
            .replacingOccurrences(of: "\u{202F}", with: "")
            .replacingOccurrences(of: "\u{2009}", with: "")
            .replacingOccurrences(of: "\u{2007}", with: "")
            .replacingOccurrences(of: " ", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)

        guard !normalizedSpaces.isEmpty else { return nil }
        return normalizedSpaces
    }

    private static func stripCurrencyMarkers(from input: String) -> String {
        currencyMarkers.sorted { $0.count > $1.count }.reduce(input) { partialResult, marker in
            partialResult.replacingOccurrences(
                of: marker,
                with: "",
                options: [.caseInsensitive, .literal]
            )
        }
    }

    private static func currencyFormatter(currency: TallyCurrencyUnit, showsPositiveSign: Bool) -> NumberFormatter {
        let formatter = NumberFormatter()
        formatter.locale = .autoupdatingCurrent
        formatter.numberStyle = .currency
        formatter.currencyCode = currency.code
        formatter.currencySymbol = currency.symbol
        formatter.maximumFractionDigits = 2
        formatter.minimumFractionDigits = 0
        if showsPositiveSign {
            formatter.positivePrefix = formatter.plusSign + formatter.positivePrefix
        }
        return formatter
    }

    private static func canonicalNumericString(from input: String) -> String? {
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        let sign = trimmed.first == "-" ? "-" : ""
        let unsigned = (trimmed.first == "-" || trimmed.first == "+") ? String(trimmed.dropFirst()) : trimmed

        let dotCount = unsigned.filter { $0 == "." }.count
        let commaCount = unsigned.filter { $0 == "," }.count
        let decimalSeparator = inferredDecimalSeparator(in: unsigned, dotCount: dotCount, commaCount: commaCount)

        var canonical = ""
        var hasDecimalSeparator = false

        for scalar in unsigned.unicodeScalars {
            if CharacterSet.decimalDigits.contains(scalar) {
                canonical.unicodeScalars.append(scalar)
                continue
            }

            guard let decimalSeparator, !hasDecimalSeparator, scalar == decimalSeparator else {
                continue
            }

            canonical.append(".")
            hasDecimalSeparator = true
        }

        let result = sign + canonical
        guard result.rangeOfCharacter(from: .decimalDigits) != nil else {
            return nil
        }
        return result
    }

    private static func inferredDecimalSeparator(
        in input: String,
        dotCount: Int,
        commaCount: Int
    ) -> UnicodeScalar? {
        let lastDot = input.lastIndex(of: ".")
        let lastComma = input.lastIndex(of: ",")

        if let lastDot, let lastComma {
            return lastDot > lastComma ? "." : ","
        }

        if dotCount > 0 {
            return separatorIfLooksDecimal(".", in: input, occurrences: dotCount)
        }

        if commaCount > 0 {
            return separatorIfLooksDecimal(",", in: input, occurrences: commaCount)
        }

        return nil
    }

    private static func separatorIfLooksDecimal(
        _ separator: Character,
        in input: String,
        occurrences: Int
    ) -> UnicodeScalar? {
        guard let lastIndex = input.lastIndex(of: separator) else { return nil }
        let fractionDigits = input.distance(from: input.index(after: lastIndex), to: input.endIndex)

        if occurrences == 1 {
            return (1...2).contains(fractionDigits) ? UnicodeScalar(String(separator)) : nil
        }

        return (1...2).contains(fractionDigits) ? UnicodeScalar(String(separator)) : nil
    }

    private static var parsingLocales: [Locale] {
        let locales = [parsingLocale, Locale.current, Locale(identifier: "en_US_POSIX")]
        var uniqueIdentifiers = Set<String>()
        return locales.filter { uniqueIdentifiers.insert($0.identifier).inserted }
    }

    private static var currencyMarkers: [String] {
        let formatter = NumberFormatter()
        formatter.locale = parsingLocale

        let localeMarkers = [
            formatter.currencySymbol,
            formatter.internationalCurrencySymbol,
            formatter.currencyCode
        ].compactMap { $0 }

        let compatibilityMarkers = TallyCurrencyUnit.allCases.flatMap(\.markers) + [
            "NT$", "S$", "RM", "₽", "₩", "฿", "£", "圓", "twd", "sgd", "myr", "thb", "rub", "krw"
        ]

        var seen = Set<String>()
        return (localeMarkers + compatibilityMarkers).filter { marker in
            let normalized = marker.lowercased()
            guard !normalized.isEmpty, seen.insert(normalized).inserted else { return false }
            return true
        }
    }
}

enum HomeQuickCategoryPolicy {
    static func categories(from categories: [Category], limit: Int = 6) -> [Category] {
        Array(
            categories
                .filter { $0.kind == .expense }
                .sorted {
                    if $0.isSystem != $1.isSystem {
                        return !$0.isSystem && $1.isSystem
                    }

                    return $0.sortOrder < $1.sortOrder
                }
                .prefix(limit)
        )
    }
}

@MainActor
final class HomeViewModel: ObservableObject {
    @Published private(set) var summary: DashboardSummary?
    @Published private(set) var categories: [Category] = []
    @Published private(set) var isLoading = false
    @Published var errorMessage: String?
    @Published var transientMessage: String?

    private let store: LedgerStore
    private var hasLoaded = false

    init(store: LedgerStore = TallyLedgerEnvironment.sharedStore) {
        self.store = store
    }

    func loadIfNeeded() async {
        guard !hasLoaded else { return }
        hasLoaded = true
        await load(showMessage: false)
    }

    func refresh(showMessage: Bool = false) async {
        await load(showMessage: showMessage)
    }

    func refreshAfterMutation(message: String) async {
        await load(showMessage: false)
        transientMessage = message
    }

    func reloadLocalLedger() async {
        await load(showMessage: false)
        transientMessage = HomeViewModelCopy.string("home.viewmodel.message.ledger_reloaded", fallback: "已重新读取本地账本。")
    }

    private func load(showMessage: Bool) async {
        guard !isLoading else { return }
        isLoading = true
        defer { isLoading = false }

        do {
            try await store.bootstrap()
            async let loadedSummary = store.dashboardSummary(referenceDate: Date())
            async let loadedCategories = store.categories()

            summary = try await loadedSummary
            categories = try await loadedCategories
                .sorted { lhs, rhs in
                    if lhs.kind == rhs.kind {
                        return lhs.sortOrder < rhs.sortOrder
                    }
                    return lhs.kind.rawValue < rhs.kind.rawValue
                }
            errorMessage = nil

            if showMessage {
                transientMessage = HomeViewModelCopy.string("home.viewmodel.message.home_refreshed", fallback: "首页数据已更新。")
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

@MainActor
final class QuickAddViewModel: ObservableObject {
    @Published var inputText = "" {
        didSet {
            scheduleParse()
        }
    }
    @Published private(set) var draft: ParseResult?
    @Published private(set) var categories: [Category]
    @Published var currentKind: RecordKind = .expense {
        didSet {
            guard currentKind != oldValue else { return }
            updateVisibleCategories(preserveSelection: false)
            if inputText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                noteText = defaultNote
            }
        }
    }
    @Published var amountText = ""
    @Published var selectedCategoryId: UUID?
    @Published var noteText = ""
    @Published var occurredAt = Date()
    @Published private(set) var isParsing = false
    @Published private(set) var isSaving = false
    @Published var parseError: String?
    @Published var saveError: String?

    private let store: LedgerStore
    private var allCategories: [Category]
    private var parseTask: Task<Void, Never>?
    private var currentSuggestedCategoryId: UUID?

    init(
        store: LedgerStore = TallyLedgerEnvironment.sharedStore,
        categories: [Category]
    ) {
        self.store = store
        self.allCategories = categories.sorted { lhs, rhs in
            if lhs.kind == rhs.kind {
                return lhs.sortOrder < rhs.sortOrder
            }
            return lhs.kind.rawValue < rhs.kind.rawValue
        }
        self.categories = self.allCategories.filter { $0.kind == .expense }
        self.selectedCategoryId = self.categories.first?.id
        self.noteText = HomeViewModelCopy.string("home.viewmodel.note.default_expense", fallback: "日常支出")
    }

    deinit {
        parseTask?.cancel()
    }

    var canSave: Bool {
        !isSaving &&
        TallyAmountCodec.cents(from: amountText) != nil &&
        selectedCategoryId != nil &&
        !noteText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    func categories(for kind: RecordKind) -> [Category] {
        allCategories.filter { $0.kind == kind }
    }

    func category(id: UUID?) -> Category? {
        guard let id else { return nil }
        return allCategories.first { $0.id == id }
    }

    func defaultCategoryID(for kind: RecordKind) -> UUID? {
        categories(for: kind).first?.id
    }

    func replaceCategories(_ newCategories: [Category]) {
        allCategories = newCategories.sorted { lhs, rhs in
            if lhs.kind == rhs.kind {
                return lhs.sortOrder < rhs.sortOrder
            }
            return lhs.kind.rawValue < rhs.kind.rawValue
        }
        updateVisibleCategories(preserveSelection: true)
    }

    func loadCategoriesIfNeeded() async {
        guard allCategories.isEmpty else { return }

        do {
            try await store.bootstrap()
            let loadedCategories = try await store.categories()
            replaceCategories(loadedCategories)
            saveError = nil
        } catch {
            saveError = error.localizedDescription
        }
    }

    func clearReceiptBatchSourceDraft() {
        parseTask?.cancel()
        inputText = ""
        draft = nil
        amountText = ""
        noteText = defaultNote
        occurredAt = Date()
        currentSuggestedCategoryId = nil
        isParsing = false
        parseError = nil
        saveError = nil
    }

    func saveReceiptDraft(_ draft: RecordDraft) async throws -> LedgerRecord {
        try await store.saveRecord(from: draft)
    }

    func applyUITestVoiceDraft(transcript: String) {
        guard AppRuntime.isUITesting else { return }

        if allCategories.isEmpty {
            replaceCategories(SeedCatalog.defaultCategories)
        }

        currentKind = .expense
        inputText = transcript
        parseTask?.cancel()
        draft = nil
        amountText = "28"
        noteText = "午饭"
        occurredAt = Date()
        selectedCategoryId = categories.first(where: { $0.id == SeedCatalog.diningCategoryID })?.id ?? categories.first?.id
        currentSuggestedCategoryId = selectedCategoryId
        isParsing = false
        parseError = nil
        saveError = nil
    }

    func saveDraft() async -> LedgerRecord? {
        guard let amountCents = TallyAmountCodec.cents(from: amountText) else {
            saveError = LedgerStoreError.missingAmount.localizedDescription
            return nil
        }

        guard let selectedCategoryId else {
            saveError = LedgerStoreError.invalidCategory.localizedDescription
            return nil
        }

        isSaving = true
        defer { isSaving = false }

        let now = Date()
        let recordDraft = RecordDraft(
            sourceText: inputText.trimmingCharacters(in: .whitespacesAndNewlines),
            kind: currentKind,
            amountCents: amountCents,
            categoryID: selectedCategoryId,
            suggestedCategoryID: currentSuggestedCategoryId,
            note: noteText.trimmingCharacters(in: .whitespacesAndNewlines),
            occurredAt: occurredAt,
            createdAt: now,
            updatedAt: now
        )

        do {
            let saved = try await store.saveRecord(from: recordDraft)
            reset()
            saveError = nil
            return saved
        } catch {
            saveError = error.localizedDescription
            return nil
        }
    }

    func reset() {
        parseTask?.cancel()
        inputText = ""
        draft = nil
        amountText = ""
        noteText = defaultNote
        occurredAt = Date()
        currentSuggestedCategoryId = nil
        isParsing = false
        parseError = nil
        saveError = nil
        updateVisibleCategories(preserveSelection: false)
    }

    private func scheduleParse() {
        parseTask?.cancel()
        let currentInput = inputText.trimmingCharacters(in: .whitespacesAndNewlines)

        guard !currentInput.isEmpty else {
            draft = nil
            amountText = ""
            noteText = defaultNote
            occurredAt = Date()
            currentSuggestedCategoryId = nil
            isParsing = false
            parseError = nil
            return
        }

        isParsing = true
        parseError = nil
        saveError = nil

        parseTask = Task { [weak self] in
            do {
                try await Task.sleep(for: .milliseconds(180))
            } catch {
                return
            }

            guard let self else { return }
            let result = await self.store.parseInput(currentInput)
            guard !Task.isCancelled else { return }

            await MainActor.run {
                self.apply(result)
            }
        }
    }

    private func apply(_ result: ParseResult) {
        draft = result
        currentKind = result.draft.kind
        amountText = result.draft.amountCents.map(TallyAmountCodec.editorText(from:)) ?? ""
        noteText = result.draft.note.isEmpty ? fallbackNote(from: result) : result.draft.note
        occurredAt = result.draft.occurredAt
        currentSuggestedCategoryId = result.suggestedCategory?.id ?? result.draft.suggestedCategoryID

        let suggestedCategoryId = result.suggestedCategory
            .flatMap { category in categories.first(where: { $0.id == category.id })?.id }
        selectedCategoryId = suggestedCategoryId ?? result.draft.categoryID ?? selectedCategoryId ?? categories.first?.id
        isParsing = false

        if result.draft.amountCents == nil {
            parseError = HomeViewModelCopy.string("home.viewmodel.parse.missing_amount", fallback: "还没识别到金额，你可以手动补一下。")
        } else if result.needsUserConfirmation {
            parseError = result.warnings.first ?? HomeViewModelCopy.string("home.viewmodel.parse.review_draft", fallback: "草稿已经生成，保存前可以再确认一下。")
        }
    }

    private func fallbackNote(from result: ParseResult) -> String {
        let trimmed = result.originalText.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? defaultNote : trimmed
    }

    private var defaultNote: String {
        currentKind == .income
            ? HomeViewModelCopy.string("home.viewmodel.note.default_income", fallback: "收入入账")
            : HomeViewModelCopy.string("home.viewmodel.note.default_expense", fallback: "日常支出")
    }

    private func updateVisibleCategories(preserveSelection: Bool) {
        categories = allCategories
            .filter { $0.kind == currentKind }
            .sorted { $0.sortOrder < $1.sortOrder }

        if preserveSelection,
           let selectedCategoryId,
           categories.contains(where: { $0.id == selectedCategoryId }) {
            self.selectedCategoryId = selectedCategoryId
            return
        }

        self.selectedCategoryId = categories.first?.id
    }
}

@MainActor
final class StatsViewModel: ObservableObject {
    @Published private(set) var snapshot: StatsSnapshot?
    @Published private(set) var isLoading = false
    @Published private(set) var selectedScope: StatsRangeScope = .week
    @Published private(set) var referenceDate: Date = Date()
    @Published var errorMessage: String?

    private let store: LedgerStore
    private let calendar: Calendar
    private var hasLoaded = false
    private var refreshGeneration = 0

    init(
        store: LedgerStore = TallyLedgerEnvironment.sharedStore,
        calendar: Calendar = .tallyDefault
    ) {
        self.store = store
        self.calendar = calendar
    }

    func loadIfNeeded() async {
        guard !hasLoaded else { return }
        hasLoaded = true
        await refresh()
    }

    func selectScope(_ scope: StatsRangeScope) async {
        guard selectedScope != scope else { return }
        let isShowingCurrentRange = calendar.isDate(referenceDate, equalTo: Date(), toGranularity: selectedScope.calendarComponent)
        selectedScope = scope
        // 当前周期之间切换时保留“今天”作为真实锚点，避免从“本年”切到“周”时跳到年初那一周。
        referenceDate = isShowingCurrentRange ? Date() : referenceDate
        await refresh()
    }

    func moveRange(by value: Int) async {
        referenceDate = calendar.date(
            byAdding: selectedScope.calendarComponent,
            value: value,
            to: referenceDate
        ) ?? referenceDate
        referenceDate = anchoredDate(referenceDate, for: selectedScope)
        await refresh()
    }

    func moveToCurrentRange() async {
        referenceDate = Date()
        await refresh()
    }

    func selectReferenceDate(_ date: Date) async {
        referenceDate = anchoredDate(date, for: selectedScope)
        await refresh()
    }

    func refresh() async {
        refreshGeneration += 1
        let generation = refreshGeneration
        let requestedReferenceDate = referenceDate
        let requestedScope = selectedScope
        isLoading = true

        do {
            try await store.bootstrap()
            let nextSnapshot = try await store.statsSnapshot(referenceDate: requestedReferenceDate, scope: requestedScope)
            guard generation == refreshGeneration else { return }
            snapshot = nextSnapshot
            errorMessage = nil
        } catch {
            guard generation == refreshGeneration else { return }
            snapshot = nil
            errorMessage = error.localizedDescription
        }

        if generation == refreshGeneration {
            isLoading = false
        }
    }

    private func anchoredDate(_ date: Date, for scope: StatsRangeScope) -> Date {
        calendar.dateInterval(of: scope.calendarComponent, for: date)?.start ?? calendar.startOfDay(for: date)
    }
}

@MainActor
final class LedgerRecordsViewModel: ObservableObject {
    @Published private(set) var records: [LedgerRecord] = []
    @Published private(set) var categories: [Category] = []
    @Published private(set) var isLoading = false
    @Published var errorMessage: String?
    @Published private(set) var currentMonth: Date

    private let store: LedgerStore
    private var hasLoaded = false

    init(
        store: LedgerStore = TallyLedgerEnvironment.sharedStore,
        currentMonth: Date = Date()
    ) {
        self.store = store
        self.currentMonth = Self.monthStart(for: currentMonth)
    }

    var monthExpenseCents: Int64 {
        totalAmount(for: .expense)
    }

    var monthIncomeCents: Int64 {
        totalAmount(for: .income)
    }

    var monthNetCents: Int64 {
        monthIncomeCents - monthExpenseCents
    }

    func loadIfNeeded() async {
        guard !hasLoaded else { return }
        hasLoaded = true
        await refresh()
    }

    func refresh() async {
        guard !isLoading else { return }
        isLoading = true
        defer { isLoading = false }

        do {
            try await store.bootstrap()
            async let loadedRecords = store.records(inMonthContaining: currentMonth)
            async let loadedCategories = store.categories()

            records = try await loadedRecords
            categories = try await loadedCategories
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func moveMonth(by value: Int) async {
        let calendar = Calendar.tallyDefault
        let nextMonth = calendar.date(byAdding: .month, value: value, to: currentMonth) ?? currentMonth
        currentMonth = Self.monthStart(for: nextMonth)
        await refresh()
    }

    func moveYear(by value: Int) async {
        let calendar = Calendar.tallyDefault
        let nextYear = calendar.date(byAdding: .year, value: value, to: currentMonth) ?? currentMonth
        currentMonth = Self.monthStart(for: nextYear)
        await refresh()
    }

    func moveToCurrentMonth() async {
        currentMonth = Self.monthStart(for: Date())
        await refresh()
    }

    private func totalAmount(for kind: RecordKind) -> Int64 {
        records
            .filter { $0.kind == kind }
            .reduce(into: Int64.zero) { partialResult, record in
                partialResult += record.amountCents
            }
    }

    private static func monthStart(for date: Date) -> Date {
        let calendar = Calendar.tallyDefault
        return calendar.dateInterval(of: .month, for: date)?.start ?? calendar.startOfDay(for: date)
    }
}

@MainActor
final class ProfileViewModel: ObservableObject {
    @Published private(set) var monthAmountInCents: Int64 = 0
    @Published private(set) var monthRecordCount = 0
    @Published private(set) var categoryCount = 0
    @Published private(set) var categories: [Category] = []
    @Published private(set) var highlight = ""
    @Published private(set) var isLoading = false
    @Published var errorMessage: String?

    private let store: LedgerStore
    private var hasLoaded = false

    init(
        store: LedgerStore = TallyLedgerEnvironment.sharedStore
    ) {
        self.store = store
    }

    var versionDescription: String {
        "Tally · \(AppConfig.templateVersion)"
    }

    func loadIfNeeded() async {
        guard !hasLoaded else { return }
        hasLoaded = true
        await refresh()
    }

    func refresh() async {
        guard !isLoading else { return }
        isLoading = true
        defer { isLoading = false }

        do {
            try await store.bootstrap()
            async let stats = store.statsSnapshot(referenceDate: Date())
            async let categories = store.categories()

            let resolvedStats = try await stats
            let resolvedCategories = try await categories

            monthAmountInCents = resolvedStats.totalExpenseCents
            monthRecordCount = resolvedStats.recordCount
            self.categories = resolvedCategories.sorted {
                if $0.kind == $1.kind {
                    return $0.sortOrder < $1.sortOrder
                }
                return $0.kind == .expense && $1.kind == .income
            }
            categoryCount = self.categories.filter { $0.kind == .expense }.count
            highlight = resolvedStats.expenseByCategory.first.map {
                HomeViewModelCopy.format(
                    "profile.highlight.top_expense",
                    fallback: "本月支出最高的是 %@，累计 %@。",
                    $0.category.localizedName,
                    TallyAmountCodec.display(cents: $0.amountCents)
                )
            } ?? HomeViewModelCopy.string("profile.highlight.fallback", fallback: "继续保持，统计会随着记录越来越清楚。")
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func saveCategory(
        id: UUID?,
        name: String,
        icon: String,
        tintHex: String,
        kind: RecordKind
    ) async throws {
        try await store.bootstrap()
        let currentCategories = try await store.categories()
        let existingCategory = id.flatMap { categoryID in
            currentCategories.first(where: { $0.id == categoryID })
        }
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let nextSortOrder = ((currentCategories.filter { $0.kind == kind }.map(\.sortOrder).max() ?? 0) + 10)
        let category = Category(
            id: existingCategory?.id ?? UUID(),
            name: trimmedName,
            icon: icon,
            tintHex: tintHex,
            kind: existingCategory?.kind ?? kind,
            sortOrder: existingCategory?.sortOrder ?? nextSortOrder,
            isSystem: existingCategory?.isSystem ?? false,
            createdAt: existingCategory?.createdAt ?? Date(),
            updatedAt: Date()
        )

        _ = try await store.upsertCategory(category)
        await refresh()
    }

    func deleteCategory(_ category: Category) async throws {
        try await store.deleteCustomCategory(id: category.id)
        await refresh()
    }
}

private enum HomeViewModelCopy {
    static func string(_ key: String, fallback: String) -> String {
        L10n.string(key, fallback: fallback)
    }

    static func format(_ key: String, fallback: String, _ arguments: CVarArg...) -> String {
        let template = L10n.string(key, fallback: fallback)
        return String(format: template, locale: .autoupdatingCurrent, arguments: arguments)
    }
}
