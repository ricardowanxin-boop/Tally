import XCTest

final class TallyUITests: XCTestCase {
    private let timeout: TimeInterval = 15
    private let recordInput = "奶茶 18"
    private let recordTitle = "奶茶"
    private let recordAmount = "18"
    private let incomeRecordInput = "工资 12000"
    private let incomeRecordTitle = "工资"
    private let editedCombinedInput = "奶茶加料 20"
    private let editedTitle = "奶茶加料"
    private let diningCategoryFilterId = "ledger-record-category-filter-11111111-1111-1111-1111-111111111111"
    private let commuteCategoryFilterId = "ledger-record-category-filter-22222222-2222-2222-2222-222222222222"
    private let medicalCategoryFilterId = "ledger-record-category-filter-66666666-6666-6666-6666-666666666666"
    private let homeMedicalCategoryId = "home-category-66666666-6666-6666-6666-666666666666"
    private let quickAddMedicalCategoryId = "quickadd-category-66666666-6666-6666-6666-666666666666"

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    func testQuickAddCreatesRecordAndShowsOnHome() throws {
        let app = launchApp()

        waitForHomeScreen(in: app)
        XCTAssertFalse(recordExists(titles: [recordTitle, editedTitle], amounts: [], in: app), "测试启动后不应残留奶茶相关记录。")

        openQuickAdd(in: app)
        replaceText(in: quickAddInput(in: app), with: recordInput)
        saveQuickAdd(in: app)

        waitForHomeScreen(in: app)
        XCTAssertTrue(
            waitForRecord(
                titles: [recordTitle],
                amounts: [],
                in: app
            ),
            "保存后首页没有看到新添加的奶茶记录。"
        )

        dismissMessageAlertIfNeeded(in: app)
        openAllRecords(in: app)
        XCTAssertTrue(
            waitForRecord(
                titles: [recordTitle],
                amounts: [],
                in: app
            ),
            "进入全部流水后没有看到新添加的奶茶记录。"
        )

        let searchField = waitForAny(
            [
                app.textFields["ledger-record-search-field"],
                app.searchFields["ledger-record-search-field"]
            ],
            description: "流水搜索框",
            timeout: timeout
        )
        replaceText(in: searchField, with: "不存在流水")
        _ = waitForAny(
            [
                app.otherElements["ledger-records-filter-empty-state"],
                app.staticTexts["没有匹配流水"]
            ],
            description: "流水搜索空状态",
            timeout: timeout
        )

        replaceText(in: searchField, with: recordTitle)
        XCTAssertTrue(
            waitForRecord(
                titles: [recordTitle],
                amounts: [],
                in: app
            ),
            "搜索奶茶后没有看到匹配流水。"
        )

        selectRecordKindFilter(in: app, title: "收入")
        _ = waitForAny(
            [
                app.otherElements["ledger-records-filter-empty-state"],
                app.staticTexts["没有匹配流水"]
            ],
            description: "收入筛选空状态",
            timeout: timeout
        )

        selectRecordKindFilter(in: app, title: "支出")
        XCTAssertTrue(
            waitForRecord(
                titles: [recordTitle],
                amounts: [],
                in: app
            ),
            "切回支出筛选后没有看到奶茶流水。"
        )

        let dayGroupToggle = firstLedgerDayGroupToggle(in: app, nearTitle: recordTitle)
        dayGroupToggle.tap()
        XCTAssertTrue(
            waitForAccessibilityValue(dayGroupToggle, containing: "已折叠", timeout: 5),
            "点击日期分组后未进入折叠状态，当前状态：\(String(describing: dayGroupToggle.value))。"
        )
        let collapsedRow = ledgerRecordRow(title: recordTitle, in: app)
        XCTAssertTrue(
            waitForLedgerRecordRowAbsence(title: recordTitle, in: app, timeout: 5),
            "折叠当天分组后仍然能看到奶茶流水。分组状态：\(String(describing: dayGroupToggle.value))，行状态：exists=\(collapsedRow.exists), hittable=\(collapsedRow.isHittable), frame=\(collapsedRow.frame)。"
        )

        dayGroupToggle.tap()
        XCTAssertTrue(
            waitForAccessibilityValue(dayGroupToggle, containing: "已展开", timeout: 5),
            "再次点击日期分组后未恢复展开状态，当前状态：\(String(describing: dayGroupToggle.value))。"
        )
        XCTAssertTrue(
            waitForLedgerRecordRow(title: recordTitle, in: app, timeout: 5),
            "展开当天分组后没有看到奶茶流水。"
        )

        selectCategoryFilter(in: app, identifier: commuteCategoryFilterId, title: "通勤")
        _ = waitForAny(
            [
                app.otherElements["ledger-records-filter-empty-state"],
                app.staticTexts["没有匹配流水"]
            ],
            description: "通勤分类筛选空状态",
            timeout: timeout
        )

        selectCategoryFilter(in: app, identifier: diningCategoryFilterId, title: "餐饮")
        XCTAssertTrue(
            waitForRecord(
                titles: [recordTitle],
                amounts: [],
                in: app
            ),
            "切到餐饮分类后没有看到奶茶流水。"
        )
    }

    func testQuickAddRefreshesStatsCurrentWeekExpense() throws {
        let app = launchApp()
        let syncRecordTitle = uniqueRecordTitle(prefix: "同步奶茶")
        let syncRecordAmount = "39"

        waitForHomeScreen(in: app)
        openQuickAdd(in: app)
        replaceText(in: quickAddInput(in: app), with: "\(syncRecordTitle) \(syncRecordAmount)")
        saveQuickAdd(in: app)

        waitForHomeScreen(in: app)
        dismissMessageAlertIfNeeded(in: app)
        selectRootTab(in: app, id: "stats", title: "统计")
        waitForStatsScreen(in: app)

        assertStatsCurrentWeekExpense(in: app, contains: syncRecordAmount)
    }

    private func assertStatsCurrentWeekExpense(in app: XCUIApplication, contains amount: String) {
        let weeklyExpenseAmount = waitForAny(
            [
                app.staticTexts["stats-primary-expense-amount"],
                app.descendants(matching: .any)["stats-primary-expense-amount"],
                app.staticTexts.matching(textContainsPredicate("¥\(amount)")).firstMatch,
                app.staticTexts.matching(textContainsPredicate(amount)).firstMatch
            ],
            description: "统计页本周支出金额",
            timeout: timeout
        )
        XCTAssertTrue(
            waitForElement(
                weeklyExpenseAmount,
                labelContaining: amount,
                timeout: timeout
            ),
            "统计页本周支出没有同步预期金额 \(amount)，当前显示：\(weeklyExpenseAmount.label)。"
        )
        XCTAssertFalse(
            weeklyExpenseAmount.label.contains("¥0"),
            "统计页本周支出仍显示 0，当前显示：\(weeklyExpenseAmount.label)。"
        )
    }

    private func assertStatsCurrentWeekExpenseIsZero(in app: XCUIApplication) {
        let weeklyExpenseAmount = waitForAny(
            [
                app.staticTexts["stats-primary-expense-amount"],
                app.descendants(matching: .any)["stats-primary-expense-amount"],
                app.staticTexts.matching(textContainsPredicate("¥0")).firstMatch
            ],
            description: "统计页本周支出 0 元",
            timeout: timeout
        )
        XCTAssertTrue(
            waitForElement(
                weeklyExpenseAmount,
                labelContaining: "¥0",
                timeout: timeout
            ),
            "删除记录后统计页本周支出没有归零，当前显示：\(weeklyExpenseAmount.label)。"
        )
    }

    func testQuickAddPersistsPreviousMonthDateToLedger() throws {
        let app = launchApp()
        let historicalRecordTitle = uniqueRecordTitle(prefix: "历史咖啡")
        let historicalRecordInput = "\(historicalRecordTitle) 23"
        let targetDate = previousMonthTargetDate()
        let currentMonthLabel = ledgerMonthLabel(for: Date())
        let previousMonthLabel = ledgerMonthLabel(for: targetDate)

        waitForHomeScreen(in: app)
        XCTAssertFalse(
            recordExists(titles: [historicalRecordTitle], amounts: [], in: app),
            "测试启动后不应残留本次历史咖啡记录：\(historicalRecordTitle)。"
        )

        openQuickAdd(in: app)
        replaceText(in: quickAddInput(in: app), with: historicalRecordInput)
        XCTAssertTrue(
            waitForInputValue(app.textFields["quickadd-amount-field"], containing: "23", timeout: timeout),
            "快速记账没有把历史咖啡输入解析为 23 元。"
        )
        XCTAssertTrue(
            waitForInputValue(app.textFields["quickadd-note-field"], containing: historicalRecordTitle, timeout: timeout),
            "快速记账没有把唯一标题解析到备注字段。"
        )
        setQuickAddDate(in: app, to: targetDate)
        saveQuickAdd(in: app)

        waitForHomeScreen(in: app)
        dismissMessageAlertIfNeeded(in: app)
        openAllRecords(in: app)
        assertLedgerMonthLabel(currentMonthLabel, in: app)
        XCTAssertTrue(
            ledgerRecordStaysAbsent(titles: [historicalRecordTitle], in: app, duration: 2),
            "上个月日期保存的记录不应出现在当前月流水中。"
        )

        tapButton(
            in: app,
            description: "全部流水上个月按钮",
            identifiers: ["records-previous-month-button"],
            labels: ["上个月"]
        )
        assertLedgerMonthLabel(previousMonthLabel, in: app)
        XCTAssertTrue(
            waitForLedgerRecord(titles: [historicalRecordTitle], in: app),
            "切到上个月后没有看到通过快速记账日期选择器保存的历史咖啡记录。"
        )

        tapButton(
            in: app,
            description: "全部流水下个月按钮",
            identifiers: ["records-next-month-button"],
            labels: ["下个月"]
        )
        assertLedgerMonthLabel(currentMonthLabel, in: app)
        XCTAssertTrue(
            ledgerRecordStaysAbsent(titles: [historicalRecordTitle], in: app, duration: 2),
            "切回当前月后仍然看到了上个月的历史咖啡记录，日期落库或月份过滤可能误判。"
        )
    }

