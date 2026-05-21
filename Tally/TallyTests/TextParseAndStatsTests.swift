import XCTest
import UIKit
@testable import Tally

final class TextParseAndStatsTests: XCTestCase {
    func testTextParseServiceCoversMVPExamplesAndAmountEdges() {
        let parser = TextParseService(calendar: testCalendar)
        let referenceDate = makeDate(year: 2026, month: 5, day: 12, hour: 10, minute: 30)

        let examples: [(String, Int64, UUID)] = [
            ("奶茶 18", 1_800, SeedCatalog.diningCategoryID),
            ("午饭32", 3_200, SeedCatalog.diningCategoryID),
            ("昨天咖啡 25", 2_500, SeedCatalog.diningCategoryID),
            ("滴滴打车 16.5", 1_650, SeedCatalog.commuteCategoryID)
        ]

        for (input, amountCents, categoryID) in examples {
            let result = parser.parse(
                input,
                categories: SeedCatalog.defaultCategories,
                rules: SeedCatalog.defaultCategoryRules,
                referenceDate: referenceDate
            )

            XCTAssertEqual(result.draft.amountCents, amountCents, "金额解析失败：\(input)")
            XCTAssertEqual(result.suggestedCategory?.id, categoryID, "分类建议失败：\(input)")
            XCTAssertFalse(result.draft.note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }

        let yesterday = parser.parse(
            "昨天咖啡 25",
            categories: SeedCatalog.defaultCategories,
            rules: SeedCatalog.defaultCategoryRules,
            referenceDate: referenceDate
        )
        XCTAssertTrue(testCalendar.isDate(yesterday.draft.occurredAt, inSameDayAs: makeDate(year: 2026, month: 5, day: 11)))

        let missingAmount = parser.parse(
            "奶茶",
            categories: SeedCatalog.defaultCategories,
            rules: SeedCatalog.defaultCategoryRules,
            referenceDate: referenceDate
        )
        XCTAssertNil(missingAmount.draft.amountCents)
        XCTAssertTrue(missingAmount.needsUserConfirmation)

        let multipleAmounts = parser.parse(
            "午饭 18 优惠 2",
            categories: SeedCatalog.defaultCategories,
            rules: SeedCatalog.defaultCategoryRules,
            referenceDate: referenceDate
        )
        XCTAssertGreaterThanOrEqual(multipleAmounts.amountCandidates.count, 2)
        XCTAssertTrue(multipleAmounts.needsUserConfirmation)
    }

    func testStatsServiceUsesNaturalWeekForDashboardWeekMetric() {
        let service = StatsService(calendar: testCalendar)
        let referenceDate = makeDate(year: 2026, month: 5, day: 12, hour: 12)
        let records = [
            makeRecord(amountCents: 10_000, occurredAt: makeDate(year: 2026, month: 5, day: 10)), // Sunday, outside current natural week.
            makeRecord(amountCents: 20_000, occurredAt: makeDate(year: 2026, month: 5, day: 11)),
            makeRecord(amountCents: 30_000, occurredAt: makeDate(year: 2026, month: 5, day: 12)),
            makeRecord(amountCents: 40_000, occurredAt: makeDate(year: 2026, month: 5, day: 6))
        ]

        let summary = service.makeDashboardSummary(records: records, referenceDate: referenceDate)

        XCTAssertEqual(summary.weekExpenseCents, 50_000)
        XCTAssertEqual(summary.last7Days.reduce(0) { $0 + $1.expenseCents }, 100_000)
        XCTAssertEqual(summary.feedbackInsight.kind, .streak)
    }

    func testAliasMemoryAndAnalyticsCloseCategoryCorrectionLoop() async throws {
        let fileStore = JSONFileStore(databaseFilename: "tally-alias-test-\(UUID().uuidString).sqlite3")
        defer { try? fileStore.resetDatabaseFile() }

        let ledgerStore = LedgerStore(fileStore: fileStore)
        let initialParse = await ledgerStore.parseInput("瑞幸 28")
        var correctedDraft = initialParse.draft
        correctedDraft.categoryID = SeedCatalog.diningCategoryID
        correctedDraft.suggestedCategoryID = initialParse.suggestedCategory?.id
        correctedDraft.createdAt = makeDate(year: 2026, month: 5, day: 12)
        correctedDraft.updatedAt = correctedDraft.createdAt

        let saved = try await ledgerStore.saveRecord(from: correctedDraft)
        XCTAssertEqual(saved.category.id, SeedCatalog.diningCategoryID)

        let nextParse = await ledgerStore.parseInput("瑞幸 18")
        XCTAssertEqual(nextParse.suggestedCategory?.id, SeedCatalog.diningCategoryID)

        let events = try await ledgerStore.analyticsEvents()
        XCTAssertTrue(events.contains { $0.name == .quickAddParseSucceeded })
        XCTAssertTrue(events.contains { $0.name == .categoryChangedAfterParse })
        XCTAssertTrue(events.contains { $0.name == .recordSaved })

        let exportURL = try await ledgerStore.exportCSVFile()
        let csv = try String(contentsOf: exportURL, encoding: .utf8)
        XCTAssertTrue(csv.contains("瑞幸"))
        XCTAssertTrue(csv.contains("amount_cents"))
    }

    func testCurrencyUnitsKeepRequestedPriorityAndMarkers() {
        XCTAssertEqual(
            Array(TallyCurrencyUnit.allCases.prefix(6)),
            [.cny, .usd, .rub, .jpy, .krw, .hkd]
        )
        XCTAssertTrue(TallyCurrencyUnit.allCases.contains(.chf))
        XCTAssertTrue(TallyCurrencyUnit.allCases.contains(.inr))
        XCTAssertTrue(TallyCurrencyUnit.allCases.contains(.twd))
        XCTAssertEqual(TallyCurrencyUnit.detected(in: "咖啡 100 RUB"), .rub)
        XCTAssertEqual(TallyCurrencyUnit.detected(in: "韩国交通 ₩12000"), .krw)
        XCTAssertEqual(TallyCurrencyUnit.detected(in: "台北打车 NT$320"), .twd)
        XCTAssertEqual(TallyCurrencyUnit.detected(in: "曼谷交通 THB120"), .thb)
        XCTAssertTrue(TallyAmountCodec.conversionSummary(for: .rub).contains("RUB"))
    }

    func testProfileAvatarStoreSavesLoadsAndDownscalesLocalImage() throws {
        let directoryURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("tally-avatar-test-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: directoryURL) }

        let sourceImage = UIGraphicsImageRenderer(size: CGSize(width: 800, height: 400)).image { context in
            UIColor.systemTeal.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 800, height: 400))
        }

        let avatarImage = ProfileAvatarStore.downscaledImage(from: sourceImage)
        XCTAssertLessThanOrEqual(max(avatarImage.size.width, avatarImage.size.height), ProfileAvatarStore.maxSide + 0.5)

        let filename = try ProfileAvatarStore.saveImage(avatarImage, directoryURL: directoryURL)
        XCTAssertEqual(filename, ProfileAvatarStore.avatarFilename)
        XCTAssertTrue(
            FileManager.default.fileExists(
                atPath: ProfileAvatarStore.avatarURL(filename: filename, directoryURL: directoryURL).path
            )
        )

        let loadedImage = try XCTUnwrap(ProfileAvatarStore.loadImage(filename: filename, directoryURL: directoryURL))
        XCTAssertLessThanOrEqual(max(loadedImage.size.width, loadedImage.size.height), ProfileAvatarStore.maxSide + 0.5)
    }

