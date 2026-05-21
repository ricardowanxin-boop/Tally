import Foundation

private enum LedgerUITestResetCoordinator {
    static let lock = NSLock()
    static var hasReset = false
}

enum LedgerStoreError: LocalizedError {
    case databaseUnavailable
    case missingAmount
    case invalidCategory
    case invalidCategoryName
    case protectedCategory
    case categoryInUse
    case invalidRow(String)

    var errorDescription: String? {
        switch self {
        case .databaseUnavailable:
            return "本地数据库暂时不可用。"
        case .missingAmount:
            return "请先确认金额后再保存。"
        case .invalidCategory:
            return "当前分类不可用，请重新选择分类。"
        case .invalidCategoryName:
            return "分类名称不能为空。"
        case .protectedCategory:
            return "系统默认分类暂不支持删除。"
        case .categoryInUse:
            return "这个分类已经有记账记录，暂时不能删除。"
        case .invalidRow(let message):
            return "记录数据异常：\(message)"
        }
    }
}

actor LedgerStore {
    private let fileStore: JSONFileStore
    private let parseService: TextParseService
    private let statsService: StatsService
    private let analyticsService: AnalyticsService

    private var database: SQLiteDatabaseHandle?
    private var hasBootstrapped = false

    init(
        fileStore: JSONFileStore = JSONFileStore(),
        parseService: TextParseService = TextParseService(),
        statsService: StatsService = StatsService(),
        analyticsService: AnalyticsService = AnalyticsService()
    ) {
        self.fileStore = fileStore
        self.parseService = parseService
        self.statsService = statsService
        self.analyticsService = analyticsService
    }

    func bootstrap() async throws {
        try prepareStoreIfNeeded()
    }

    func categories() async throws -> [Category] {
        try prepareStoreIfNeeded()
        return try fetchCategories()
    }

    func upsertCategory(_ category: Category) async throws -> Category {
        try prepareStoreIfNeeded()
        let trimmedName = category.name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty else {
            throw LedgerStoreError.invalidCategoryName
        }

        let now = Date()
        let statement = try requireDatabase().prepare(
            """
            INSERT INTO categories (
                id, name, icon, tint_hex, record_kind, sort_order, is_system, created_at, updated_at
            ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
            ON CONFLICT(id) DO UPDATE SET
                name = excluded.name,
                icon = excluded.icon,
                tint_hex = excluded.tint_hex,
                record_kind = excluded.record_kind,
                sort_order = excluded.sort_order,
                is_system = categories.is_system,
                updated_at = excluded.updated_at;
            """
        )
        try statement.bind(text: category.id.uuidString, at: 1)
        try statement.bind(text: trimmedName, at: 2)
        try statement.bind(text: category.icon, at: 3)
        try statement.bind(text: category.tintHex, at: 4)
        try statement.bind(text: category.kind.rawValue, at: 5)
        try statement.bind(int64: Int64(category.sortOrder), at: 6)
        try statement.bind(bool: category.isSystem, at: 7)
        try statement.bind(double: JSONFileStore.sqliteTimestamp(from: category.createdAt), at: 8)
        try statement.bind(double: JSONFileStore.sqliteTimestamp(from: now), at: 9)
        _ = try statement.step()

        guard let savedCategory = try fetchCategory(id: category.id) else {
            throw LedgerStoreError.invalidCategory
        }
        return savedCategory
    }

    func deleteCustomCategory(id: UUID) async throws {
        try prepareStoreIfNeeded()
        guard let category = try fetchCategory(id: id) else {
            throw LedgerStoreError.invalidCategory
        }
        guard !category.isSystem else {
            throw LedgerStoreError.protectedCategory
        }
        guard try activeRecordCount(categoryID: id) == 0 else {
            throw LedgerStoreError.categoryInUse
        }

        let database = try requireDatabase()
        try database.beginTransaction()
        do {
            let ruleStatement = try database.prepare("DELETE FROM category_rules WHERE category_id = ?;")
            try ruleStatement.bind(text: id.uuidString, at: 1)
            _ = try ruleStatement.step()

            let aliasStatement = try database.prepare("DELETE FROM category_alias_memory WHERE category_id = ?;")
            try aliasStatement.bind(text: id.uuidString, at: 1)
            _ = try aliasStatement.step()

            let categoryStatement = try database.prepare("DELETE FROM categories WHERE id = ?;")
            try categoryStatement.bind(text: id.uuidString, at: 1)
            _ = try categoryStatement.step()

            try database.commit()
        } catch {
            database.rollback()
            throw error
        }
    }

    func parseInput(_ text: String) async -> ParseResult {
        do {
            try prepareStoreIfNeeded()
            var result = parseService.parse(
                text,
                categories: try fetchCategories(),
                rules: try fetchCategoryRules(),
                referenceDate: Date()
            )
            if let aliasCategory = try fetchAliasSuggestedCategory(
                normalizedText: result.normalizedText,
                kind: result.draft.kind,
                categories: try fetchCategories()
            ) {
                result.suggestedCategory = aliasCategory
                result.draft.categoryID = aliasCategory.id
                result.draft.suggestedCategoryID = aliasCategory.id
                if !result.matchedKeywords.contains(aliasCategory.localizedName) {
                    result.matchedKeywords.insert(aliasCategory.localizedName, at: 0)
                }
            }
            try? insertAnalyticsEvent(
                name: result.draft.amountCents == nil ? .quickAddParseFailed : .quickAddParseSucceeded,
                payload: [
                    "input_length": analyticsService.payloadValue(result.originalText.count),
                    "confidence": analyticsService.payloadValue(result.confidence),
                    "has_amount": analyticsService.payloadValue(result.draft.amountCents != nil),
                    "amount_candidates": analyticsService.payloadValue(result.amountCandidates.count),
                    "suggested_category": result.suggestedCategory?.localizedName ?? ""
                ]
            )
            return result
        } catch {
            return parseService.parse(
                text,
                categories: SeedCatalog.defaultCategories,
                rules: SeedCatalog.defaultCategoryRules,
                referenceDate: Date()
            )
        }
    }

    func saveRecord(from draft: RecordDraft) async throws -> LedgerRecord {
        try prepareStoreIfNeeded()

        guard let amountCents = draft.amountCents, amountCents > 0 else {
            throw LedgerStoreError.missingAmount
        }

        let allCategories = try fetchCategories()
        let category = try resolveCategory(
            preferredID: draft.categoryID,
            kind: draft.kind,
            categories: allCategories
        )

        let recordID = UUID()
        let sourceText = draft.sourceText.isEmpty ? draft.note : draft.sourceText
        let note = draft.note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? category.localizedName : draft.note

        let statement = try requireDatabase().prepare(
            """
            INSERT INTO records (
                id, kind, amount_cents, note, source_text, occurred_at, category_id, created_at, updated_at, deleted_at
            ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, NULL);
            """
        )
        try statement.bind(text: recordID.uuidString, at: 1)
        try statement.bind(text: draft.kind.rawValue, at: 2)
        try statement.bind(int64: amountCents, at: 3)
        try statement.bind(text: note, at: 4)
        try statement.bind(text: sourceText, at: 5)
        try statement.bind(double: JSONFileStore.sqliteTimestamp(from: draft.occurredAt), at: 6)
        try statement.bind(text: category.id.uuidString, at: 7)
        try statement.bind(double: JSONFileStore.sqliteTimestamp(from: draft.createdAt), at: 8)
        try statement.bind(double: JSONFileStore.sqliteTimestamp(from: draft.updatedAt), at: 9)
        _ = try statement.step()

        try rememberAliasMemory(draft: draft, note: note, category: category)
        try insertParseHistory(draft: draft, note: note, category: category, amountCents: amountCents)
        if let suggestedCategoryID = draft.suggestedCategoryID, suggestedCategoryID != category.id {
            try insertAnalyticsEvent(
                name: .categoryChangedAfterParse,
                payload: [
                    "suggested_category_id": suggestedCategoryID.uuidString,
                    "final_category_id": category.id.uuidString,
                    "input_length": analyticsService.payloadValue(sourceText.count)
                ]
            )
        }
        try insertAnalyticsEvent(
            name: .recordSaved,
            payload: [
                "record_id": recordID.uuidString,
                "kind": draft.kind.rawValue,
                "amount_cents": analyticsService.payloadValue(amountCents),
                "category_id": category.id.uuidString
            ]
        )

        guard let record = try fetchRecord(id: recordID) else {
            throw LedgerStoreError.invalidRow("保存后未能重新读取记录。")
        }
        return record
    }

    func record(id: UUID) async throws -> LedgerRecord? {
        try prepareStoreIfNeeded()
        return try fetchRecord(id: id)
    }

    func records(inMonthContaining date: Date) async throws -> [LedgerRecord] {
        try prepareStoreIfNeeded()

        let calendar = Calendar.tallyDefault
        let monthInterval = calendar.dateInterval(of: .month, for: date)
            ?? DateInterval(start: calendar.startOfDay(for: date), duration: 24 * 60 * 60)
        return try fetchActiveRecords(from: monthInterval.start, to: monthInterval.end)
    }

    func updateRecord(_ record: LedgerRecord) async throws {
        try prepareStoreIfNeeded()

        guard record.amountCents > 0 else {
            throw LedgerStoreError.missingAmount
        }

        let allCategories = try fetchCategories()
        let category = try resolveCategory(
            preferredID: record.category.id,
            kind: record.kind,
            categories: allCategories
        )
        let updatedAt = Date()

        let statement = try requireDatabase().prepare(
            """
            UPDATE records
            SET kind = ?,
                amount_cents = ?,
                note = ?,
                source_text = ?,
                occurred_at = ?,
                category_id = ?,
                updated_at = ?,
                deleted_at = ?
            WHERE id = ?;
            """
        )
        try statement.bind(text: record.kind.rawValue, at: 1)
        try statement.bind(int64: record.amountCents, at: 2)
        try statement.bind(text: record.note, at: 3)
        try statement.bind(text: record.sourceText, at: 4)
        try statement.bind(double: JSONFileStore.sqliteTimestamp(from: record.occurredAt), at: 5)
        try statement.bind(text: category.id.uuidString, at: 6)
        try statement.bind(double: JSONFileStore.sqliteTimestamp(from: updatedAt), at: 7)
        try statement.bind(double: record.deletedAt.map { JSONFileStore.sqliteTimestamp(from: $0) }, at: 8)
        try statement.bind(text: record.id.uuidString, at: 9)
        _ = try statement.step()
    }

    func deleteRecord(id: UUID) async throws {
        try prepareStoreIfNeeded()

        let statement = try requireDatabase().prepare(
            """
            UPDATE records
            SET deleted_at = ?, updated_at = ?
            WHERE id = ?;
            """
        )
        let deletedAt = Date()
        try statement.bind(double: JSONFileStore.sqliteTimestamp(from: deletedAt), at: 1)
        try statement.bind(double: JSONFileStore.sqliteTimestamp(from: deletedAt), at: 2)
        try statement.bind(text: id.uuidString, at: 3)
        _ = try statement.step()

        try insertAnalyticsEvent(name: .recordDeleted, payload: ["record_id": id.uuidString])
    }

    func dashboardSummary(referenceDate: Date) async throws -> DashboardSummary {
        try prepareStoreIfNeeded()
        let records = try fetchActiveRecords()
        return statsService.makeDashboardSummary(records: records, referenceDate: referenceDate)
    }

    func statsSnapshot(referenceDate: Date, scope: StatsRangeScope = .month) async throws -> StatsSnapshot {
        try prepareStoreIfNeeded()
        let records = try fetchActiveRecords()
        return statsService.makeStatsSnapshot(records: records, referenceDate: referenceDate, scope: scope)
    }

    func recordAnalyticsEvent(_ name: AnalyticsEventName, payload: [String: String] = [:]) async {
        do {
            try prepareStoreIfNeeded()
            try insertAnalyticsEvent(name: name, payload: payload)
        } catch {
            // Local analytics must never block bookkeeping.
        }
    }

    func analyticsEvents() async throws -> [AnalyticsEvent] {
        try prepareStoreIfNeeded()
        return try fetchAnalyticsEvents()
    }

    func exportCSVFile() async throws -> URL {
        try prepareStoreIfNeeded()
        let records = try fetchActiveRecords()
        let csv = makeCSV(from: records)
        let dateStamp = ISO8601DateFormatter().string(from: Date())
            .replacingOccurrences(of: ":", with: "-")
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("tally-ledger-\(dateStamp).csv")
        try csv.write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    private func prepareStoreIfNeeded() throws {
        try performUITestResetIfNeeded()

        guard !hasBootstrapped else { return }

        let database = try fileStore.openDatabase()
        self.database = database

        try migrate(database: database)
        try seed(database: database)
        try ensurePreviewRecordIfNeeded(database: database)
        hasBootstrapped = true
    }

    private func performUITestResetIfNeeded() throws {
        guard AppRuntime.isUITesting else { return }

        let shouldReset: Bool
        LedgerUITestResetCoordinator.lock.lock()
        if LedgerUITestResetCoordinator.hasReset {
            shouldReset = false
        } else {
            LedgerUITestResetCoordinator.hasReset = true
            shouldReset = true
        }
        LedgerUITestResetCoordinator.lock.unlock()

        guard shouldReset else { return }

        database = nil
        hasBootstrapped = false
        try fileStore.resetDatabaseFile()
    }

    private func migrate(database: SQLiteDatabaseHandle) throws {
        let currentVersion = try database.userVersion()
        var schemaVersion = currentVersion

        if currentVersion < 1 {
            try database.execute(
                """
                CREATE TABLE IF NOT EXISTS categories (
                    id TEXT PRIMARY KEY,
                    name TEXT NOT NULL,
                    icon TEXT NOT NULL,
                    tint_hex TEXT NOT NULL,
                    record_kind TEXT NOT NULL,
                    sort_order INTEGER NOT NULL DEFAULT 0,
                    is_system INTEGER NOT NULL DEFAULT 1,
                    created_at REAL NOT NULL,
                    updated_at REAL NOT NULL
                );

                CREATE TABLE IF NOT EXISTS category_rules (
                    id TEXT PRIMARY KEY,
                    category_id TEXT NOT NULL,
                    keyword TEXT NOT NULL,
                    priority INTEGER NOT NULL DEFAULT 0,
                    created_at REAL NOT NULL,
                    updated_at REAL NOT NULL,
                    UNIQUE(category_id, keyword),
                    FOREIGN KEY(category_id) REFERENCES categories(id)
                );

                CREATE TABLE IF NOT EXISTS records (
                    id TEXT PRIMARY KEY,
                    kind TEXT NOT NULL,
                    amount_cents INTEGER NOT NULL,
                    note TEXT NOT NULL,
                    source_text TEXT NOT NULL DEFAULT '',
                    occurred_at REAL NOT NULL,
                    category_id TEXT NOT NULL,
                    created_at REAL NOT NULL,
                    updated_at REAL NOT NULL,
                    deleted_at REAL,
                    FOREIGN KEY(category_id) REFERENCES categories(id)
                );

                CREATE INDEX IF NOT EXISTS idx_records_occurred_at ON records(occurred_at DESC);
                CREATE INDEX IF NOT EXISTS idx_records_deleted_at ON records(deleted_at);
                CREATE INDEX IF NOT EXISTS idx_records_category_id ON records(category_id);

                CREATE TABLE IF NOT EXISTS app_settings (
                    key TEXT PRIMARY KEY,
                    value TEXT NOT NULL,
                    updated_at REAL NOT NULL
                );
                """
            )
            try database.setUserVersion(1)
            schemaVersion = 1
        } else {
            try database.execute(
                """
                CREATE TABLE IF NOT EXISTS categories (
                    id TEXT PRIMARY KEY,
                    name TEXT NOT NULL,
                    icon TEXT NOT NULL,
                    tint_hex TEXT NOT NULL,
                    record_kind TEXT NOT NULL,
                    sort_order INTEGER NOT NULL DEFAULT 0,
                    is_system INTEGER NOT NULL DEFAULT 1,
                    created_at REAL NOT NULL,
                    updated_at REAL NOT NULL
                );

                CREATE TABLE IF NOT EXISTS category_rules (
                    id TEXT PRIMARY KEY,
                    category_id TEXT NOT NULL,
                    keyword TEXT NOT NULL,
                    priority INTEGER NOT NULL DEFAULT 0,
                    created_at REAL NOT NULL,
                    updated_at REAL NOT NULL,
                    UNIQUE(category_id, keyword),
                    FOREIGN KEY(category_id) REFERENCES categories(id)
                );

                CREATE TABLE IF NOT EXISTS records (
                    id TEXT PRIMARY KEY,
                    kind TEXT NOT NULL,
                    amount_cents INTEGER NOT NULL,
                    note TEXT NOT NULL,
                    source_text TEXT NOT NULL DEFAULT '',
                    occurred_at REAL NOT NULL,
                    category_id TEXT NOT NULL,
                    created_at REAL NOT NULL,
                    updated_at REAL NOT NULL,
                    deleted_at REAL,
                    FOREIGN KEY(category_id) REFERENCES categories(id)
                );

                CREATE TABLE IF NOT EXISTS app_settings (
                    key TEXT PRIMARY KEY,
                    value TEXT NOT NULL,
                    updated_at REAL NOT NULL
                );

                CREATE INDEX IF NOT EXISTS idx_records_occurred_at ON records(occurred_at DESC);
                CREATE INDEX IF NOT EXISTS idx_records_deleted_at ON records(deleted_at);
                CREATE INDEX IF NOT EXISTS idx_records_category_id ON records(category_id);
                """
            )
        }

        if schemaVersion < 2 {
            try database.execute(
                """
                CREATE TABLE IF NOT EXISTS parse_history (
                    id TEXT PRIMARY KEY,
                    input_text TEXT NOT NULL,
                    parsed_amount_cents INTEGER,
                    parsed_category_id TEXT,
                    parsed_note TEXT,
                    final_category_id TEXT,
                    was_user_modified INTEGER NOT NULL DEFAULT 0,
                    created_at REAL NOT NULL,
                    FOREIGN KEY(parsed_category_id) REFERENCES categories(id),
                    FOREIGN KEY(final_category_id) REFERENCES categories(id)
                );

                CREATE TABLE IF NOT EXISTS category_alias_memory (
                    id TEXT PRIMARY KEY,
                    normalized_text TEXT NOT NULL,
                    category_id TEXT NOT NULL,
                    hit_count INTEGER NOT NULL DEFAULT 1,
                    last_used_at REAL NOT NULL,
                    created_at REAL NOT NULL,
                    updated_at REAL NOT NULL,
                    UNIQUE(normalized_text, category_id),
                    FOREIGN KEY(category_id) REFERENCES categories(id)
                );

                CREATE INDEX IF NOT EXISTS idx_alias_memory_text ON category_alias_memory(normalized_text);
                CREATE INDEX IF NOT EXISTS idx_parse_history_created ON parse_history(created_at DESC);
                """
            )
            try database.setUserVersion(2)
            schemaVersion = 2
        } else {
            try database.execute(
                """
                CREATE TABLE IF NOT EXISTS parse_history (
                    id TEXT PRIMARY KEY,
                    input_text TEXT NOT NULL,
                    parsed_amount_cents INTEGER,
                    parsed_category_id TEXT,
                    parsed_note TEXT,
                    final_category_id TEXT,
                    was_user_modified INTEGER NOT NULL DEFAULT 0,
                    created_at REAL NOT NULL,
                    FOREIGN KEY(parsed_category_id) REFERENCES categories(id),
                    FOREIGN KEY(final_category_id) REFERENCES categories(id)
                );

                CREATE TABLE IF NOT EXISTS category_alias_memory (
                    id TEXT PRIMARY KEY,
                    normalized_text TEXT NOT NULL,
                    category_id TEXT NOT NULL,
                    hit_count INTEGER NOT NULL DEFAULT 1,
                    last_used_at REAL NOT NULL,
                    created_at REAL NOT NULL,
                    updated_at REAL NOT NULL,
                    UNIQUE(normalized_text, category_id),
                    FOREIGN KEY(category_id) REFERENCES categories(id)
                );

                CREATE INDEX IF NOT EXISTS idx_alias_memory_text ON category_alias_memory(normalized_text);
                CREATE INDEX IF NOT EXISTS idx_parse_history_created ON parse_history(created_at DESC);
                """
            )
        }

        if schemaVersion < 3 {
            try database.execute(
                """
                CREATE TABLE IF NOT EXISTS analytics_events (
                    id TEXT PRIMARY KEY,
                    event_name TEXT NOT NULL,
                    payload_json TEXT,
                    created_at REAL NOT NULL
                );

                CREATE INDEX IF NOT EXISTS idx_analytics_events_created ON analytics_events(created_at DESC);
                CREATE INDEX IF NOT EXISTS idx_analytics_events_name ON analytics_events(event_name);
                """
            )
            try database.setUserVersion(3)
            schemaVersion = 3
        } else {
            try database.execute(
                """
                CREATE TABLE IF NOT EXISTS analytics_events (
                    id TEXT PRIMARY KEY,
                    event_name TEXT NOT NULL,
                    payload_json TEXT,
                    created_at REAL NOT NULL
                );

                CREATE INDEX IF NOT EXISTS idx_analytics_events_created ON analytics_events(created_at DESC);
                CREATE INDEX IF NOT EXISTS idx_analytics_events_name ON analytics_events(event_name);
                """
            )
        }
    }

    private func seed(database: SQLiteDatabaseHandle) throws {
        try database.beginTransaction()
        do {
            let categoryStatement = try database.prepare(
                """
                INSERT INTO categories (
                    id, name, icon, tint_hex, record_kind, sort_order, is_system, created_at, updated_at
                ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
                ON CONFLICT(id) DO NOTHING;
                """
            )

            for category in SeedCatalog.defaultCategories {
                categoryStatement.reset()
                try categoryStatement.bind(text: category.id.uuidString, at: 1)
                try categoryStatement.bind(text: category.name, at: 2)
                try categoryStatement.bind(text: category.icon, at: 3)
                try categoryStatement.bind(text: category.tintHex, at: 4)
                try categoryStatement.bind(text: category.kind.rawValue, at: 5)
                try categoryStatement.bind(int64: Int64(category.sortOrder), at: 6)
                try categoryStatement.bind(bool: category.isSystem, at: 7)
                try categoryStatement.bind(double: JSONFileStore.sqliteTimestamp(from: category.createdAt), at: 8)
                try categoryStatement.bind(double: JSONFileStore.sqliteTimestamp(from: category.updatedAt), at: 9)
                _ = try categoryStatement.step()
            }

            let ruleStatement = try database.prepare(
                """
                INSERT INTO category_rules (
                    id, category_id, keyword, priority, created_at, updated_at
                ) VALUES (?, ?, ?, ?, ?, ?)
                ON CONFLICT(category_id, keyword) DO UPDATE SET
                    priority = excluded.priority,
                    updated_at = excluded.updated_at;
                """
            )

            for rule in SeedCatalog.defaultCategoryRules {
                ruleStatement.reset()
                try ruleStatement.bind(text: rule.id.uuidString, at: 1)
                try ruleStatement.bind(text: rule.categoryID.uuidString, at: 2)
                try ruleStatement.bind(text: rule.keyword.lowercased(), at: 3)
                try ruleStatement.bind(int64: Int64(rule.priority), at: 4)
                try ruleStatement.bind(double: JSONFileStore.sqliteTimestamp(from: rule.createdAt), at: 5)
                try ruleStatement.bind(double: JSONFileStore.sqliteTimestamp(from: rule.updatedAt), at: 6)
                _ = try ruleStatement.step()
            }

            let settingStatement = try database.prepare(
                """
                INSERT INTO app_settings (key, value, updated_at)
                VALUES (?, ?, ?)
                ON CONFLICT(key) DO UPDATE SET
                    value = excluded.value,
                    updated_at = excluded.updated_at;
                """
            )

            let now = Date()
            let settings: [(String, String)] = [
                ("seed_categories_count", "\(SeedCatalog.defaultCategories.count)"),
                ("seed_rules_count", "\(SeedCatalog.defaultCategoryRules.count)"),
                ("last_bootstrap_at", ISO8601DateFormatter().string(from: now))
            ]
            for (key, value) in settings {
                settingStatement.reset()
                try settingStatement.bind(text: key, at: 1)
                try settingStatement.bind(text: value, at: 2)
                try settingStatement.bind(double: JSONFileStore.sqliteTimestamp(from: now), at: 3)
                _ = try settingStatement.step()
            }

            try database.commit()
        } catch {
            database.rollback()
            throw error
        }
    }

    private func rememberAliasMemory(draft: RecordDraft, note: String, category: Category) throws {
        let aliasText = normalizedAliasText(note.isEmpty ? draft.sourceText : note)
        guard aliasText.count >= 2 else { return }
        guard !["日常支出", "收入入账", "待补充备注", "其他"].contains(aliasText) else { return }

        let now = Date()
        let statement = try requireDatabase().prepare(
            """
            INSERT INTO category_alias_memory (
                id, normalized_text, category_id, hit_count, last_used_at, created_at, updated_at
            ) VALUES (?, ?, ?, 1, ?, ?, ?)
            ON CONFLICT(normalized_text, category_id) DO UPDATE SET
                hit_count = hit_count + 1,
                last_used_at = excluded.last_used_at,
                updated_at = excluded.updated_at;
            """
        )
        try statement.bind(text: UUID().uuidString, at: 1)
        try statement.bind(text: aliasText, at: 2)
        try statement.bind(text: category.id.uuidString, at: 3)
        try statement.bind(double: JSONFileStore.sqliteTimestamp(from: now), at: 4)
        try statement.bind(double: JSONFileStore.sqliteTimestamp(from: now), at: 5)
        try statement.bind(double: JSONFileStore.sqliteTimestamp(from: now), at: 6)
        _ = try statement.step()
    }

    private func insertParseHistory(
        draft: RecordDraft,
        note: String,
        category: Category,
        amountCents: Int64
    ) throws {
        let statement = try requireDatabase().prepare(
            """
            INSERT INTO parse_history (
                id, input_text, parsed_amount_cents, parsed_category_id, parsed_note, final_category_id, was_user_modified, created_at
            ) VALUES (?, ?, ?, ?, ?, ?, ?, ?);
            """
        )
        try statement.bind(text: UUID().uuidString, at: 1)
        try statement.bind(text: draft.sourceText, at: 2)
        try statement.bind(int64: amountCents, at: 3)
        try statement.bind(text: (draft.suggestedCategoryID ?? draft.categoryID)?.uuidString, at: 4)
        try statement.bind(text: note, at: 5)
        try statement.bind(text: category.id.uuidString, at: 6)
        try statement.bind(bool: draft.suggestedCategoryID.map { $0 != category.id } ?? false, at: 7)
        try statement.bind(double: JSONFileStore.sqliteTimestamp(from: Date()), at: 8)
        _ = try statement.step()
    }

    private func insertAnalyticsEvent(
        name: AnalyticsEventName,
        payload: [String: String] = [:],
        createdAt: Date = Date()
    ) throws {
        let statement = try requireDatabase().prepare(
            """
            INSERT INTO analytics_events (
                id, event_name, payload_json, created_at
            ) VALUES (?, ?, ?, ?);
            """
        )
        try statement.bind(text: UUID().uuidString, at: 1)
        try statement.bind(text: name.rawValue, at: 2)
        try statement.bind(text: analyticsService.payloadJSON(from: payload), at: 3)
        try statement.bind(double: JSONFileStore.sqliteTimestamp(from: createdAt), at: 4)
        _ = try statement.step()
    }

    private func fetchAnalyticsEvents() throws -> [AnalyticsEvent] {
        let statement = try requireDatabase().prepare(
            """
            SELECT id, event_name, payload_json, created_at
            FROM analytics_events
            ORDER BY created_at ASC;
            """
        )

        var events: [AnalyticsEvent] = []
        while try statement.step() {
            guard
                let id = statement.uuid(at: 0),
                let rawName = statement.string(at: 1),
                let name = AnalyticsEventName(rawValue: rawName),
                let createdAt = statement.date(at: 3)
            else {
                throw LedgerStoreError.invalidRow("埋点事件字段解析失败。")
            }
            events.append(
                AnalyticsEvent(
                    id: id,
                    name: name,
                    payloadJSON: statement.string(at: 2),
                    createdAt: createdAt
                )
            )
        }
        return events
    }

    private func fetchAliasSuggestedCategory(
        normalizedText: String,
        kind: RecordKind,
        categories: [Category]
    ) throws -> Category? {
        let queryText = normalizedAliasText(normalizedText)
        guard queryText.count >= 2 else { return nil }

        let categoryByID = Dictionary(uniqueKeysWithValues: categories.map { ($0.id, $0) })
        let statement = try requireDatabase().prepare(
            """
            SELECT normalized_text, category_id
            FROM category_alias_memory
            ORDER BY hit_count DESC, last_used_at DESC
            LIMIT 80;
            """
        )

        while try statement.step() {
            guard
                let aliasText = statement.string(at: 0),
                aliasText.count >= 2,
                let categoryID = statement.uuid(at: 1),
                let category = categoryByID[categoryID],
                category.kind == kind
            else {
                continue
            }

            if queryText.contains(aliasText) || aliasText.contains(queryText) {
                return category
            }
        }

        return nil
    }

    private func normalizedAliasText(_ text: String) -> String {
        let halfwidth = text.applyingTransform(.fullwidthToHalfwidth, reverse: false) ?? text
        return halfwidth
            .lowercased()
            .replacingOccurrences(of: #"(?:(?:¥|￥|rmb|cny)\s*)?\d{1,6}(?:[.,]\d{1,2})?\s*(?:元|块钱|块|人民币|rmb|cny|¥|￥)?"#, with: " ", options: [.regularExpression, .caseInsensitive])
            .replacingOccurrences(of: #"\b\d{1,2}\s*[:：]\s*\d{1,2}\b"#, with: " ", options: .regularExpression)
            .replacingOccurrences(of: #"[，,。.!！?？:：]+"#, with: " ", options: .regularExpression)
            .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func makeCSV(from records: [LedgerRecord]) -> String {
        let formatter = ISO8601DateFormatter()
        let header = [
            "id",
            "type",
            "amount_cents",
            "amount",
            "category",
            "note",
            "occurred_at",
            "source_text",
            "created_at",
            "updated_at"
        ].joined(separator: ",")

        let rows = records.map { record in
            [
                record.id.uuidString,
                record.kind.rawValue,
                String(record.amountCents),
                TallyAmountCodec.editorText(from: record.amountCents),
                record.category.localizedName,
                record.note,
                formatter.string(from: record.occurredAt),
                record.sourceText,
                formatter.string(from: record.createdAt),
                formatter.string(from: record.updatedAt)
            ]
            .map { csvEscape($0) }
            .joined(separator: ",")
        }

        return ([header] + rows).joined(separator: "\n") + "\n"
    }

    private func csvEscape(_ value: String) -> String {
        let escaped = value.replacingOccurrences(of: "\"", with: "\"\"")
        if escaped.contains(",") || escaped.contains("\"") || escaped.contains("\n") || escaped.contains("\r") {
            return "\"\(escaped)\""
        }
        return escaped
    }

    private func fetchCategories() throws -> [Category] {
        let statement = try requireDatabase().prepare(
            """
            SELECT id, name, icon, tint_hex, record_kind, sort_order, is_system, created_at, updated_at
            FROM categories
            ORDER BY sort_order ASC, name ASC;
            """
        )

        var categories: [Category] = []
        while try statement.step() {
            categories.append(try parseCategory(from: statement))
        }
        return categories
    }

    private func fetchCategory(id: UUID) throws -> Category? {
        let statement = try requireDatabase().prepare(
            """
            SELECT id, name, icon, tint_hex, record_kind, sort_order, is_system, created_at, updated_at
            FROM categories
            WHERE id = ?
            LIMIT 1;
            """
        )
        try statement.bind(text: id.uuidString, at: 1)
        guard try statement.step() else { return nil }
        return try parseCategory(from: statement)
    }

    private func activeRecordCount(categoryID: UUID) throws -> Int {
        let statement = try requireDatabase().prepare(
            """
            SELECT COUNT(*)
            FROM records
            WHERE category_id = ? AND deleted_at IS NULL;
            """
        )
        try statement.bind(text: categoryID.uuidString, at: 1)
        guard try statement.step() else { return 0 }
        return Int(statement.int64(at: 0))
    }

    private func ensurePreviewRecordIfNeeded(database: SQLiteDatabaseHandle) throws {
        guard AppRuntime.shouldLaunchFirstRecordDetail else { return }
        guard try fetchActiveRecords().isEmpty else { return }

        let allCategories = try fetchCategories()
        guard let category = allCategories.first(where: { $0.kind == .expense }) else { return }

        let previewID = UUID()
        let now = Date()
        let occurredAt = Calendar.autoupdatingCurrent.date(byAdding: .hour, value: -2, to: now) ?? now
        let statement = try database.prepare(
            """
            INSERT INTO records (
                id, kind, amount_cents, note, source_text, occurred_at, category_id, created_at, updated_at, deleted_at
            ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, NULL);
            """
        )
        try statement.bind(text: previewID.uuidString, at: 1)
        try statement.bind(text: RecordKind.expense.rawValue, at: 2)
        try statement.bind(int64: 2800, at: 3)
        try statement.bind(text: L10n.string("preview.record.note", fallback: "午饭 · 公司楼下"), at: 4)
        try statement.bind(text: L10n.string("preview.record.source", fallback: "午饭 28"), at: 5)
        try statement.bind(double: JSONFileStore.sqliteTimestamp(from: occurredAt), at: 6)
        try statement.bind(text: category.id.uuidString, at: 7)
        try statement.bind(double: JSONFileStore.sqliteTimestamp(from: now), at: 8)
        try statement.bind(double: JSONFileStore.sqliteTimestamp(from: now), at: 9)
        _ = try statement.step()
    }

    private func fetchCategoryRules() throws -> [CategoryRule] {
        let statement = try requireDatabase().prepare(
            """
            SELECT id, category_id, keyword, priority, created_at, updated_at
            FROM category_rules
            ORDER BY priority DESC, keyword ASC;
            """
        )

        var rules: [CategoryRule] = []
        while try statement.step() {
            guard
                let id = statement.uuid(at: 0),
                let categoryID = statement.uuid(at: 1),
                let keyword = statement.string(at: 2),
                let createdAt = statement.date(at: 4),
                let updatedAt = statement.date(at: 5)
            else {
                throw LedgerStoreError.invalidRow("分类规则字段缺失。")
            }

            rules.append(
                CategoryRule(
                    id: id,
                    categoryID: categoryID,
                    keyword: keyword,
                    priority: Int(statement.int64(at: 3)),
                    createdAt: createdAt,
                    updatedAt: updatedAt
                )
            )
        }
        return rules
    }

    private func fetchRecord(id: UUID) throws -> LedgerRecord? {
        let statement = try requireDatabase().prepare(
            """
            SELECT
                r.id, r.kind, r.amount_cents, r.note, r.source_text, r.occurred_at, r.created_at, r.updated_at, r.deleted_at,
                c.id, c.name, c.icon, c.tint_hex, c.record_kind, c.sort_order, c.is_system, c.created_at, c.updated_at
            FROM records r
            JOIN categories c ON c.id = r.category_id
            WHERE r.id = ? AND r.deleted_at IS NULL
            LIMIT 1;
            """
        )
        try statement.bind(text: id.uuidString, at: 1)
        guard try statement.step() else { return nil }
        return try parseLedgerRecord(from: statement)
    }

    private func fetchActiveRecords() throws -> [LedgerRecord] {
        let statement = try requireDatabase().prepare(
            """
            SELECT
                r.id, r.kind, r.amount_cents, r.note, r.source_text, r.occurred_at, r.created_at, r.updated_at, r.deleted_at,
                c.id, c.name, c.icon, c.tint_hex, c.record_kind, c.sort_order, c.is_system, c.created_at, c.updated_at
            FROM records r
            JOIN categories c ON c.id = r.category_id
            WHERE r.deleted_at IS NULL
            ORDER BY r.occurred_at DESC, r.created_at DESC;
            """
        )

        var records: [LedgerRecord] = []
        while try statement.step() {
            records.append(try parseLedgerRecord(from: statement))
        }
        return records
    }

    private func fetchActiveRecords(from startDate: Date, to endDate: Date) throws -> [LedgerRecord] {
        let statement = try requireDatabase().prepare(
            """
            SELECT
                r.id, r.kind, r.amount_cents, r.note, r.source_text, r.occurred_at, r.created_at, r.updated_at, r.deleted_at,
                c.id, c.name, c.icon, c.tint_hex, c.record_kind, c.sort_order, c.is_system, c.created_at, c.updated_at
            FROM records r
            JOIN categories c ON c.id = r.category_id
            WHERE r.deleted_at IS NULL
                AND r.occurred_at >= ?
                AND r.occurred_at < ?
            ORDER BY r.occurred_at DESC, r.created_at DESC;
            """
        )
        try statement.bind(double: JSONFileStore.sqliteTimestamp(from: startDate), at: 1)
        try statement.bind(double: JSONFileStore.sqliteTimestamp(from: endDate), at: 2)

        var records: [LedgerRecord] = []
        while try statement.step() {
            records.append(try parseLedgerRecord(from: statement))
        }
        return records
    }

    private func parseCategory(from statement: SQLiteStatement, offset: Int32 = 0) throws -> Category {
        guard
            let id = statement.uuid(at: offset + 0),
            let name = statement.string(at: offset + 1),
            let icon = statement.string(at: offset + 2),
            let tintHex = statement.string(at: offset + 3),
            let rawKind = statement.string(at: offset + 4),
            let kind = RecordKind(rawValue: rawKind),
            let createdAt = statement.date(at: offset + 7),
            let updatedAt = statement.date(at: offset + 8)
        else {
            throw LedgerStoreError.invalidRow("分类字段解析失败。")
        }

        return Category(
            id: id,
            name: name,
            icon: icon,
            tintHex: tintHex,
            kind: kind,
            sortOrder: Int(statement.int64(at: offset + 5)),
            isSystem: statement.bool(at: offset + 6),
            createdAt: createdAt,
            updatedAt: updatedAt
        )
    }

    private func parseLedgerRecord(from statement: SQLiteStatement) throws -> LedgerRecord {
        guard
            let id = statement.uuid(at: 0),
            let rawKind = statement.string(at: 1),
            let kind = RecordKind(rawValue: rawKind),
            let note = statement.string(at: 3),
            let sourceText = statement.string(at: 4),
            let occurredAt = statement.date(at: 5),
            let createdAt = statement.date(at: 6),
            let updatedAt = statement.date(at: 7)
        else {
            throw LedgerStoreError.invalidRow("流水字段解析失败。")
        }

        let category = try parseCategory(from: statement, offset: 9)
        return LedgerRecord(
            id: id,
            kind: kind,
            amountCents: statement.int64(at: 2),
            note: note,
            occurredAt: occurredAt,
            category: category,
            sourceText: sourceText,
            createdAt: createdAt,
            updatedAt: updatedAt,
            deletedAt: statement.date(at: 8)
        )
    }

    private func resolveCategory(
        preferredID: UUID?,
        kind: RecordKind,
        categories: [Category]
    ) throws -> Category {
        if let preferredID,
           let matched = categories.first(where: { $0.id == preferredID && $0.kind == kind }) {
            return matched
        }

        if let fallback = categories.first(where: { $0.kind == kind && $0.name == (kind == .income ? "收入" : "其他") }) {
            return fallback
        }

        if let fallback = categories.first(where: { $0.kind == kind }) {
            return fallback
        }

        throw LedgerStoreError.invalidCategory
    }

    private func requireDatabase() throws -> SQLiteDatabaseHandle {
        guard let database else {
            throw LedgerStoreError.databaseUnavailable
        }
        return database
    }
}

actor DataRefreshService {
    private let repository: LedgerSnapshotRepository

    init(repository: LedgerSnapshotRepository = LedgerSnapshotRepository()) {
        self.repository = repository
    }

    func loadInitialSnapshot() async -> TemplateSnapshot {
        await repository.loadSnapshot()
    }

    func refreshSnapshot(current: TemplateSnapshot?) async -> TemplateSnapshot {
        await repository.refreshSnapshot(current: current)
    }

    func resetSnapshot() async -> TemplateSnapshot {
        await repository.resetSnapshot()
    }
}