    func testRecordCanBeEditedThenDeletedFromDetail() throws {
        let app = launchApp()

        waitForHomeScreen(in: app)
        createRecordIfNeeded(in: app)

        openRecordDetail(in: app, titles: [recordTitle])
        let editedExpectation = editRecordInDetail(in: app)
        tapButton(
            in: app,
            description: "记录详情保存按钮",
            identifiers: ["recorddetail-save-button"],
            labels: ["保存", "完成", "更新"]
        )

        waitForHomeScreen(in: app)
        dismissMessageAlertIfNeeded(in: app)
        XCTAssertTrue(
            waitForRecord(
                titles: editedExpectation.titles,
                amounts: editedExpectation.amounts,
                in: app
            ),
            "编辑保存后首页没有看到更新后的记录。"
        )

        openRecordDetail(in: app, titles: editedExpectation.titles)
        tapButton(
            in: app,
            description: "记录详情删除按钮",
            identifiers: ["recorddetail-delete-button"],
            labels: ["删除", "删除记录"]
        )
        confirmDeletionIfNeeded(in: app)

        waitForHomeScreen(in: app)
        XCTAssertTrue(
            waitForRecordAbsence(
                titles: [recordTitle, editedTitle],
                in: app
            ),
            "删除后首页仍然能看到奶茶相关记录，未完成回滚。"
        )
    }

    func testHomeRecordDetailEditRefreshesStatsCurrentWeekExpense() throws {
        let app = launchApp()

        waitForHomeScreen(in: app)
        createRecordIfNeeded(in: app)

        openRecordDetail(in: app, titles: [recordTitle])
        let editedAmount = editRecordAmountInDetail(in: app, byTyping: "20")
        tapButton(
            in: app,
            description: "记录详情保存按钮",
            identifiers: ["recorddetail-save-button"],
            labels: ["保存", "完成", "更新"]
        )

        waitForHomeScreen(in: app)
        XCTAssertTrue(
            waitForRecord(
                titles: [recordTitle],
                amounts: [],
                in: app
            ),
            "编辑金额保存后首页没有回到这笔记录。"
        )

        dismissMessageAlertIfNeeded(in: app)
        selectRootTab(in: app, id: "stats", title: "统计")
        waitForStatsScreen(in: app)

        assertStatsCurrentWeekExpense(in: app, contains: currencyDisplayText(forEditorAmount: editedAmount))
    }

    func testHomeRecordDetailDeleteRefreshesStatsCurrentWeekExpenseToZero() throws {
        let app = launchApp()

        waitForHomeScreen(in: app)
        createRecordIfNeeded(in: app)

        openRecordDetail(in: app, titles: [recordTitle])
        tapButton(
            in: app,
            description: "记录详情删除按钮",
            identifiers: ["recorddetail-delete-button"],
            labels: ["删除", "删除记录"]
        )
        confirmDeletionIfNeeded(in: app)

        waitForHomeScreen(in: app)
        XCTAssertTrue(
            waitForRecordAbsence(
                titles: [recordTitle],
                in: app
            ),
            "删除后首页仍然能看到奶茶记录。"
        )

        dismissMessageAlertIfNeeded(in: app)
        selectRootTab(in: app, id: "stats", title: "统计")
        waitForStatsScreen(in: app)

        assertStatsCurrentWeekExpenseIsZero(in: app)
    }

    func testLedgerRecordDetailEditRefreshesStatsCurrentWeekExpense() throws {
        let app = launchApp()

        waitForHomeScreen(in: app)
        createRecordIfNeeded(in: app)

        openAllRecords(in: app)
        openRecordDetail(in: app, titles: [recordTitle])
        let editedAmount = editRecordAmountInDetail(in: app, byTyping: "20")
        tapButton(
            in: app,
            description: "记录详情保存按钮",
            identifiers: ["recorddetail-save-button"],
            labels: ["保存", "完成", "更新"]
        )

        _ = waitForAny(
            [
                app.otherElements["ledger-records-screen"],
                app.scrollViews["ledger-records-screen"],
                app.otherElements["ledger-records-list"],
                app.staticTexts["全部流水"]
            ],
            description: "全部流水页",
            timeout: timeout
        )
        XCTAssertTrue(
            waitForRecord(
                titles: [recordTitle],
                amounts: [],
                in: app
            ),
            "全部流水详情编辑保存后没有回到这笔记录。"
        )

        tapButton(
            in: app,
            description: "全部流水返回按钮",
            identifiers: ["records-back-button"],
            labels: ["返回"]
        )
        waitForHomeScreen(in: app)
        dismissMessageAlertIfNeeded(in: app)
        selectRootTab(in: app, id: "stats", title: "统计")
        waitForStatsScreen(in: app)

        assertStatsCurrentWeekExpense(in: app, contains: currencyDisplayText(forEditorAmount: editedAmount))
    }

    func testLedgerRecordDetailDeleteRefreshesStatsCurrentWeekExpenseToZero() throws {
        let app = launchApp()

        waitForHomeScreen(in: app)
        createRecordIfNeeded(in: app)

        openAllRecords(in: app)
        openRecordDetail(in: app, titles: [recordTitle])
        tapButton(
            in: app,
            description: "记录详情删除按钮",
            identifiers: ["recorddetail-delete-button"],
            labels: ["删除", "删除记录"]
        )
        confirmDeletionIfNeeded(in: app)

        _ = waitForAny(
            [
                app.otherElements["ledger-records-screen"],
                app.scrollViews["ledger-records-screen"],
                app.otherElements["ledger-records-list"],
                app.staticTexts["全部流水"]
            ],
            description: "全部流水页",
            timeout: timeout
        )
        XCTAssertTrue(
            waitForRecordAbsence(
                titles: [recordTitle],
                in: app
            ),
            "全部流水详情删除后仍然能看到奶茶记录。"
        )

        tapButton(
            in: app,
            description: "全部流水返回按钮",
            identifiers: ["records-back-button"],
            labels: ["返回"]
        )
        waitForHomeScreen(in: app)
        dismissMessageAlertIfNeeded(in: app)
        selectRootTab(in: app, id: "stats", title: "统计")
        waitForStatsScreen(in: app)

        assertStatsCurrentWeekExpenseIsZero(in: app)
    }

    func testIncomeQuickAddFromBottomBarShowsAsIncomeOnHome() throws {
        let app = launchApp()

        waitForHomeScreen(in: app)
        XCTAssertFalse(
            recordExists(titles: [incomeRecordTitle], amounts: [], in: app),
            "测试启动后不应残留工资记录。"
        )

        selectRootTab(in: app, id: "stats", title: "统计")
        waitForStatsScreen(in: app)

        openQuickAdd(in: app)
        replaceText(in: quickAddInput(in: app), with: incomeRecordInput)
        saveQuickAdd(in: app)

        dismissMessageAlertIfNeeded(in: app)
        selectRootTab(in: app, id: "home", title: "首页")
        waitForHomeScreen(in: app)
        dismissMessageAlertIfNeeded(in: app)

        XCTAssertTrue(
            waitForRecord(
                titles: [incomeRecordTitle],
                amounts: [],
                in: app
            ),
            "收入快速记账保存后，首页没有看到工资记录。"
        )

        let incomeRow = recordRow(in: app, titles: [incomeRecordTitle])
        XCTAssertTrue(
            incomeRow.label.contains("+"),
            "工资记录应显示为收入正向金额，实际标签为：\(incomeRow.label)"
        )
    }

    func testProfileShowsInternalFeedbackContact() throws {
        let app = launchApp()

        waitForHomeScreen(in: app)
        selectRootTab(in: app, id: "profile", title: "我的")
        waitForProfileScreen(in: app)

        _ = waitForAny(
            [
                app.otherElements["profile-support-contact-row"],
                app.staticTexts["反馈方式"],
                app.staticTexts["内测阶段请通过 TestFlight 反馈"],
                app.staticTexts.matching(textContainsPredicate("TestFlight")).firstMatch
            ],
            description: "我的页内测反馈方式",
            timeout: timeout
        )

        XCTAssertFalse(
            app.staticTexts["hello@example.com"].exists,
            "我的页不应在提测包中展示模板支持邮箱。"
        )
    }

    func testVoiceQuickActionCreatesRecordInUITestMode() throws {
        let app = launchApp()

        waitForHomeScreen(in: app)
        tapButton(
            in: app,
            description: "首页语音记账入口",
            identifiers: ["home-action-open-voice-add"],
            labels: ["语音", "语音记账"]
        )

        let input = quickAddInput(in: app)
        XCTAssertTrue(
            waitForInputValue(input, containing: "午饭", timeout: timeout),
            "UI 测试模式下点击语音入口后，快速记账输入框没有填入模拟语音文本。当前值：\(String(describing: input.value))"
        )
        XCTAssertTrue(
            waitForInputValue(app.textFields["quickadd-amount-field"], containing: "28", timeout: timeout),
            "UI 测试模式下语音草稿没有填入金额 28。"
        )
        XCTAssertTrue(
            waitForInputValue(app.textFields["quickadd-note-field"], containing: "午饭", timeout: timeout),
            "UI 测试模式下语音草稿没有填入备注午饭。"
        )

        saveQuickAdd(in: app)
        waitForHomeScreen(in: app)
        XCTAssertTrue(
            waitForRecord(titles: ["午饭"], amounts: [], in: app),
            "语音记账保存后首页没有看到午饭记录。"
        )
    }

    func testReceiptQuickActionCreatesDraftAndRecordInUITestMode() throws {
        let app = launchApp()

        waitForHomeScreen(in: app)
        tapButton(
            in: app,
            description: "首页账单截图识别入口",
            identifiers: ["home-action-open-bill-receipt"],
            labels: ["账单", "账单识别"]
        )

        waitForReceiptBatchList(in: app)
        XCTAssertTrue(
            app.staticTexts.matching(textContainsPredicate("App Store")).firstMatch.exists,
            "UI 测试模式下账单截图批量识别没有展示 App Store 交易。"
        )
        XCTAssertTrue(
            app.staticTexts.matching(textContainsPredicate("绯色回响")).firstMatch.exists,
            "UI 测试模式下账单截图批量识别没有展示第一条交易。"
        )

        saveQuickAdd(in: app)
        waitForHomeScreen(in: app)
        XCTAssertTrue(
            waitForRecord(titles: ["App Store", "绯色回响"], amounts: [], in: app),
            "账单批量识别保存后首页没有看到任一识别出的交易记录。"
        )
    }

    func testLedgerRecordsSupportsYearSwitchingAndReturnToCurrentMonth() throws {
        let app = launchApp()

        waitForHomeScreen(in: app)
        openAllRecords(in: app)

        let monthFormatter = DateFormatter()
        monthFormatter.locale = .autoupdatingCurrent
        monthFormatter.setLocalizedDateFormatFromTemplate("yMMMM")

        let lastYearDate = Calendar.current.date(byAdding: .year, value: -1, to: Date()) ?? Date()
        let previousYearLabel = monthFormatter.string(from: lastYearDate)
        let currentMonthLabel = monthFormatter.string(from: Date())

        tapButton(
            in: app,
            description: "全部流水上一年按钮",
            identifiers: ["records-previous-year-button"],
            labels: ["上一年"]
        )
        _ = waitForAny(
            [
                app.staticTexts[previousYearLabel],
                app.staticTexts.matching(textContainsPredicate(previousYearLabel)).firstMatch
            ],
            description: "上一年月份标题",
            timeout: timeout
        )

        tapButton(
            in: app,
            description: "全部流水回到本月按钮",
            identifiers: ["records-current-month-button"],
            labels: ["回到本月"]
        )
        _ = waitForAny(
            [
                app.staticTexts[currentMonthLabel],
                app.staticTexts.matching(textContainsPredicate(currentMonthLabel)).firstMatch
            ],
            description: "当前月份标题",
            timeout: timeout
        )
    }

