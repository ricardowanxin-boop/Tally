import XCTest
@testable import Tally

final class ReceiptRecognitionTests: XCTestCase {
    func testReceiptParseServiceExtractsFirstTransactionAmountFromBillLines() {
        let lines = [
            "4月",
            "支出 ¥ 1,366.48",
            "收入 ¥ 22.90",
            "今年累计已省 ¥34",
            "客服QQ: 80807136; 订单号: LD2... -146.78",
            "商业服务",
            "尔颂企业礼:PD0427200755534fb7c0f... -13.50",
            "文化休闲",
            "App Store & Apple Music -28.00"
        ]

        let result = ReceiptParseService().parse(lines: lines, sourceLabel: "账单截图")

        XCTAssertTrue(result.inputText.contains("146.78"), "真实账单列表应优先取第一条交易金额，实际：\(result.inputText)")
        XCTAssertFalse(result.inputText.contains("1366.48"), "月度汇总金额不能被当成单笔交易金额。")
        XCTAssertFalse(result.inputText.contains("22.9"), "月度收入汇总不能被当成单笔交易金额。")
    }

    func testReceiptParseServiceIgnoresDiscountSummaryAmounts() {
        let lines = [
            "贴纸新功能",
            "今年累计已省 ¥34",
            "App Store & Apple Music -28.00",
            "自动扣款成功"
        ]

        let result = ReceiptParseService().parse(lines: lines, sourceLabel: "账单截图")

        XCTAssertTrue(result.inputText.contains("28"), "应提取真实扣款金额，实际：\(result.inputText)")
        XCTAssertFalse(result.inputText.contains("34"), "省钱/优惠类金额不能覆盖真实交易金额。")
    }

    func testReceiptParseServiceExtractsMultipleTransactionsFromPaymentListOCRLines() {
        let transactions = ReceiptParseService().parseTransactions(
            lines: paymentListOCRFixture(),
            sourceLabel: "账单截图",
            referenceDate: makeReferenceDate()
        )

        let amountCents = transactions.map(\.amountCents)
        XCTAssertTrue(amountCents.contains(3_200), "未识别 -32.00 交易：\(transactions)")
        XCTAssertTrue(amountCents.contains(100), "未识别 -1.00 交易：\(transactions)")
        XCTAssertTrue(amountCents.contains(2_470), "未识别 24.70/+24.70 交易：\(transactions)")
        XCTAssertTrue(amountCents.contains(10_000), "未识别 -100.00 交易：\(transactions)")
        XCTAssertTrue(amountCents.contains(550), "未识别 -5.50 交易：\(transactions)")
        XCTAssertFalse(amountCents.contains(69_986), "不能把月度支出汇总当作交易。")
        XCTAssertFalse(amountCents.contains(3_400), "不能把今年累计已省金额当作交易。")

        XCTAssertTrue(
            transactions.contains { $0.merchant.localizedCaseInsensitiveContains("App Store") && $0.sourceCategory == "文化休闲" },
            "App Store 交易没有带出商户和来源分类：\(transactions)"
        )
        XCTAssertTrue(
            transactions.contains { $0.merchant.localizedCaseInsensitiveContains("智慧零售") && $0.amountCents == 550 },
            "底部可见交易没有被识别：\(transactions)"
        )
    }

    func testReceiptTransactionCategoryMappingUsesSourceCategoryAndIncomeSign() {
        let transactions = ReceiptParseService().parseTransactions(
            lines: paymentListOCRFixture(),
            sourceLabel: "账单截图",
            referenceDate: makeReferenceDate()
        )

        let dailyGoods = transactions.first { $0.sourceCategory == "日用百货" }
        XCTAssertEqual(dailyGoods?.suggestedCategoryID, SeedCatalog.shoppingCategoryID)

        let entertainment = transactions.first { $0.sourceCategory == "文化休闲" }
        XCTAssertEqual(entertainment?.suggestedCategoryID, SeedCatalog.entertainmentCategoryID)

        let positiveTransfer = transactions.first { $0.rawAmount.contains("+24.70") }
        XCTAssertEqual(positiveTransfer?.kind, .income)
        XCTAssertEqual(positiveTransfer?.suggestedCategoryID, SeedCatalog.incomeCategoryID)
    }