    func testCustomCategoriesPersistAndSeedDoesNotOverwriteEdits() async throws {
        let fileStore = JSONFileStore(databaseFilename: "tally-category-test-\(UUID().uuidString).sqlite3")
        defer { try? fileStore.resetDatabaseFile() }

        let ledgerStore = LedgerStore(fileStore: fileStore)
        let customCategory = Category(
            id: UUID(),
            name: "咖啡",
            icon: "cup.and.saucer.fill",
            tintHex: "#F59E0B",
            kind: .expense,
            sortOrder: 15,
            isSystem: false,
            createdAt: makeDate(year: 2026, month: 5, day: 14),
            updatedAt: makeDate(year: 2026, month: 5, day: 14)
        )

        let savedCustomCategory = try await ledgerStore.upsertCategory(customCategory)
        var categories = try await ledgerStore.categories()
        XCTAssertTrue(categories.contains { $0.id == savedCustomCategory.id && $0.localizedName == "咖啡" })

        try await ledgerStore.deleteCustomCategory(id: savedCustomCategory.id)
        categories = try await ledgerStore.categories()
        XCTAssertFalse(categories.contains { $0.id == savedCustomCategory.id })

        var diningCategory = try XCTUnwrap(categories.first { $0.id == SeedCatalog.diningCategoryID })
        diningCategory.name = "吃喝"
        _ = try await ledgerStore.upsertCategory(diningCategory)

        let restartedStore = LedgerStore(fileStore: fileStore)
        let reloadedCategories = try await restartedStore.categories()
        let reloadedDiningCategory = try XCTUnwrap(
            reloadedCategories.first { $0.id == SeedCatalog.diningCategoryID }
        )
        XCTAssertEqual(reloadedDiningCategory.localizedName, "吃喝")
    }

    func testHomeQuickCategoriesPreferCustomExpenseCategories() {
        let customCategory = Category(
            id: UUID(),
            name: "咖啡",
            icon: "cup.and.saucer.fill",
            tintHex: "#F59E0B",
            kind: .expense,
            sortOrder: 999,
            isSystem: false,
            createdAt: makeDate(year: 2026, month: 5, day: 14),
            updatedAt: makeDate(year: 2026, month: 5, day: 14)
        )

        let quickCategories = HomeQuickCategoryPolicy.categories(
            from: SeedCatalog.defaultCategories + [customCategory]
        )

        XCTAssertEqual(quickCategories.first?.id, customCategory.id)
        XCTAssertTrue(quickCategories.contains { $0.id == SeedCatalog.diningCategoryID })
        XCTAssertEqual(quickCategories.count, 6)
    }

    private var testCalendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 8 * 60 * 60)!
        calendar.locale = Locale(identifier: "zh_CN")
        calendar.firstWeekday = 2
        return calendar
    }

    private func makeDate(
        year: Int,
        month: Int,
        day: Int,
        hour: Int = 12,
        minute: Int = 0
    ) -> Date {
        DateComponents(
            calendar: testCalendar,
            timeZone: testCalendar.timeZone,
            year: year,
            month: month,
            day: day,
            hour: hour,
            minute: minute
        ).date!
    }

    private func makeRecord(
        amountCents: Int64,
        occurredAt: Date,
        kind: RecordKind = .expense,
        category: Tally.Category = SeedCatalog.defaultCategories[0]
    ) -> LedgerRecord {
        LedgerRecord(
            id: UUID(),
            kind: kind,
            amountCents: amountCents,
            note: "测试记录",
            occurredAt: occurredAt,
            category: category,
            sourceText: "测试记录 \(amountCents)",
            createdAt: occurredAt,
            updatedAt: occurredAt,
            deletedAt: nil
        )
    }
}