    func testHomeBottomContentRemainsReachableAboveBottomNavigation() throws {
        let app = launchApp()

        waitForHomeScreen(in: app)
        createRecordIfNeeded(in: app)

        let scrollView = waitForAny(
            [
                app.scrollViews["home-scroll-view"],
                app.scrollViews.firstMatch
            ],
            description: "首页滚动视图",
            timeout: timeout
        )
        scrollView.swipeUp()
        scrollView.swipeUp()

        let viewAll = waitForAny(
            [
                app.buttons["home-view-all-records-button"],
                app.buttons["查看全部"],
                app.buttons.matching(textContainsPredicate("查看全部")).firstMatch
            ],
            description: "首页底部查看全部按钮",
            timeout: timeout
        )
        XCTAssertTrue(viewAll.isHittable, "首页滑到底部后，最近记录区域入口仍被底部导航遮挡或不可点击。frame=\(viewAll.frame)")
    }

    func testQuickAddSecondaryControlsCanSwitchCategoryAndDismiss() throws {
        let app = launchApp()

        waitForHomeScreen(in: app)
        openQuickAdd(in: app)

        tapButton(
            in: app,
            description: "快速记账收入类型",
            identifiers: ["quickadd-kind-income-button"],
            labels: ["收入"]
        )
        replaceText(in: quickAddInput(in: app), with: incomeRecordInput)

        _ = waitForAny(
            [
                app.datePickers["quickadd-date-picker"],
                app.descendants(matching: .any).matching(textContainsPredicate("quickadd-date-picker")).firstMatch
            ],
            description: "快速记账日期选择器",
            timeout: timeout
        )

        tapButton(
            in: app,
            description: "快速记账餐饮分类",
            identifiers: ["quickadd-category-11111111-1111-1111-1111-111111111111"],
            labels: ["餐饮"]
        )
        app.swipeDown()
        app.swipeDown()
        tapButton(
            in: app,
            description: "快速记账关闭按钮",
            identifiers: ["quickadd-close-button"],
            labels: ["返回", "关闭"]
        )

        XCTAssertTrue(
            waitForElementAbsence(app.textFields["quickadd-input-field"], timeout: timeout),
            "关闭快速记账后仍停留在弹窗输入区。"
        )
        waitForHomeScreen(in: app)
    }

    func testLedgerRecordsNavigationRefreshSearchClearAndBackAreClickable() throws {
        let app = launchApp()

        waitForHomeScreen(in: app)
        createRecordIfNeeded(in: app)
        openAllRecords(in: app)

        let monthFormatter = DateFormatter()
        monthFormatter.locale = .autoupdatingCurrent
        monthFormatter.setLocalizedDateFormatFromTemplate("yMMMM")

        let previousMonth = Calendar.current.date(byAdding: .month, value: -1, to: Date()) ?? Date()
        let previousMonthLabel = monthFormatter.string(from: previousMonth)
        let currentMonthLabel = monthFormatter.string(from: Date())

        tapButton(
            in: app,
            description: "全部流水刷新按钮",
            identifiers: ["records-refresh-button"],
            labels: ["刷新"]
        )
        _ = waitForAny(
            [
                app.otherElements["ledger-records-screen"],
                app.scrollViews["ledger-records-screen"]
            ],
            description: "刷新后全部流水页仍可用",
            timeout: timeout
        )

        tapButton(
            in: app,
            description: "全部流水上个月按钮",
            identifiers: ["records-previous-month-button"],
            labels: ["上个月"]
        )
        _ = waitForAny(
            [
                app.staticTexts[previousMonthLabel],
                app.staticTexts.matching(textContainsPredicate(previousMonthLabel)).firstMatch
            ],
            description: "上个月月份标题",
            timeout: timeout
        )

        tapButton(
            in: app,
            description: "全部流水下个月按钮",
            identifiers: ["records-next-month-button"],
            labels: ["下个月"]
        )
        _ = waitForAny(
            [
                app.staticTexts[currentMonthLabel],
                app.staticTexts.matching(textContainsPredicate(currentMonthLabel)).firstMatch
            ],
            description: "当前月份标题",
            timeout: timeout
        )

        let searchField = waitForAny(
            [
                app.textFields["ledger-record-search-field"],
                app.searchFields["ledger-record-search-field"]
            ],
            description: "流水搜索框",
            timeout: timeout
        )
        replaceText(in: searchField, with: recordTitle)
        tapButton(
            in: app,
            description: "流水搜索清除按钮",
            identifiers: ["ledger-record-search-clear-button"],
            labels: ["清除搜索"]
        )
        XCTAssertTrue(
            waitForElementAbsence(app.buttons["ledger-record-search-clear-button"], timeout: 3),
            "清除搜索后清除按钮仍然存在。"
        )

        tapButton(
            in: app,
            description: "全部流水返回按钮",
            identifiers: ["records-back-button"],
            labels: ["返回"]
        )
        waitForHomeScreen(in: app)
    }

    func testStatsOverviewDatePickerAndProfileTogglesAreClickable() throws {
        let app = launchApp()

        waitForHomeScreen(in: app)
        selectRootTab(in: app, id: "stats", title: "统计")
        waitForStatsScreen(in: app)
        assertStatsFirstScreen(in: app)

        tapButton(
            in: app,
            description: "统计日期选择入口",
            identifiers: ["stats-range-picker-open-button"],
            labels: ["选择统计日期"]
        )
        assertStatsRangePickerSheet(in: app)
        tapButton(
            in: app,
            description: "统计日期选择应用按钮",
            identifiers: ["stats-range-picker-apply-button"],
            labels: ["应用"]
        )
        waitForStatsScreen(in: app)
        assertStatsFirstScreen(in: app)

        tapButton(
            in: app,
            description: "统计分类查看全部入口",
            identifiers: ["stats-view-all-categories-button"],
            labels: ["查看全部"],
            scrollIfNeeded: true
        )
        _ = waitForAny(
            [
                app.scrollViews["stats-all-categories-sheet"],
                app.otherElements["stats-all-categories-sheet"],
                app.staticTexts["分类明细"]
            ],
            description: "统计全部分类 sheet",
            timeout: timeout
        )
        tapButton(
            in: app,
            description: "统计全部分类完成按钮",
            identifiers: ["stats-all-categories-done-button"],
            labels: ["完成"]
        )
        waitForStatsScreen(in: app)

        selectRootTab(in: app, id: "profile", title: "我的")
        waitForProfileScreen(in: app)
        app.swipeUp()
        tapSwitch(in: app, identifier: "profile-haptics-toggle", description: "轻触感反馈开关")
    }

    func testStatsRangePickerSheetCanCancelAndReturnToStats() throws {
        let app = launchApp()

        waitForHomeScreen(in: app)
        selectRootTab(in: app, id: "stats", title: "统计")
        waitForStatsScreen(in: app)
        assertStatsFirstScreen(in: app)

        tapButton(
            in: app,
            description: "统计日期选择入口",
            identifiers: ["stats-range-picker-open-button"],
            labels: ["选择统计日期"]
        )
        assertStatsRangePickerSheet(in: app)
        tapButton(
            in: app,
            description: "统计日期选择取消按钮",
            identifiers: ["stats-range-picker-cancel-button"],
            labels: ["取消"]
        )

        XCTAssertTrue(
            waitForElementAbsence(app.buttons["stats-range-picker-cancel-button"], timeout: 5),
            "取消统计日期选择后，日期选择 sheet 仍然存在。"
        )
        waitForStatsScreen(in: app)
        assertStatsFirstScreen(in: app)
    }

    func testHomeHeaderAndQuickAddUtilityButtonsAreClickable() throws {
        let app = launchApp()

        waitForHomeScreen(in: app)
        tapButton(
            in: app,
            description: "首页查看统计快捷按钮",
            identifiers: ["home-header-chart.line.uptrend.xyaxis-button"],
            labels: ["查看统计"]
        )
        waitForStatsScreen(in: app)

        selectRootTab(in: app, id: "home", title: "首页")
        waitForHomeScreen(in: app)
        tapButton(
            in: app,
            description: "首页打开设置快捷按钮",
            identifiers: ["home-header-gearshape-button"],
            labels: ["打开设置"]
        )
        waitForProfileScreen(in: app)

        selectRootTab(in: app, id: "home", title: "首页")
        waitForHomeScreen(in: app)
        openQuickAdd(in: app)
        tapButton(
            in: app,
            description: "快速记账设置按钮",
            identifiers: ["quickadd-settings-button"],
            labels: ["设置"]
        )
        waitForProfileScreen(in: app)
    }

    func testQuickAddReceiptAndVoiceButtonsAreClickable() throws {
        let app = launchApp()

        waitForHomeScreen(in: app)
        openQuickAdd(in: app)

        tapButton(
            in: app,
            description: "快速记账语音按钮",
            identifiers: ["quickadd-voice-button"],
            labels: ["开始语音输入", "语音"]
        )
        XCTAssertTrue(
            waitForInputValue(quickAddInput(in: app), containing: "午饭", timeout: timeout),
            "快速记账弹窗内点击语音按钮后没有填入 UI 测试语音草稿。"
        )
        app.swipeDown()
        app.swipeDown()
        tapButton(
            in: app,
            description: "快速记账关闭按钮",
            identifiers: ["quickadd-close-button"],
            labels: ["返回", "关闭"]
        )
        waitForHomeScreen(in: app)

        openQuickAdd(in: app)
        tapButton(
            in: app,
            description: "快速记账拍照识别按钮",
            identifiers: ["quickadd-camera-receipt-button"],
            labels: ["拍照识别小票", "拍照"]
        )
        XCTAssertTrue(
            waitForInputValue(quickAddInput(in: app), containing: "鱼小馆", timeout: timeout),
            "快速记账弹窗内点击拍照识别后没有填入 UI 测试小票草稿。"
        )
        app.swipeDown()
        app.swipeDown()
        tapButton(
            in: app,
            description: "快速记账关闭按钮",
            identifiers: ["quickadd-close-button"],
            labels: ["返回", "关闭"]
        )
        waitForHomeScreen(in: app)

        openQuickAdd(in: app)
        tapButton(
            in: app,
            description: "快速记账账单截图识别按钮",
            identifiers: ["quickadd-receipt-photo-button", "quickadd-receipt-photo-picker"],
            labels: ["账单截图识别", "账单"]
        )
        waitForReceiptBatchList(in: app)

        app.swipeDown()
        app.swipeDown()
        tapButton(
            in: app,
            description: "快速记账关闭按钮",
            identifiers: ["quickadd-close-button"],
            labels: ["返回", "关闭"]
        )
        waitForHomeScreen(in: app)
    }