    func testUnreadableNonEmptyImageDataFallsBackToManualAmountDraft() async throws {
        let unreadableImageData = Data("not an image".utf8)

        do {
            _ = try await OCRService().recognizeText(from: unreadableImageData)
            XCTFail("不可解码的非空图片数据不应被 OCR 成功。")
        } catch ReceiptInputError.imageDecodeFailed {
            // Expected: the fallback path below should still create an editable draft input.
        } catch {
            XCTFail("不可解码图片应进入安全失败路径，实际错误：\(error)")
        }

        let fallback = ReceiptParseService().fallbackInput(from: unreadableImageData, sourceLabel: "账单截图")
        let result = try XCTUnwrap(fallback, "非空但无法 OCR 的图片数据应生成手动补金额草稿输入。")

        XCTAssertEqual(result.inputText, "账单截图 ")
        XCTAssertEqual(result.previewText, "")

        let parseResult = TextParseService().parse(
            result.inputText,
            categories: SeedCatalog.defaultCategories,
            rules: SeedCatalog.defaultCategoryRules,
            referenceDate: Date(timeIntervalSince1970: 1_774_800_000)
        )

        XCTAssertNil(parseResult.draft.amountCents, "兜底输入不应凭空生成金额。")
        XCTAssertTrue(parseResult.amountCandidates.isEmpty)
        XCTAssertTrue(parseResult.needsUserConfirmation)
        XCTAssertTrue(
            parseResult.warnings.contains { $0.contains("金额") && $0.contains("手动") },
            "兜底输入应提示用户手动填写金额，实际：\(parseResult.warnings)"
        )
    }

    func testEmptyImageDataDoesNotCreateFallbackDraft() {
        let fallback = ReceiptParseService().fallbackInput(from: Data(), sourceLabel: "账单截图")

        XCTAssertNil(fallback, "空 Data 应返回 nil，避免生成不可恢复的空草稿。")
    }