    func testProfileSettingsRowsReflectCurrentScope() throws {
        let app = launchApp()

        waitForHomeScreen(in: app)
        selectRootTab(in: app, id: "profile", title: "我的")
        waitForProfileScreen(in: app)

        XCTAssertTrue(app.buttons["profile-avatar-picker"].exists, "本地头像选择入口应该展示在我的页顶部。")
        tapSwitch(in: app, identifier: "profile-haptics-toggle", description: "轻触感反馈开关")

        tapButton(in: app, description: "金额单位切换行", identifiers: ["profile-display-currency-picker"], labels: ["金额单位"])
        _ = waitForAny(
            [
                app.otherElements["profile-currency-selection-sheet"],
                app.buttons["profile-currency-option-usd"],
                app.staticTexts["美元 USD"]
            ],
            description: "金额单位选择器",
            timeout: timeout
        )
        tapButton(in: app, description: "选择美元金额单位", identifiers: ["profile-currency-option-usd"], labels: ["美元 USD"])
        dismissMessageAlertIfNeeded(in: app)

        tapButton(in: app, description: "汇率参考切换行", identifiers: ["profile-exchange-summary"], labels: ["汇率参考"])
        _ = waitForAny(
            [
                app.otherElements["profile-currency-selection-sheet"],
                app.buttons["profile-currency-option-rub"],
                app.staticTexts["俄罗斯卢布 RUB"]
            ],
            description: "汇率参考选择器",
            timeout: timeout
        )
        tapButton(in: app, description: "选择俄罗斯卢布汇率参考", identifiers: ["profile-currency-option-rub"], labels: ["俄罗斯卢布 RUB"])
        dismissMessageAlertIfNeeded(in: app)

        XCTAssertFalse(app.buttons["profile-category-management-row"].exists, "设置页不应再展示分类管理入口。")
        XCTAssertFalse(app.buttons["profile-data-export-row"].exists, "设置页不应再展示数据导出入口。")
        XCTAssertFalse(app.staticTexts["项目名称"].exists, "设置页不应再展示项目名称。")
        XCTAssertFalse(app.staticTexts["版本信息"].exists, "设置页不应再展示版本信息。")
    }

    func testAdditionalStableClickableEdgesAreCovered() throws {
        let app = launchApp()

        waitForHomeScreen(in: app)
        let homeScroll = waitForAny(
            [
                app.scrollViews["home-scroll-view"],
                app.scrollViews.firstMatch
            ],
            description: "首页滚动视图",
            timeout: timeout
        )
        homeScroll.swipeUp()
        let homeCategoryScroll = waitForAny(
            [
                app.scrollViews["home-category-scroll"],
                app.otherElements["home-category-scroll"],
                app.scrollViews.firstMatch
            ],
            description: "首页常用分类横向滚动区",
            timeout: timeout
        )
        homeCategoryScroll.swipeLeft()
        tapButton(
            in: app,
            description: "首页常用分类末端按钮",
            identifiers: [homeMedicalCategoryId],
            labels: ["医疗"]
        )
        _ = quickAddInput(in: app)
        tapButton(
            in: app,
            description: "快速记账关闭按钮",
            identifiers: ["quickadd-close-button"],
            labels: ["返回", "关闭"]
        )
        waitForHomeScreen(in: app)

        openQuickAdd(in: app)
        app.swipeUp()
        let quickAddCategoryScroll = waitForAny(
            [
                app.scrollViews["quickadd-category-scroll"],
                app.otherElements["quickadd-category-scroll"],
                app.scrollViews.firstMatch
            ],
            description: "快速记账分类横向滚动区",
            timeout: timeout
        )
        quickAddCategoryScroll.swipeLeft()
        tapButton(
            in: app,
            description: "快速记账末端分类按钮",
            identifiers: [quickAddMedicalCategoryId],
            labels: ["医疗"]
        )
        app.swipeDown()
        app.swipeDown()
        tapButton(
            in: app,
            description: "快速记账关闭按钮",
            identifiers: ["quickadd-close-button"],
            labels: ["返回", "关闭"]
        )
        waitForHomeScreen(in: app)

        createRecordIfNeeded(in: app)
        openAllRecords(in: app)
        tapButton(
            in: app,
            description: "全部流水上一年按钮",
            identifiers: ["records-previous-year-button"],
            labels: ["上一年"]
        )
        tapButton(
            in: app,
            description: "全部流水下一年按钮",
            identifiers: ["records-next-year-button"],
            labels: ["下一年"]
        )
        let ledgerCategoryScroll = waitForAny(
            [
                app.scrollViews["ledger-record-category-filter"],
                app.otherElements["ledger-record-category-filter"],
                app.scrollViews.firstMatch
            ],
            description: "全部流水分类横向滚动区",
            timeout: timeout
        )
        ledgerCategoryScroll.swipeLeft()
        selectCategoryFilter(in: app, identifier: medicalCategoryFilterId, title: "医疗")
        _ = waitForAny(
            [
                app.otherElements["ledger-records-filter-empty-state"],
                app.staticTexts["没有匹配流水"]
            ],
            description: "医疗分类筛选空状态",
            timeout: timeout
        )
        tapButton(
            in: app,
            description: "全部流水空筛选重置按钮",
            identifiers: ["ledger-record-filter-reset-button"],
            labels: ["重置筛选"]
        )
        _ = waitForAny(
            [
                app.buttons[diningCategoryFilterId],
                app.buttons["ledger-record-category-filter-all"],
                app.otherElements["ledger-records-list"]
            ],
            description: "重置筛选后流水页恢复",
            timeout: timeout
        )
    }

    private func launchApp() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments.append("-ui-testing")
        app.launch()
        return app
    }

    private func waitForHomeScreen(
        in app: XCUIApplication,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        _ = waitForAny(
            [
                app.staticTexts["home-month-total-card"],
                app.otherElements["home-month-total-card"],
                app.staticTexts["本月总支出"],
                app.staticTexts["早上好，来看看今天花了多少"],
                app.staticTexts["下午好，把支出记清楚一点"],
                app.staticTexts["晚上好，顺手把今天补一下"],
                app.staticTexts["home-recent-records-list"],
                app.otherElements["home-recent-records-list"],
                app.buttons["home-add-record-button"],
                app.buttons["root-tab-home"],
                app.buttons["首页"],
                app.buttons["root-quickadd-button"],
                app.otherElements["dashboard-hero-card"],
                app.tabBars.buttons["首页"],
                app.tabBars.buttons["概览"]
            ],
            description: "首页锚点",
            timeout: timeout,
            file: file,
            line: line
        )
    }

    private func createRecordIfNeeded(in app: XCUIApplication) {
        if recordExists(titles: [recordTitle], amounts: [recordAmount], in: app) {
            return
        }

        openQuickAdd(in: app)
        replaceText(in: quickAddInput(in: app), with: recordInput)
        saveQuickAdd(in: app)
        waitForHomeScreen(in: app)
        XCTAssertTrue(
            waitForRecord(titles: [recordTitle], amounts: [], in: app),
            "编辑删除用例预置记录失败，首页没有出现奶茶记录。"
        )
    }

    private func uniqueRecordTitle(prefix: String) -> String {
        let letters = UUID().uuidString.compactMap { character in
            character.isLetter ? character : nil
        }
        return "\(prefix)\(String(letters.prefix(6)))"
    }

    private func previousMonthTargetDate(day: Int = 23) -> Date {
        let calendar = uiTestCalendar()
        let now = Date()
        let previousMonth = calendar.date(byAdding: .month, value: -1, to: now) ?? now
        let availableDays = calendar.range(of: .day, in: .month, for: previousMonth)?.count ?? day
        var components = calendar.dateComponents([.year, .month], from: previousMonth)
        components.day = min(day, availableDays)
        components.hour = 12
        components.minute = 0
        components.second = 0
        return calendar.date(from: components) ?? previousMonth
    }

    private func uiTestCalendar() -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .autoupdatingCurrent
        return calendar
    }

    private func ledgerMonthLabel(for date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = .autoupdatingCurrent
        formatter.setLocalizedDateFormatFromTemplate("yMMMM")
        return formatter.string(from: date)
    }

    private func compactDateButtonLabel(for date: Date) -> String {
        let components = uiTestCalendar().dateComponents([.year, .month, .day], from: date)
        return "\(components.year ?? 0)年\(components.month ?? 0)月\(components.day ?? 0)日"
    }

    private func compactDatePickerDayFragment(for date: Date) -> String {
        let components = uiTestCalendar().dateComponents([.month, .day], from: date)
        return "\(components.month ?? 0)月\(components.day ?? 0)日"
    }

    private func assertLedgerMonthLabel(
        _ monthLabel: String,
        in app: XCUIApplication,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        _ = waitForAny(
            [
                app.staticTexts[monthLabel],
                app.staticTexts.matching(textContainsPredicate(monthLabel)).firstMatch
            ],
            description: "\(monthLabel)月份标题",
            timeout: timeout,
            file: file,
            line: line
        )
    }

    private func setQuickAddDate(
        in app: XCUIApplication,
        to targetDate: Date,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        dismissKeyboardIfNeeded(in: app)
        verticalScrollTarget(in: app).swipeUp()
        RunLoop.current.run(until: Date().addingTimeInterval(0.35))

        let targetDateLabel = compactDateButtonLabel(for: targetDate)
        let targetDayFragment = compactDatePickerDayFragment(for: targetDate)
        let currentMonthAnchor = dateBySetting(day: 15, on: Date())
        let currentMonthAnchorFragment = compactDatePickerDayFragment(for: currentMonthAnchor)

        _ = waitForAny(
            [
                app.datePickers["quickadd-date-picker"],
                app.descendants(matching: .datePicker)["quickadd-date-picker"],
                app.descendants(matching: .any)["quickadd-date-picker"],
                quickAddCompactDateButton(in: app)
            ],
            description: "快速记账日期选择器",
            timeout: timeout,
            file: file,
            line: line
        )

        let dateButton = quickAddCompactDateButton(in: app)
        waitUntilEnabled(dateButton, description: "快速记账日期按钮", file: file, line: line)
        if dateButton.exists && !dateButton.isHittable {
            let scrollTarget = verticalScrollTarget(in: app)
            for _ in 0..<4 where dateButton.exists && !dateButton.isHittable {
                scrollTarget.swipeUp()
                RunLoop.current.run(until: Date().addingTimeInterval(0.25))
            }
        }

        if dateButton.exists && dateButton.isHittable {
            dateButton.tap()
        } else if dateButton.exists {
            dateButton.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        } else {
            XCTFail("未找到快速记账日期按钮。", file: file, line: line)
        }

        _ = waitForAny(
            [
                app.buttons.matching(textContainsPredicate("年")).firstMatch,
                app.buttons.matching(textContainsPredicate("月")).firstMatch
            ],
            description: "快速记账系统日历弹窗",
            timeout: timeout,
            file: file,
            line: line
        )

        if !app.buttons.matching(textContainsPredicate(targetDayFragment)).firstMatch.exists {
            let currentMonthDay = waitForAny(
                [
                    app.buttons.matching(textContainsPredicate(currentMonthAnchorFragment)).firstMatch
                ],
                description: "快速记账当前月份日历锚点 \(currentMonthAnchorFragment)",
                timeout: timeout,
                file: file,
                line: line
            )
            waitUntilHittable(currentMonthDay, description: "快速记账当前月份日历锚点", file: file, line: line)
            let normalizedY = min(max(currentMonthDay.frame.midY / app.frame.height, 0.1), 0.9)
            let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.25, dy: normalizedY))
            let end = app.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: normalizedY))
            start.press(forDuration: 0.15, thenDragTo: end)
            RunLoop.current.run(until: Date().addingTimeInterval(0.8))
        }

        let dayButton = waitForAny(
            [
                app.buttons.matching(textContainsPredicate(targetDayFragment)).firstMatch
            ],
            description: "快速记账目标日期 \(targetDayFragment)",
            timeout: timeout,
            file: file,
            line: line
        )
        waitUntilHittable(dayButton, description: "快速记账目标日期", file: file, line: line)
        dayButton.tap()
        dismissQuickAddCalendarPopoverIfNeeded(in: app)

        _ = waitForAny(
            [
                app.buttons[targetDateLabel],
                app.buttons.matching(textContainsPredicate(targetDateLabel)).firstMatch
            ],
            description: "快速记账已选日期 \(targetDateLabel)",
            timeout: timeout,
            file: file,
            line: line
        )
    }

    private func quickAddCompactDateButton(in app: XCUIApplication) -> XCUIElement {
        app.buttons.matching(
            NSPredicate(format: "label MATCHES %@", "\\d{4}年\\d{1,2}月\\d{1,2}日")
        ).firstMatch
    }

    private func dateBySetting(day: Int, on date: Date) -> Date {
        let calendar = uiTestCalendar()
        let availableDays = calendar.range(of: .day, in: .month, for: date)?.count ?? day
        var components = calendar.dateComponents([.year, .month], from: date)
        components.day = min(day, availableDays)
        components.hour = 12
        components.minute = 0
        components.second = 0
        return calendar.date(from: components) ?? date
    }

    private func dismissKeyboardIfNeeded(in app: XCUIApplication) {
        guard app.keyboards.firstMatch.exists else { return }

        if app.keyboards.buttons["完成"].exists {
            app.keyboards.buttons["完成"].tap()
        } else if app.keyboards.buttons["Done"].exists {
            app.keyboards.buttons["Done"].tap()
        } else {
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.12)).tap()
        }
        RunLoop.current.run(until: Date().addingTimeInterval(0.35))
    }

    private func dismissQuickAddCalendarPopoverIfNeeded(in app: XCUIApplication) {
        let dismissButton = firstExistingElement(
            [
                app.buttons["PopoverDismissRegion"],
                app.buttons["关闭弹出式窗口"],
                app.buttons.matching(textContainsPredicate("关闭弹出式窗口")).firstMatch
            ]
        )

        guard let dismissButton else { return }

        if dismissButton.isHittable {
            dismissButton.tap()
        } else {
            dismissButton.coordinate(withNormalizedOffset: CGVector(dx: 0.1, dy: 0.1)).tap()
        }
        RunLoop.current.run(until: Date().addingTimeInterval(0.35))
    }

    private func openQuickAdd(in app: XCUIApplication) {
        tapButton(
            in: app,
            description: "首页快速记账入口",
            identifiers: ["root-quickadd-button", "home-add-record-button"],
            labels: ["快速记账", "记一笔", "新增记录", "添加记录", "新增", "添加"]
        )
        _ = quickAddInput(in: app)
    }

    private func quickAddInput(in app: XCUIApplication) -> XCUIElement {
        waitForAny(
            [
                app.textFields["quickadd-input-field"],
                app.textViews["quickadd-input-field"],
                app.searchFields["quickadd-input-field"],
                app.textFields.matching(textContainsPredicate("记一笔")).firstMatch,
                app.textFields.matching(textContainsPredicate("快速记账")).firstMatch,
                app.textViews.matching(textContainsPredicate("记一笔")).firstMatch,
                app.textFields.matching(textContainsPredicate("输入")).firstMatch,
                app.textFields.firstMatch,
                app.textViews.firstMatch
            ],
            description: "快速记账输入框",
            timeout: timeout
        )
    }

    private func saveQuickAdd(in app: XCUIApplication) {
        let saveButton = waitForAny(
            [
                app.buttons["quickadd-save-button"],
                app.navigationBars.buttons["quickadd-save-button"],
                app.buttons["保存这笔"],
                app.buttons["保存"],
                app.buttons["完成"]
            ],
            description: "快速记账保存按钮",
            timeout: timeout
        )

        waitUntilEnabled(saveButton, description: "快速记账保存按钮")
        waitUntilHittable(saveButton, description: "快速记账保存按钮")
        saveButton.tap()
    }

    private func waitForReceiptBatchList(in app: XCUIApplication) {
        _ = waitForAny(
            [
                app.otherElements["quickadd-receipt-batch-card"],
                app.otherElements["quickadd-receipt-batch-list"],
                app.staticTexts.matching(textContainsPredicate("识别到")).firstMatch,
                app.staticTexts.matching(textContainsPredicate("批量保存")).firstMatch
            ],
            description: "账单批量确认列表",
            timeout: timeout
        )
    }

    private func selectRootTab(in app: XCUIApplication, id: String, title: String) {
        tapButton(
            in: app,
            description: "\(title)标签",
            identifiers: ["root-tab-\(id)"],
            labels: [title]
        )
    }

    private func waitForStatsScreen(
        in app: XCUIApplication,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        _ = waitForAny(
            [
                app.staticTexts["统计"],
                app.navigationBars["统计"],
                app.staticTexts["Stats"],
                app.navigationBars["Stats"],
                app.buttons["stats-range-picker-open-button"],
                app.otherElements["stats-primary-card"],
                app.staticTexts["本周支出"],
                app.staticTexts["分类明细"],
                app.otherElements["stats-category-breakdown-section"],
                app.staticTexts["本月统计"],
                app.staticTexts["本月净额"],
                app.staticTexts["Net this month"],
                app.staticTexts["分类占比"],
                app.staticTexts["Category split"],
                app.staticTexts["最近 7 天趋势"],
                app.staticTexts["Last 7 days"],
                app.staticTexts["本月概览"],
                app.staticTexts["Monthly overview"],
                app.otherElements["stats-weekly-chart"],
                app.staticTexts["本月分类占比"]
            ],
            description: "统计页锚点",
            timeout: timeout,
            file: file,
            line: line
        )
    }

    private func assertStatsFirstScreen(
        in app: XCUIApplication,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        _ = waitForAny(
            [
                app.staticTexts["统计"],
                app.navigationBars["统计"]
            ],
            description: "统计页标题",
            timeout: timeout,
            file: file,
            line: line
        )

        let rangePickerButton = waitForAny(
            [
                app.buttons["stats-range-picker-open-button"],
                app.buttons.matching(textContainsPredicate("选择统计日期")).firstMatch,
                app.buttons.matching(textContainsPredicate("本周")).firstMatch
            ],
            description: "统计页本周日期入口",
            timeout: timeout,
            file: file,
            line: line
        )
        let rangePickerText = "\(rangePickerButton.label) \(String(describing: rangePickerButton.value))"
        XCTAssertTrue(
            rangePickerText.contains("本周"),
            "统计页首屏日期入口应显示本周，实际为：\(rangePickerText)。",
            file: file,
            line: line
        )

        _ = waitForAny(
            [
                app.staticTexts["本周支出"],
                app.staticTexts.matching(textContainsPredicate("本周支出")).firstMatch
            ],
            description: "统计页本周支出模块",
            timeout: timeout,
            file: file,
            line: line
        )

        _ = waitForAny(
            [
                app.staticTexts["分类明细"],
                app.staticTexts.matching(textContainsPredicate("分类明细")).firstMatch,
                app.otherElements["stats-category-breakdown-section"]
            ],
            description: "统计页分类明细模块",
            timeout: timeout,
            file: file,
            line: line
        )

        for (identifier, label) in [
            ("root-tab-home", "首页"),
            ("root-quickadd-button", "快速记账"),
            ("root-tab-stats", "统计"),
            ("root-tab-profile", "我的")
        ] {
            _ = waitForAny(
                [
                    app.buttons[identifier],
                    app.otherElements[identifier],
                    app.buttons[label],
                    app.otherElements[label],
                    app.descendants(matching: .button).matching(textContainsPredicate(label)).firstMatch,
                    app.descendants(matching: .any)[identifier],
                    app.descendants(matching: .any).matching(textContainsPredicate(label)).firstMatch
                ],
                description: "底部 \(label) tab",
                timeout: timeout,
                file: file,
                line: line
            )
        }

        for removedIdentifier in [
            "stats-scope-week-button",
            "stats-scope-month-button",
            "stats-scope-year-button",
            "stats-previous-range-button",
            "stats-current-range-button",
            "stats-next-range-button"
        ] {
            XCTAssertFalse(
                app.descendants(matching: .any)[removedIdentifier].exists,
                "新统计页首屏不应继续展示旧控件：\(removedIdentifier)。",
                file: file,
                line: line
            )
        }
    }

    private func assertStatsRangePickerSheet(
        in app: XCUIApplication,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        _ = waitForAny(
            [
                app.scrollViews["stats-range-picker-sheet"],
                app.otherElements["stats-range-picker-sheet"],
                app.descendants(matching: .any)["stats-range-picker-sheet"]
            ],
            description: "统计日期选择 sheet",
            timeout: timeout,
            file: file,
            line: line
        )

        _ = waitForAny(
            [
                app.staticTexts["选择统计日期"],
                app.staticTexts.matching(textContainsPredicate("选择统计日期")).firstMatch
            ],
            description: "统计日期选择标题",
            timeout: timeout,
            file: file,
            line: line
        )

        _ = waitForAny(
            [
                app.datePickers["stats-range-date-picker"],
                app.descendants(matching: .datePicker)["stats-range-date-picker"],
                app.descendants(matching: .any)["stats-range-date-picker"]
            ],
            description: "统计日期 DatePicker",
            timeout: timeout,
            file: file,
            line: line
        )

        _ = waitForAny(
            [
                app.buttons["stats-range-picker-current-button"],
                app.buttons.matching(textContainsPredicate("本周")).firstMatch
            ],
            description: "统计日期回到本周按钮",
            timeout: timeout,
            file: file,
            line: line
        )

        _ = waitForAny(
            [
                app.buttons["stats-range-picker-cancel-button"],
                app.buttons["取消"]
            ],
            description: "统计日期取消按钮",
            timeout: timeout,
            file: file,
            line: line
        )

        _ = waitForAny(
            [
                app.buttons["stats-range-picker-apply-button"],
                app.buttons["应用"]
            ],
            description: "统计日期应用按钮",
            timeout: timeout,
            file: file,
            line: line
        )
    }

    private func waitForProfileScreen(
        in app: XCUIApplication,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        _ = waitForAny(
            [
                app.otherElements["profile-support-contact-row"],
                app.staticTexts["反馈方式"],
                app.staticTexts["关于 Tally"],
                app.buttons["root-tab-profile"],
                app.buttons["我的"]
            ],
            description: "我的页锚点",
            timeout: timeout,
            file: file,
            line: line
        )
    }

    private func openAllRecords(in app: XCUIApplication) {
        dismissMessageAlertIfNeeded(in: app)
        tapButton(
            in: app,
            description: "全部流水入口",
            identifiers: ["home-view-all-records-button"],
            labels: ["查看全部", "全部流水"]
        )
        dismissMessageAlertIfNeeded(in: app)

        _ = waitForAny(
            [
                app.otherElements["ledger-records-screen"],
                app.scrollViews["ledger-records-screen"],
                app.otherElements["ledger-records-list"],
                app.staticTexts["全部流水"],
                app.staticTexts["本月流水"]
            ],
            description: "全部流水页",
            timeout: timeout
        )
    }

    private func selectRecordKindFilter(in app: XCUIApplication, title: String) {
        let segment = waitForAny(
            [
                app.segmentedControls["ledger-record-kind-filter"].buttons[title],
                app.buttons[title],
                app.descendants(matching: .button).matching(textContainsPredicate(title)).firstMatch
            ],
            description: "\(title)流水筛选",
            timeout: timeout
        )

        waitUntilEnabled(segment, description: "\(title)流水筛选")
        waitUntilHittable(segment, description: "\(title)流水筛选")
        segment.tap()
    }

    private func selectCategoryFilter(in app: XCUIApplication, identifier: String, title: String) {
        let filter = waitForAny(
            [
                app.buttons[identifier],
                app.descendants(matching: .button).matching(textContainsPredicate(title)).firstMatch
            ],
            description: "\(title)分类筛选",
            timeout: timeout
        )

        waitUntilEnabled(filter, description: "\(title)分类筛选")
        if filter.exists && !filter.isHittable {
            let horizontalScroll = firstExistingElement(
                [
                    app.scrollViews["ledger-record-category-filter"],
                    app.otherElements["ledger-record-category-filter"],
                    app.scrollViews.firstMatch
                ]
            )

            if let horizontalScroll {
                for _ in 0..<4 where filter.exists && !filter.isHittable {
                    horizontalScroll.swipeLeft()
                    RunLoop.current.run(until: Date().addingTimeInterval(0.25))
                }
            }
        }
        waitUntilHittable(filter, description: "\(title)分类筛选")
        filter.tap()
    }

    private func firstLedgerDayGroupToggle(in app: XCUIApplication, nearTitle title: String) -> XCUIElement {
        let predicate = NSPredicate(format: "identifier BEGINSWITH %@", "ledger-record-group-toggle-")

        let groupToggle = waitForAny(
            [
                app.buttons.matching(predicate).firstMatch,
                app.otherElements.matching(predicate).firstMatch,
                app.descendants(matching: .any).matching(predicate).firstMatch
            ],
            description: "\(title)所在日期分组开关",
            timeout: timeout
        )

        waitUntilEnabled(groupToggle, description: "流水日期分组开关")
        waitUntilHittable(groupToggle, description: "流水日期分组开关")
        return groupToggle
    }

    private func openRecordDetail(in app: XCUIApplication, titles: [String]) {
        XCTAssertTrue(
            waitForRecord(titles: titles, amounts: [], in: app),
            "首页最近记录区没有找到要进入详情的记录。"
        )

        let scope = recentRecordsScope(in: app)
        let candidates =
            [
                scope.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "record-row-")).firstMatch,
                app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "record-row-")).firstMatch
            ] + titles.flatMap { title in
                [
                    scope.buttons.matching(textContainsPredicate(title)).firstMatch,
                    scope.cells.matching(textContainsPredicate(title)).firstMatch,
                    scope.otherElements.matching(textContainsPredicate(title)).firstMatch,
                    scope.staticTexts[title],
                    app.buttons.matching(textContainsPredicate(title)).firstMatch,
                    app.cells.matching(textContainsPredicate(title)).firstMatch,
                    app.otherElements.matching(textContainsPredicate(title)).firstMatch,
                    app.staticTexts[title]
                ]
            } + [
                app.buttons["home-open-first-record-button"]
            ]
        let detailAnchors = [
            app.buttons["recorddetail-save-button"],
            app.buttons["recorddetail-delete-button"],
            app.navigationBars.buttons["保存"],
            app.navigationBars.buttons["Save"],
            app.buttons.matching(textContainsPredicate("删除")).firstMatch,
            app.buttons.matching(textContainsPredicate("Delete")).firstMatch,
            app.staticTexts["记录详情"],
            app.staticTexts["Record details"],
            app.staticTexts["这条记录"],
            app.staticTexts["This record"]
        ]

        let deadline = Date().addingTimeInterval(timeout)
        var hasScrolled = false

        while Date() < deadline {
            if let recordElement = firstHittableElement(candidates) ?? firstExistingElement(candidates),
               recordElement.exists {
                if recordElement.isHittable {
                    recordElement.tap()
                } else {
                    recordElement.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
                }

                RunLoop.current.run(until: Date().addingTimeInterval(0.5))
                if firstExistingElement(detailAnchors) != nil {
                    return
                }
            }

            if !hasScrolled, let scrollView = firstExistingElement([app.scrollViews.firstMatch]), scrollView.exists {
                scrollView.swipeUp()
                hasScrolled = true
            }

            RunLoop.current.run(until: Date().addingTimeInterval(0.2))
        }

        XCTFail("未打开记录详情页。")
    }

    private func recordRow(in app: XCUIApplication, titles: [String]) -> XCUIElement {
        let scope = recentRecordsScope(in: app)
        return waitForAny(
            titles.flatMap { title in
                [
                    scope.buttons.matching(textContainsPredicate(title)).firstMatch,
                    app.buttons.matching(textContainsPredicate(title)).firstMatch,
                    scope.otherElements.matching(textContainsPredicate(title)).firstMatch,
                    app.otherElements.matching(textContainsPredicate(title)).firstMatch
                ]
            },
            description: "记录列表项",
            timeout: timeout
        )
    }

    private func editRecordInDetail(in app: XCUIApplication) -> RecordExpectation {
        let combinedCandidates = [
            app.textFields["quickadd-input-field"],
            app.textViews["quickadd-input-field"]
        ]
        if let combinedField = firstHittableElement(combinedCandidates) {
            replaceText(in: combinedField, with: editedCombinedInput)
            return RecordExpectation(titles: [editedTitle, recordTitle], amounts: [currencyDisplayText(forEditorAmount: "20")])
        }

        var titles = [recordTitle]
        var amounts = [recordAmount]

        if let amountField = firstExistingElement(
            [
                app.textFields["recorddetail-amount-field"],
                app.secureTextFields["recorddetail-amount-field"],
                app.textFields.matching(textContainsPredicate("金额")).firstMatch,
                app.textFields.matching(textContainsPredicate("Amount")).firstMatch,
                app.secureTextFields.matching(textContainsPredicate("金额")).firstMatch,
                app.secureTextFields.matching(textContainsPredicate("Amount")).firstMatch,
                app.textFields.matching(textContainsPredicate(recordAmount)).firstMatch
            ]
        ) {
            scrollIntoView(amountField, in: app)
            replaceTrailingAlignedText(in: amountField, with: "20", app: app)
            dismissKeyboardIfNeeded(in: app)
            amounts = [currencyDisplayText(forEditorAmount: "20")]
        }

        if let noteField = firstExistingElement(
            [
                app.textFields["recorddetail-note-field"],
                app.textViews["recorddetail-note-field"],
                app.textFields.matching(textContainsPredicate("备注")).firstMatch,
                app.textViews.matching(textContainsPredicate("备注")).firstMatch,
                app.textFields.matching(textContainsPredicate("说明")).firstMatch,
                app.textViews.matching(textContainsPredicate("说明")).firstMatch
            ]
        ) {
            scrollIntoView(noteField, in: app)
            if noteField.isHittable {
                replaceText(in: noteField, with: editedTitle)
                titles = [editedTitle, recordTitle]
            }
        }

        if titles == [recordTitle], amounts == [recordAmount] {
            let fallbackField = waitForAny(
                [
                    app.textFields.firstMatch,
                    app.textViews.firstMatch
                ],
                description: "详情可编辑输入框",
                timeout: timeout
            )
            waitUntilHittable(fallbackField, description: "详情可编辑输入框")
            replaceText(in: fallbackField, with: editedCombinedInput)
            return RecordExpectation(titles: [editedTitle, recordTitle], amounts: [currencyDisplayText(forEditorAmount: "20")])
        }

        return RecordExpectation(titles: titles, amounts: amounts)
    }

    private func editRecordAmountInDetail(in app: XCUIApplication, byTyping amount: String) -> String {
        let amountField = waitForAny(
            [
                app.textFields["recorddetail-amount-field"],
                app.secureTextFields["recorddetail-amount-field"],
                app.textFields.matching(textContainsPredicate("金额")).firstMatch,
                app.textFields.matching(textContainsPredicate("Amount")).firstMatch,
                app.secureTextFields.matching(textContainsPredicate("金额")).firstMatch,
                app.secureTextFields.matching(textContainsPredicate("Amount")).firstMatch,
                app.textFields.matching(textContainsPredicate(recordAmount)).firstMatch
            ],
            description: "详情金额输入框",
            timeout: timeout
        )
        scrollIntoView(amountField, in: app)
        waitUntilHittable(amountField, description: "详情金额输入框")
        let originalValue = normalizedInputValue(for: amountField)
        replaceTrailingAlignedText(in: amountField, with: amount, app: app)

        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            let editedValue = normalizedInputValue(for: amountField)
            if editedValue != originalValue, editedValue.contains(amount) {
                return editedValue
            }

            RunLoop.current.run(until: Date().addingTimeInterval(0.2))
        }

        let currentValue = normalizedInputValue(for: amountField)
        XCTFail("详情金额输入框没有发生预期编辑，原值：\(originalValue)，当前值：\(currentValue)。")
        return currentValue
    }

    private func scrollIntoView(_ element: XCUIElement, in app: XCUIApplication) {
        let scrollTarget = verticalScrollTarget(in: app)
        for _ in 0..<6 where element.exists && !element.isHittable {
            if element.frame.minY < scrollTarget.frame.minY + 24 {
                scrollTarget.swipeDown()
            } else {
                scrollTarget.swipeUp()
            }
            RunLoop.current.run(until: Date().addingTimeInterval(0.25))
        }
    }

    private func tapButton(
        in app: XCUIApplication,
        description: String,
        identifiers: [String],
        labels: [String],
        scrollIfNeeded: Bool = false,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        let candidatesByIdentifier = identifiers.flatMap { identifier in
            [
                app.buttons[identifier],
                app.navigationBars.buttons[identifier],
                app.otherElements[identifier]
            ]
        }

        let candidatesByLabel = labels.flatMap { label in
            [
                app.buttons[label],
                app.navigationBars.buttons[label],
                app.descendants(matching: .button).matching(textContainsPredicate(label)).firstMatch
            ]
        }

        let candidates = candidatesByIdentifier + candidatesByLabel
        let button = scrollIfNeeded
            ? waitForAnyByScrolling(candidates, in: app, description: description, timeout: timeout, file: file, line: line)
            : waitForAny(candidates, description: description, timeout: timeout, file: file, line: line)

        waitUntilEnabled(button, description: description, file: file, line: line)
        if button.exists && !button.isHittable && !app.alerts.firstMatch.exists {
            let scrollTarget = verticalScrollTarget(in: app)
            for _ in 0..<5 where button.exists && !button.isHittable {
                scrollTarget.swipeUp()
                RunLoop.current.run(until: Date().addingTimeInterval(0.25))
            }
        }

        if button.exists && button.isHittable {
            button.tap()
        } else if button.exists {
            button.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        } else {
            XCTFail("未找到\(description)。", file: file, line: line)
        }
    }

    private func waitForAnyByScrolling(
        _ candidates: [XCUIElement],
        in app: XCUIApplication,
        description: String,
        timeout: TimeInterval,
        file: StaticString = #filePath,
        line: UInt = #line
    ) -> XCUIElement {
        precondition(!candidates.isEmpty, "候选元素不能为空。")
        let deadline = Date().addingTimeInterval(timeout)

        while Date() < deadline {
            if let element = firstHittableElement(candidates) {
                return element
            }

            if app.alerts.firstMatch.exists {
                dismissMessageAlertIfNeeded(in: app, timeout: 3)
                RunLoop.current.run(until: Date().addingTimeInterval(0.2))
                continue
            }

            let scrollTarget = verticalScrollTarget(in: app)
            if let element = firstExistingElement(candidates) {
                let viewport = scrollTarget.frame
                if element.frame.minY < viewport.minY + 24 {
                    scrollTarget.swipeDown()
                } else if element.frame.maxY > viewport.maxY - 24 {
                    scrollTarget.swipeUp()
                } else {
                    return element
                }
            } else {
                scrollTarget.swipeUp()
            }
            RunLoop.current.run(until: Date().addingTimeInterval(0.35))
        }

        XCTFail("未找到\(description)。", file: file, line: line)
        return candidates[0]
    }

    private func verticalScrollTarget(in app: XCUIApplication) -> XCUIElement {
        for identifier in [
            "recorddetail-scroll-view",
            "profile-scroll-view",
            "ledger-records-screen",
            "home-scroll-view"
        ] {
            let scrollView = app.scrollViews[identifier]
            if scrollView.exists && scrollView.isHittable {
                return scrollView
            }
        }

        for scrollView in app.scrollViews.allElementsBoundByIndex where scrollView.exists && scrollView.isHittable {
            return scrollView
        }

        return app
    }

    private func tapSwitch(
        in app: XCUIApplication,
        identifier: String,
        description: String,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        let control = waitForAnyByScrolling(
            [
                app.switches[identifier],
                app.buttons[identifier],
                app.otherElements[identifier],
                app.otherElements["\(identifier)-row"]
            ],
            in: app,
            description: description,
            timeout: timeout,
            file: file,
            line: line
        )

        waitUntilEnabled(control, description: description, file: file, line: line)
        if control.exists && !control.isHittable {
            let scrollTarget = verticalScrollTarget(in: app)
            for _ in 0..<5 where control.exists && !control.isHittable {
                scrollTarget.swipeUp()
                RunLoop.current.run(until: Date().addingTimeInterval(0.25))
            }
        }

        if control.exists && control.isHittable {
            control.tap()
        } else if control.exists {
            control.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        } else {
            XCTFail("未找到\(description)。", file: file, line: line)
        }
    }

    private func setSwitch(
        in app: XCUIApplication,
        identifier: String,
        isOn: Bool,
        description: String,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        let control = waitForAny(
            [
                app.switches[identifier],
                app.buttons[identifier],
                app.otherElements[identifier],
                app.otherElements["\(identifier)-row"]
            ],
            description: description,
            timeout: timeout,
            file: file,
            line: line
        )

        waitUntilEnabled(control, description: description, file: file, line: line)
        waitUntilHittable(control, description: description, file: file, line: line)

        if let value = control.value as? String {
            let normalized = value.lowercased()
            let currentlyOn = normalized == "1" || normalized == "on" || normalized == "true"
            if currentlyOn != isOn {
                control.tap()
            }
            return
        }

        control.tap()
    }

    private func confirmDeletionIfNeeded(in app: XCUIApplication) {
        let deadline = Date().addingTimeInterval(4)

        while Date() < deadline {
            let confirmation = firstExistingElement(
                [
                    app.alerts.buttons["删除"],
                    app.alerts.buttons["Delete"],
                    app.alerts.buttons["削除"],
                    app.alerts.buttons["삭제"],
                    app.alerts.buttons["刪除"],
                    app.alerts.buttons["确认删除"],
                    app.alerts.buttons["确定"],
                    app.alerts.buttons["Confirm"],
                    app.alerts.buttons["OK"],
                    app.alerts.buttons["キャンセル"],
                    app.sheets.buttons["删除"],
                    app.sheets.buttons["Delete"],
                    app.sheets.buttons["削除"],
                    app.sheets.buttons["삭제"],
                    app.sheets.buttons["刪除"],
                    app.sheets.buttons["确认删除"],
                    app.sheets.buttons["确定"],
                    app.sheets.buttons["Confirm"],
                    app.sheets.buttons["OK"],
                    app.buttons.matching(textContainsPredicate("确认删除")).firstMatch,
                    app.buttons.matching(textContainsPredicate("Delete")).firstMatch,
                    app.buttons.matching(textContainsPredicate("削除")).firstMatch,
                    app.buttons.matching(textContainsPredicate("삭제")).firstMatch,
                    app.buttons.matching(textContainsPredicate("刪除")).firstMatch
                ]
            )

            guard let confirmation else {
                RunLoop.current.run(until: Date().addingTimeInterval(0.2))
                continue
            }

            waitUntilHittable(confirmation, description: "删除确认按钮")
            confirmation.tap()
            return
        }
    }

    private func dismissMessageAlertIfNeeded(in app: XCUIApplication, timeout: TimeInterval = 1.5) {
        let deadline = Date().addingTimeInterval(timeout)

        while Date() < deadline {
            let confirmation = firstExistingElement(
                [
                    app.alerts.buttons["知道了"],
                    app.alerts.buttons["OK"],
                    app.alerts.buttons["확인"],
                    app.alerts.buttons["確認"],
                    app.alerts.buttons["了解"],
                    app.alerts.buttons["好"],
                    app.alerts.buttons["确定"],
                    app.alerts.buttons["完成"]
                ]
            )

            if let confirmation, confirmation.isHittable {
                confirmation.tap()
                return
            }

            let fallback = app.alerts.firstMatch.buttons.firstMatch
            if fallback.exists && fallback.isHittable {
                fallback.tap()
                return
            }

            RunLoop.current.run(until: Date().addingTimeInterval(0.15))
        }
    }

    private func recentRecordsScope(in app: XCUIApplication) -> XCUIElement {
        let ledgerList = app.otherElements["ledger-records-list"]
        if ledgerList.exists && ledgerList.isHittable {
            return ledgerList
        }

        let scopedList = app.otherElements["home-recent-records-list"]
        if scopedList.exists && scopedList.isHittable {
            return scopedList
        }

        let ledgerScreen = app.otherElements["ledger-records-screen"]
        if ledgerScreen.exists && ledgerList.exists {
            return ledgerList
        }

        return scopedList.exists ? scopedList : (ledgerList.exists ? ledgerList : app)
    }

    private func recordExists(titles: [String], amounts: [String], in app: XCUIApplication) -> Bool {
        let scope = recentRecordsScope(in: app)
        let titleFound = titles.contains { title in
            firstExistingElement(
                [
                    scope.staticTexts[title],
                    scope.buttons.matching(textContainsPredicate(title)).firstMatch,
                    scope.cells.matching(textContainsPredicate(title)).firstMatch,
                    scope.otherElements.matching(textContainsPredicate(title)).firstMatch
                ]
            ) != nil
        }

        guard titleFound else { return false }
        guard !amounts.isEmpty else { return true }

        return amounts.contains { amount in
            firstExistingElement(
                [
                    scope.staticTexts[amount],
                    scope.staticTexts.matching(textContainsPredicate(amount)).firstMatch,
                    scope.buttons.matching(textContainsPredicate(amount)).firstMatch,
                    scope.otherElements.matching(textContainsPredicate(amount)).firstMatch
                ]
            ) != nil
        }
    }

    private func waitForRecord(
        titles: [String],
        amounts: [String],
        in app: XCUIApplication,
        timeout: TimeInterval? = nil
    ) -> Bool {
        let deadline = Date().addingTimeInterval(timeout ?? self.timeout)
        var hasScrolled = false

        while Date() < deadline {
            if recordExists(titles: titles, amounts: amounts, in: app) {
                return true
            }

            if !hasScrolled, let scrollView = firstExistingElement([app.scrollViews.firstMatch]) {
                scrollView.swipeUp()
                hasScrolled = true
            }

            RunLoop.current.run(until: Date().addingTimeInterval(0.2))
        }

        return false
    }

    private func waitForRecordAbsence(
        titles: [String],
        in app: XCUIApplication,
        timeout: TimeInterval? = nil
    ) -> Bool {
        let deadline = Date().addingTimeInterval(timeout ?? self.timeout)

        while Date() < deadline {
            if !recordExists(titles: titles, amounts: [], in: app) {
                return true
            }

            RunLoop.current.run(until: Date().addingTimeInterval(0.2))
        }

        return false
    }

    private func recordStaysAbsent(
        titles: [String],
        in app: XCUIApplication,
        duration: TimeInterval
    ) -> Bool {
        let deadline = Date().addingTimeInterval(duration)

        while Date() < deadline {
            if recordExists(titles: titles, amounts: [], in: app) {
                return false
            }

            RunLoop.current.run(until: Date().addingTimeInterval(0.2))
        }

        return true
    }

    private func ledgerRecordExists(titles: [String], in app: XCUIApplication) -> Bool {
        guard let scope = ledgerRecordsScope(in: app) else { return false }

        return titles.contains { title in
            firstExistingElement(
                [
                    scope.staticTexts[title],
                    scope.buttons.matching(textContainsPredicate(title)).firstMatch,
                    scope.cells.matching(textContainsPredicate(title)).firstMatch,
                    scope.otherElements.matching(textContainsPredicate(title)).firstMatch
                ]
            ) != nil
        }
    }

    private func waitForLedgerRecord(
        titles: [String],
        in app: XCUIApplication,
        timeout: TimeInterval? = nil
    ) -> Bool {
        let deadline = Date().addingTimeInterval(timeout ?? self.timeout)
        var hasScrolled = false

        while Date() < deadline {
            if ledgerRecordExists(titles: titles, in: app) {
                return true
            }

            if !hasScrolled, let scrollView = firstExistingElement([app.scrollViews["ledger-records-screen"], app.scrollViews.firstMatch]) {
                scrollView.swipeUp()
                hasScrolled = true
            }

            RunLoop.current.run(until: Date().addingTimeInterval(0.2))
        }

        return false
    }

    private func ledgerRecordStaysAbsent(
        titles: [String],
        in app: XCUIApplication,
        duration: TimeInterval
    ) -> Bool {
        let deadline = Date().addingTimeInterval(duration)

        while Date() < deadline {
            if ledgerRecordExists(titles: titles, in: app) {
                return false
            }

            RunLoop.current.run(until: Date().addingTimeInterval(0.2))
        }

        return true
    }

    private func ledgerRecordsScope(in app: XCUIApplication) -> XCUIElement? {
        firstExistingElement(
            [
                app.otherElements["ledger-records-list"],
                app.scrollViews["ledger-records-list"],
                app.scrollViews["ledger-records-screen"],
                app.otherElements["ledger-records-screen"]
            ]
        )
    }

    private func ledgerRecordRow(title: String, in app: XCUIApplication) -> XCUIElement {
        app.buttons.matching(
            NSPredicate(
                format: "identifier BEGINSWITH %@ AND label CONTAINS[c] %@",
                "ledger-record-row-",
                title
            )
        ).firstMatch
    }

    private func waitForLedgerRecordRow(
        title: String,
        in app: XCUIApplication,
        timeout: TimeInterval? = nil
    ) -> Bool {
        let row = ledgerRecordRow(title: title, in: app)
        let deadline = Date().addingTimeInterval(timeout ?? self.timeout)

        while Date() < deadline {
            if row.exists && row.isHittable {
                return true
            }

            RunLoop.current.run(until: Date().addingTimeInterval(0.2))
        }

        return false
    }

    private func waitForLedgerRecordRowAbsence(
        title: String,
        in app: XCUIApplication,
        timeout: TimeInterval? = nil
    ) -> Bool {
        let row = ledgerRecordRow(title: title, in: app)
        let deadline = Date().addingTimeInterval(timeout ?? self.timeout)

        while Date() < deadline {
            if !row.exists || !row.isHittable {
                return true
            }

            RunLoop.current.run(until: Date().addingTimeInterval(0.2))
        }

        return false
    }

    private func waitForAccessibilityValue(
        _ element: XCUIElement,
        containing expectedValue: String,
        timeout: TimeInterval? = nil
    ) -> Bool {
        let deadline = Date().addingTimeInterval(timeout ?? self.timeout)

        while Date() < deadline {
            if String(describing: element.value).contains(expectedValue) {
                return true
            }

            RunLoop.current.run(until: Date().addingTimeInterval(0.2))
        }

        return false
    }

    private func waitForInputValue(
        _ element: XCUIElement,
        containing expectedValue: String,
        timeout: TimeInterval? = nil
    ) -> Bool {
        let deadline = Date().addingTimeInterval(timeout ?? self.timeout)

        while Date() < deadline {
            if normalizedInputValue(for: element).contains(expectedValue) {
                return true
            }

            RunLoop.current.run(until: Date().addingTimeInterval(0.2))
        }

        return false
    }

    private func waitForElementAbsence(
        _ element: XCUIElement,
        timeout: TimeInterval? = nil
    ) -> Bool {
        let deadline = Date().addingTimeInterval(timeout ?? self.timeout)

        while Date() < deadline {
            if !element.exists {
                return true
            }

            RunLoop.current.run(until: Date().addingTimeInterval(0.2))
        }

        return false
    }

    private func replaceText(
        in element: XCUIElement,
        with text: String,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        waitUntilHittable(element, description: "输入框", file: file, line: line)
        element.tap()

        let currentValue = normalizedInputValue(for: element)
        if !currentValue.isEmpty {
            let deleteSequence = String(repeating: XCUIKeyboardKey.delete.rawValue, count: currentValue.count)
            element.typeText(deleteSequence)
        }

        element.typeText(text)
    }

    private func replaceTrailingAlignedText(
        in element: XCUIElement,
        with text: String,
        app: XCUIApplication,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        waitUntilHittable(element, description: "输入框", file: file, line: line)
        let currentValue = normalizedInputValue(for: element)
        element.press(forDuration: 1.0)

        if let selectAll = firstExistingElement(
            [
                app.menuItems["全选"],
                app.menuItems["Select All"],
                app.buttons["全选"],
                app.buttons["Select All"]
            ]
        ), selectAll.exists {
            selectAll.tap()
            element.typeText(text)
            return
        }

        element.coordinate(withNormalizedOffset: CGVector(dx: 0.96, dy: 0.5)).tap()

        if !currentValue.isEmpty {
            let deleteSequence = String(
                repeating: XCUIKeyboardKey.delete.rawValue,
                count: currentValue.count + 2
            )
            element.typeText(deleteSequence)
        }

        element.typeText(text)
    }

    private func normalizedInputValue(for element: XCUIElement) -> String {
        guard let rawValue = element.value as? String else { return "" }

        let placeholders = [
            "请输入",
            "输入",
            "记一笔",
            "快速记账",
            "备注",
            "金额",
            "选填",
            "Enter",
            "Quick add",
            "Amount",
            "Note"
        ]
        if rawValue == element.label || placeholders.contains(where: { rawValue.contains($0) }) {
            return ""
        }

        return rawValue
    }

    private func currencyDisplayText(forEditorAmount amountText: String) -> String {
        let normalized = amountText.replacingOccurrences(of: ",", with: "")
        let amount = Decimal(string: normalized) ?? Decimal(0)
        let formatter = NumberFormatter()
        formatter.locale = .autoupdatingCurrent
        formatter.numberStyle = .currency
        formatter.currencyCode = "CNY"
        formatter.currencySymbol = "¥"
        formatter.maximumFractionDigits = 2
        formatter.minimumFractionDigits = 0
        return formatter.string(from: NSDecimalNumber(decimal: amount)) ?? "¥\(amountText)"
    }

    private func waitForAny(
        _ candidates: [XCUIElement],
        description: String,
        timeout: TimeInterval,
        file: StaticString = #filePath,
        line: UInt = #line
    ) -> XCUIElement {
        precondition(!candidates.isEmpty, "候选元素不能为空。")
        let deadline = Date().addingTimeInterval(timeout)

        while Date() < deadline {
            if let element = firstExistingElement(candidates) {
                return element
            }

            RunLoop.current.run(until: Date().addingTimeInterval(0.2))
        }

        XCTFail("未找到\(description)。", file: file, line: line)
        return candidates[0]
    }

    private func firstExistingElement(_ candidates: [XCUIElement]) -> XCUIElement? {
        for element in candidates where element.exists {
            return element
        }

        return nil
    }

    private func firstHittableElement(_ candidates: [XCUIElement]) -> XCUIElement? {
        for element in candidates where element.exists && element.isHittable {
            return element
        }

        return nil
    }

    private func waitUntilHittable(
        _ element: XCUIElement,
        description: String,
        timeout: TimeInterval? = nil,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        let deadline = Date().addingTimeInterval(timeout ?? self.timeout)

        while Date() < deadline {
            if element.exists && element.isHittable {
                return
            }

            RunLoop.current.run(until: Date().addingTimeInterval(0.2))
        }

        XCTFail("\(description)已出现但不可点击。", file: file, line: line)
    }

    private func waitUntilEnabled(
        _ element: XCUIElement,
        description: String,
        timeout: TimeInterval? = nil,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        let deadline = Date().addingTimeInterval(timeout ?? self.timeout)

        while Date() < deadline {
            if element.exists && element.isEnabled {
                return
            }

            RunLoop.current.run(until: Date().addingTimeInterval(0.2))
        }

        XCTFail("\(description)已出现但仍不可用。", file: file, line: line)
    }

    private func waitForElement(
        _ element: XCUIElement,
        labelContaining fragment: String,
        timeout: TimeInterval,
        file: StaticString = #filePath,
        line: UInt = #line
    ) -> Bool {
        let deadline = Date().addingTimeInterval(timeout)

        while Date() < deadline {
            if element.exists, element.label.contains(fragment) {
                return true
            }

            RunLoop.current.run(until: Date().addingTimeInterval(0.2))
        }

        return false
    }

    private func textContainsPredicate(_ text: String) -> NSPredicate {
        NSPredicate(
            format: "label CONTAINS[c] %@ OR value CONTAINS[c] %@ OR identifier CONTAINS[c] %@",
            text,
            text,
            text
        )
    }
}

private struct RecordExpectation {
    let titles: [String]
    let amounts: [String]
}

// 后续建议回归项：
// 1. 覆盖空输入、非法金额、重复点保存等输入校验。
// 2. 覆盖分类、账户、日期等默认值是否按产品约定落位。
// 3. 覆盖删除确认弹窗的取消路径，以及删除后的月度汇总回算。
// 4. 覆盖冷启动后最近记录与首页统计是否正确持久化。