    func testOCRServiceRecognizesProvidedBillImageAndProducesUsableDraft() async throws {
        let imageData = try Data(contentsOf: providedBillFixtureURL())
        let lines = try await OCRService().recognizeText(from: imageData)

        XCTAssertFalse(lines.isEmpty, "真实账单图片 OCR 不应为空。")
        XCTAssertTrue(
            lines.contains { line in
                ["App Store", "客服", "尔颂", "146.78", "28.00", "13.50"].contains { line.localizedCaseInsensitiveContains($0) }
            },
            "OCR 结果没有包含账单中的可核验文字或金额：\(lines.joined(separator: " / "))"
        )

        let result = ReceiptParseService().parse(lines: lines, sourceLabel: "账单截图")
        XCTAssertFalse(result.inputText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        XCTAssertFalse(result.inputText.contains("1366.48"), "真实图片解析不应把月度支出汇总当作单笔交易。OCR：\(lines.joined(separator: " / "))")
    }

    func testProvidedBillImageCanBeParsedAndSavedAsLedgerRecord() async throws {
        let imageData = try Data(contentsOf: providedBillFixtureURL())
        let lines = try await OCRService().recognizeText(from: imageData)
        let recognition = ReceiptParseService().parse(lines: lines, sourceLabel: "账单截图")
        let parseResult = TextParseService().parse(
            recognition.inputText,
            categories: SeedCatalog.defaultCategories,
            rules: SeedCatalog.defaultCategoryRules,
            referenceDate: Date(timeIntervalSince1970: 1_774_800_000)
        )

        var draft = parseResult.draft
        guard let amountCents = draft.amountCents else {
            return XCTFail("真实账单解析结果没有生成可保存草稿：\(recognition.inputText)")
        }

        XCTAssertGreaterThan(amountCents, 0)
        XCTAssertNotEqual(amountCents, 136_648, "不能把月度汇总支出保存成单笔记录。OCR：\(lines.joined(separator: " / "))")

        let fileStore = JSONFileStore(databaseFilename: "tally-receipt-test-\(UUID().uuidString).sqlite3")
        defer { try? fileStore.resetDatabaseFile() }

        let ledgerStore = LedgerStore(fileStore: fileStore)
        let timestamp = Date(timeIntervalSince1970: 1_774_800_000)
        draft.sourceText = recognition.inputText
        draft.createdAt = timestamp
        draft.updatedAt = timestamp

        let savedRecord = try await ledgerStore.saveRecord(from: draft)
        let records = try await ledgerStore.records(inMonthContaining: savedRecord.occurredAt)

        XCTAssertEqual(savedRecord.kind, .expense)
        XCTAssertEqual(savedRecord.amountCents, amountCents)
        XCTAssertEqual(savedRecord.sourceText, recognition.inputText)
        XCTAssertFalse(savedRecord.note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        XCTAssertTrue(records.contains { $0.id == savedRecord.id }, "保存后的真实账单记录没有从账本读回来。")
    }

    private func providedBillFixtureURL() throws -> URL {
        let testFileURL = URL(fileURLWithPath: #filePath)
        let workspaceRoot = testFileURL
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let fixtureURL = workspaceRoot
            .appendingPathComponent("账单")
            .appendingPathComponent("729314be175eee4ff5faedd6e325cf83.jpg")

        XCTAssertTrue(FileManager.default.fileExists(atPath: fixtureURL.path), "缺少真实账单测试图片：\(fixtureURL.path)")
        return fixtureURL
    }

    private func makeReferenceDate() -> Date {
        var components = DateComponents()
        components.calendar = Calendar.tallyDefault
        components.timeZone = TimeZone(secondsFromGMT: 8 * 60 * 60)
        components.year = 2026
        components.month = 5
        components.day = 14
        components.hour = 14
        components.minute = 25
        return components.date ?? Date(timeIntervalSince1970: 1_747_219_500)
    }

    private func paymentListOCRFixture() -> [OCRRecognizedLine] {
        [
            OCRRecognizedLine(text: "支出", boundingBox: CGRect(x: 0.073, y: 0.756, width: 0.066, height: 0.017)),
            OCRRecognizedLine(text: "¥699.86", boundingBox: CGRect(x: 0.066, y: 0.732, width: 0.159, height: 0.020)),
            OCRRecognizedLine(text: "收入", boundingBox: CGRect(x: 0.407, y: 0.756, width: 0.066, height: 0.017)),
            OCRRecognizedLine(text: "¥24.70", boundingBox: CGRect(x: 0.407, y: 0.732, width: 0.133, height: 0.021)),
            OCRRecognizedLine(text: "今年累计已省", boundingBox: CGRect(x: 0.697, y: 0.766, width: 0.174, height: 0.015)),
            OCRRecognizedLine(text: "¥34", boundingBox: CGRect(x: 0.697, y: 0.748, width: 0.047, height: 0.013)),
            OCRRecognizedLine(text: "绯色回响官服自抽安卓官服苹果...", boundingBox: CGRect(x: 0.170, y: 0.624, width: 0.549, height: 0.020)),
            OCRRecognizedLine(text: "日用百货", boundingBox: CGRect(x: 0.174, y: 0.594, width: 0.126, height: 0.017)),
            OCRRecognizedLine(text: "今天 11:57", boundingBox: CGRect(x: 0.170, y: 0.567, width: 0.152, height: 0.018)),
            OCRRecognizedLine(text: "-32.00", boundingBox: CGRect(x: 0.801, y: 0.619, width: 0.139, height: 0.025)),
            OCRRecognizedLine(text: "App Store & Apple Music", boundingBox: CGRect(x: 0.170, y: 0.500, width: 0.394, height: 0.020)),
            OCRRecognizedLine(text: "文化休闲", boundingBox: CGRect(x: 0.170, y: 0.471, width: 0.129, height: 0.019)),
            OCRRecognizedLine(text: "今天 09:21", boundingBox: CGRect(x: 0.170, y: 0.442, width: 0.152, height: 0.021)),
            OCRRecognizedLine(text: "-1.00", boundingBox: CGRect(x: 0.830, y: 0.496, width: 0.111, height: 0.026)),
            OCRRecognizedLine(text: "余额宝-自动转入", boundingBox: CGRect(x: 0.170, y: 0.378, width: 0.274, height: 0.020)),
            OCRRecognizedLine(text: "投资理财", boundingBox: CGRect(x: 0.170, y: 0.349, width: 0.129, height: 0.019)),
            OCRRecognizedLine(text: "今天 01:37", boundingBox: CGRect(x: 0.170, y: 0.319, width: 0.149, height: 0.022)),
            OCRRecognizedLine(text: "24.70", boundingBox: CGRect(x: 0.826, y: 0.372, width: 0.117, height: 0.028)),
            OCRRecognizedLine(text: "【链动小铺】结算货款单号：C260514P...", boundingBox: CGRect(x: 0.167, y: 0.254, width: 0.609, height: 0.022)),
            OCRRecognizedLine(text: "转账红包", boundingBox: CGRect(x: 0.170, y: 0.226, width: 0.130, height: 0.018)),
            OCRRecognizedLine(text: "今天 01:37", boundingBox: CGRect(x: 0.170, y: 0.197, width: 0.149, height: 0.020)),
            OCRRecognizedLine(text: "+24.70", boundingBox: CGRect(x: 0.804, y: 0.253, width: 0.136, height: 0.022)),
            OCRRecognizedLine(text: "账户充值_wanxin", boundingBox: CGRect(x: 0.170, y: 0.129, width: 0.281, height: 0.023)),
            OCRRecognizedLine(text: "商业服务", boundingBox: CGRect(x: 0.170, y: 0.103, width: 0.130, height: 0.018)),
            OCRRecognizedLine(text: "昨天 15:29", boundingBox: CGRect(x: 0.170, y: 0.075, width: 0.152, height: 0.018)),
            OCRRecognizedLine(text: "-100.00", boundingBox: CGRect(x: 0.779, y: 0.126, width: 0.161, height: 0.027)),
            OCRRecognizedLine(text: "智慧零售开门柜订单", boundingBox: CGRect(x: 0.170, y: 0.010, width: 0.334, height: 0.020)),
            OCRRecognizedLine(text: "-5.50", boundingBox: CGRect(x: 0.823, y: 0.007, width: 0.117, height: 0.024))
        ]
    }
}
