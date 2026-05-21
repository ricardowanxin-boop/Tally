import SwiftUI
import UIKit

private enum HomeSheetItem: Identifiable, Equatable {
    case ledgerRecords
    case recordDetail(UUID)

    var id: String {
        switch self {
        case .ledgerRecords:
            return "ledger-records"
        case .recordDetail(let recordId):
            return "record-\(recordId.uuidString)"
        }
    }
}

struct HomeScreen: View {
    @ObservedObject var viewModel: HomeViewModel
    @ObservedObject var settingsStore: AppSettingsStore
    let onAction: (QuickActionItem) -> Void
    let onLedgerRecordChanged: () -> Void

    @State private var activeSheet: HomeSheetItem?
    @State private var avatarUIImage: UIImage?

    private let topContentInset: CGFloat = 28
    private let bottomContentInset: CGFloat = TallyLayoutMetrics.bottomNavigationContentInset

    init(
        viewModel: HomeViewModel,
        settingsStore: AppSettingsStore,
        onAction: @escaping (QuickActionItem) -> Void,
        onLedgerRecordChanged: @escaping () -> Void = {}
    ) {
        self.viewModel = viewModel
        self.settingsStore = settingsStore
        self.onAction = onAction
        self.onLedgerRecordChanged = onLedgerRecordChanged
    }

    var body: some View {
        homeContent
            .navigationBarTitleDisplayMode(.inline)
            .fullScreenCover(item: $activeSheet) { item in
                switch item {
                case .ledgerRecords:
                    LedgerRecordsScreen(onRecordChanged: {
                        Task {
                            await viewModel.refresh(showMessage: false)
                            onLedgerRecordChanged()
                        }
                    })
                case .recordDetail(let recordId):
                    RecordDetailView(
                        recordId: recordId,
                        categories: viewModel.categories
                    ) { _ in
                        Task {
                            await viewModel.refreshAfterMutation(
                                message: HomeCopy.string("home.message.record_updated", fallback: "这笔记录已经更新。")
                            )
                            onLedgerRecordChanged()
                        }
                    } onDeleted: {
                        Task {
                            await viewModel.refreshAfterMutation(
                                message: HomeCopy.string("home.message.record_deleted", fallback: "这笔记录已经删除。")
                            )
                            onLedgerRecordChanged()
                        }
                    }
                }
            }
    }

    private var homeContent: some View {
        GeometryReader { proxy in
            let viewportWidth = proxy.size.width
            let horizontalInset = TallyLayoutMetrics.screenPadding(for: viewportWidth)

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: TallyLayoutMetrics.sectionSpacing) {
                    headerSection

                    if let summary = viewModel.summary {
                        overviewCard(summary: summary)
                        primaryAddButton
                        quickActionsSection
                        recentRecordsSection(records: summary.recentRecords)
                        quickCategoriesSection
                    } else if viewModel.isLoading {
                        ProgressView(HomeCopy.string("home.loading.summary", fallback: "正在整理本月支出..."))
                            .frame(maxWidth: .infinity, alignment: .center)
                            .padding(.top, 80)
                    } else {
                        emptyState
                    }
                }
                .padding(.horizontal, horizontalInset)
                .padding(.top, topContentInset)
                .padding(.bottom, bottomContentInset)
                .frame(width: viewportWidth, alignment: .leading)
            }
            .background(TallyWarmBackground())
            .accessibilityIdentifier("home-scroll-view")
            .refreshable {
                await viewModel.refresh(showMessage: false)
            }
        }
        .task {
            await viewModel.loadIfNeeded()
            if AppRuntime.shouldLaunchFirstRecordDetail,
               activeSheet == nil,
               let firstRecordId = viewModel.summary?.recentRecords.first?.id {
                activeSheet = .recordDetail(firstRecordId)
            }
        }
        .onAppear(perform: loadAvatarImage)
        .onChange(of: settingsStore.settings.profileAvatarFilename) { _, _ in
            loadAvatarImage()
        }
    }

    private func loadAvatarImage() {
        avatarUIImage = ProfileAvatarStore.loadImage(filename: settingsStore.settings.profileAvatarFilename)
    }

    private func showLedgerRecords() {
        activeSheet = .ledgerRecords
    }

    private var headerSection: some View {
        HStack(alignment: .top, spacing: 14) {
            ZStack(alignment: .bottomTrailing) {
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [AppTheme.blueGray, Color.white.opacity(0.9)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 52, height: 52)
                    .shadow(color: Color.black.opacity(0.06), radius: 14, x: 0, y: 8)
                    .overlay {
                        if let avatarUIImage {
                            Image(uiImage: avatarUIImage)
                                .resizable()
                                .scaledToFill()
                                .frame(width: 52, height: 52)
                                .clipShape(Circle())
                        } else {
                            Text("M")
                                .font(.system(size: 22, weight: .semibold, design: .rounded))
                                .foregroundStyle(TallyPalette.success)
                        }
                    }
                    .overlay(
                        Circle()
                            .stroke(Color.white.opacity(0.82), lineWidth: 1)
                    )
                    .accessibilityIdentifier("home-profile-avatar")

                Circle()
                    .fill(TallyPalette.success)
                    .frame(width: 12, height: 12)
                    .overlay(
                        Circle()
                            .stroke(Color.white, lineWidth: 2)
                    )
                    .offset(x: 1, y: 1)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(greetingPrefix)
                    .font(.system(size: 17, weight: .bold, design: .rounded))
                    .foregroundStyle(TallyPalette.textSecondary)

                Text(greetingTitle)
                    .font(.system(size: 29, weight: .semibold, design: .rounded))
                    .foregroundStyle(TallyPalette.textPrimary)
                    .lineLimit(2)
                    .minimumScaleFactor(0.84)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Spacer(minLength: 16)

            HStack(spacing: 10) {
                homeHeaderButton(
                    symbol: "chart.line.uptrend.xyaxis",
                    accessibilityLabel: HomeCopy.string("home.action.stats.title", fallback: "查看统计")
                ) {
                    onAction(Self.statsAction)
                }

                homeHeaderButton(
                    symbol: "gearshape",
                    accessibilityLabel: HomeCopy.string("home.action.settings.title", fallback: "打开设置")
                ) {
                    onAction(Self.settingsAction)
                }
            }
            .padding(.top, 4)
        }
    }

    private func overviewCard(summary: DashboardSummary) -> some View {
        VStack(alignment: .leading, spacing: settingsStore.settings.compactMetrics ? 12 : 16) {
            HStack(alignment: .top) {
                Text(HomeCopy.string("home.overview.expense_title", fallback: "本月支出"))
                    .font(.system(size: 18, weight: .bold, design: .rounded))
                    .foregroundStyle(TallyPalette.textSecondary)

                Spacer(minLength: 16)

                Text(HomeCopy.format("home.overview.delta_last_month", fallback: "比上月 %@", monthDeltaText(for: summary)))
                    .font(.system(size: 17, weight: .bold, design: .rounded))
                    .foregroundStyle(TallyPalette.success)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 12)
                    .background(TallyPalette.mint.opacity(0.92), in: Capsule())
            }

            TallyAmountText(cents: summary.monthExpenseCents, style: .hero, color: TallyPalette.textPrimary)
                .padding(.top, 2)

            HStack(spacing: 12) {
                homeOverviewMetricCard(
                    title: HomeCopy.string("home.overview.metric.today", fallback: "今天"),
                    value: TallyAmountCodec.display(cents: summary.todayExpenseCents),
                    tint: Color.white.opacity(0.56)
                )

                homeOverviewMetricCard(
                    title: HomeCopy.string("home.overview.metric.week", fallback: "本周"),
                    value: TallyAmountCodec.display(cents: summary.weekExpenseCents),
                    tint: Color.white.opacity(0.56)
                )
            }
        }
        .padding(.horizontal, 24)
        .padding(.vertical, settingsStore.settings.compactMetrics ? 18 : 22)
        .background(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .fill(Color.white.opacity(0.95))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .stroke(Color.white.opacity(0.84), lineWidth: 1)
        )
        .background(
            ZStack {
                Circle()
                    .fill(AppTheme.peach.opacity(0.16))
                    .frame(width: 190, height: 190)
                    .blur(radius: 30)
                    .offset(x: 120, y: -90)

                Circle()
                    .fill(AppTheme.mint.opacity(0.18))
                    .frame(width: 170, height: 170)
                    .blur(radius: 28)
                    .offset(x: -90, y: 120)
            }
            .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        )
        .shadow(color: Color.black.opacity(0.08), radius: 24, x: 0, y: 14)
        .accessibilityIdentifier("home-month-total-card")
    }

    private var primaryAddButton: some View {
        Button {
            onAction(Self.quickAddAction)
        } label: {
            Text(HomeCopy.string("home.primary_add", fallback: "记一笔"))
        }
        .buttonStyle(TallyPrimaryButtonStyle())
        .accessibilityIdentifier("home-add-record-button")
    }

    private var quickActionsSection: some View {
        GeometryReader { proxy in
            let spacing = max(16, min(24, proxy.size.width * 0.06))
            let itemWidth = max(64, min(82, (proxy.size.width - spacing * 3) / 4))
            let iconSize = max(66, min(78, itemWidth))

            HStack(spacing: spacing) {
                homeQuickAction(
                    symbol: "doc.text",
                    title: HomeCopy.string("home.quick_actions.text", fallback: "文本"),
                    iconSize: iconSize,
                    action: Self.quickAddAction
                )
                homeQuickAction(
                    symbol: "waveform",
                    title: HomeCopy.string("home.quick_actions.voice", fallback: "语音"),
                    iconSize: iconSize,
                    action: Self.voiceAddAction
                )
                homeQuickAction(
                    symbol: "camera",
                    title: HomeCopy.string("home.quick_actions.camera", fallback: "拍照"),
                    iconSize: iconSize,
                    action: Self.cameraReceiptAction
                )
                homeQuickAction(
                    symbol: "photo.on.rectangle",
                    title: HomeCopy.string("home.quick_actions.bill", fallback: "账单"),
                    iconSize: iconSize,
                    action: Self.billReceiptAction
                )
            }
        }
        .frame(height: 124)
    }

    private var quickCategoriesSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(HomeCopy.string("home.quick_categories.title", fallback: "常用分类"))
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(TallyPalette.textSecondary)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(HomeQuickCategoryPolicy.categories(from: viewModel.categories)) { category in
                        Button {
                            onAction(Self.quickAddAction)
                        } label: {
                            HStack(spacing: 10) {
                                ZStack {
                                    Circle()
                                        .fill(Color(hex: category.tintHex).opacity(0.18))
                                        .frame(width: 28, height: 28)

                                    Image(systemName: category.icon)
                                        .font(.system(size: 13, weight: .semibold))
                                        .foregroundStyle(Color(hex: category.tintHex))
                                }

                                Text(category.localizedName)
                                    .font(.system(size: 13, weight: .medium))
                            }
                            .foregroundStyle(TallyPalette.textPrimary)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 10)
                            .background(AppTheme.surfaceWarm.opacity(0.94), in: Capsule())
                            .overlay(
                                Capsule()
                                    .stroke(Color.white.opacity(0.84), lineWidth: 1)
                            )
                            .shadow(color: Color.black.opacity(0.04), radius: 10, x: 0, y: 6)
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("home-category-\(category.id.uuidString)")
                        .accessibilityLabel(category.localizedName)
                    }
                }
                .padding(.vertical, 2)
            }
        }
        .accessibilityIdentifier("home-category-scroll")
        .padding(.top, 4)
    }

    private func recentRecordsSection(records: [LedgerRecord]) -> some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .center) {
                Text(HomeCopy.string("home.records.badge", fallback: "最近记录"))
                    .font(.system(size: 26, weight: .bold, design: .rounded))
                    .foregroundStyle(TallyPalette.textPrimary)

                Spacer(minLength: 12)

                Button {
                    showLedgerRecords()
                } label: {
                    HStack(spacing: 6) {
                        Text(HomeCopy.string("home.records.view_all", fallback: "查看全部"))
                            .font(.system(size: 16, weight: .bold, design: .rounded))

                        Image(systemName: "arrow.right")
                            .font(.system(size: 12, weight: .bold))
                    }
                    .foregroundStyle(TallyPalette.success)
                    .padding(.vertical, 8)
                }
                .buttonStyle(.plain)
                .contentShape(Rectangle())
                .accessibilityIdentifier("home-view-all-records-button")
                .accessibilityLabel(HomeCopy.string("home.records.view_all", fallback: "查看全部"))
                .simultaneousGesture(TapGesture().onEnded {
                    showLedgerRecords()
                })
            }

            if records.isEmpty {
                Text(HomeCopy.string("home.records.empty_hint", fallback: "还没有记录，先在上面记一笔。"))
                    .font(.subheadline)
                    .foregroundStyle(TallyPalette.textSecondary)
                    .padding(.vertical, 10)
            } else {
                VStack(spacing: 14) {
                    ForEach(records.prefix(3)) { record in
                        Button {
                            activeSheet = .recordDetail(record.id)
                        } label: {
                            TallyRecordRow(
                                record: record,
                                category: record.category
                            )
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .buttonStyle(.plain)
                        .contentShape(Rectangle())
                        .accessibilityIdentifier("record-row-\(record.id.uuidString)")
                        .accessibilityLabel("\(record.note) \(TallyAmountCodec.signedDisplay(cents: record.amountCents, kind: record.kind))")
                    }
                }
                .accessibilityIdentifier("home-recent-records-list")
            }
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 22)
        .background(Color.white.opacity(0.95), in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .stroke(Color.white.opacity(0.84), lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(0.07), radius: 20, x: 0, y: 10)
        .overlay(alignment: .bottomTrailing) {
            if AppRuntime.isUITesting, let firstRecord = records.first {
                Button {
                    activeSheet = .recordDetail(firstRecord.id)
                } label: {
                    Color.clear
                        .frame(width: 44, height: 44)
                }
                .buttonStyle(.plain)
                .opacity(0.01)
                .accessibilityIdentifier("home-open-first-record-button")
                .accessibilityLabel("打开首条记录")
            }
        }
    }

    private var emptyState: some View {
        VStack(alignment: .leading, spacing: 12) {
            TallySectionHeader(
                title: HomeCopy.string("home.empty.title", fallback: "先从第一笔开始"),
                subtitle: viewModel.errorMessage ?? HomeCopy.string("home.empty.subtitle", fallback: "账本还没准备好，向下拉可以重试。")
            )

            Button(HomeCopy.string("home.empty.primary_action", fallback: "马上记一笔")) {
                Task {
                    onAction(Self.quickAddAction)
                }
            }
            .buttonStyle(TallyPrimaryButtonStyle())
        }
        .tallyCard()
    }

    private var greetingPrefix: String {
        let hour = Calendar.autoupdatingCurrent.component(.hour, from: .now)
        switch hour {
        case 0..<11:
            return HomeCopy.string("home.greeting.morning", fallback: "早上好")
        case 11..<18:
            return HomeCopy.string("home.greeting.afternoon", fallback: "下午好")
        default:
            return HomeCopy.string("home.greeting.evening", fallback: "晚上好")
        }
    }

    private var greetingTitle: String {
        HomeCopy.string("home.greeting.title", fallback: "今天记一笔吗")
    }

    private static let statsAction = QuickActionItem(
        id: "open-components",
        title: HomeCopy.string("home.action.stats.title", fallback: "查看统计"),
        subtitle: HomeCopy.string("home.action.stats.subtitle", fallback: "切换到统计页"),
        systemImage: "chart.line.uptrend.xyaxis",
        feedbackMessage: HomeCopy.string("home.action.stats.feedback", fallback: "已打开统计页。")
    )

    private static let quickAddAction = QuickActionItem(
        id: "open-quick-add",
        title: HomeCopy.string("home.action.quick_add.title", fallback: "记一笔"),
        subtitle: HomeCopy.string("home.action.quick_add.subtitle", fallback: "打开快速记账"),
        systemImage: "plus.circle.fill",
        feedbackMessage: HomeCopy.string("home.action.quick_add.feedback", fallback: "快速记账已经打开。")
    )

    private static let settingsAction = QuickActionItem(
        id: "open-settings",
        title: HomeCopy.string("home.action.settings.title", fallback: "打开设置"),
        subtitle: HomeCopy.string("home.action.settings.subtitle", fallback: "切换到我的页"),
        systemImage: "gearshape.fill",
        feedbackMessage: HomeCopy.string("home.action.settings.feedback", fallback: "已打开我的页。")
    )

    private static let voiceAddAction = QuickActionItem(
        id: "open-voice-add",
        title: HomeCopy.string("home.action.voice.title", fallback: "语音记账"),
        subtitle: HomeCopy.string("home.action.voice.subtitle", fallback: "说一句自动整理成草稿"),
        systemImage: "waveform",
        feedbackMessage: HomeCopy.string("home.action.voice.feedback", fallback: "语音记账已经打开。")
    )

    private static let cameraReceiptAction = QuickActionItem(
        id: "open-camera-receipt",
        title: HomeCopy.string("home.action.camera.title", fallback: "拍照记账"),
        subtitle: HomeCopy.string("home.action.camera.subtitle", fallback: "拍小票后自动整理草稿"),
        systemImage: "camera",
        feedbackMessage: HomeCopy.string("home.action.camera.feedback", fallback: "已打开拍照识别。")
    )

    private static let billReceiptAction = QuickActionItem(
        id: "open-bill-receipt",
        title: HomeCopy.string("home.action.bill.title", fallback: "账单识别"),
        subtitle: HomeCopy.string("home.action.bill.subtitle", fallback: "导入支付截图生成草稿"),
        systemImage: "photo.on.rectangle",
        feedbackMessage: HomeCopy.string("home.action.bill.feedback", fallback: "已打开账单截图识别。")
    )

    private func heroFeedback(for summary: DashboardSummary) -> String {
        if !summary.feedbackInsight.message.isEmpty {
            return summary.feedbackInsight.message
        }

        if let topCategory = summary.topExpenseCategories.first {
            return HomeCopy.format(
                "home.overview.hero_feedback.top_category",
                fallback: "这月主要花在 %@，先把节奏记清楚。",
                topCategory.category.localizedName
            )
        }

        if summary.recentRecords.isEmpty {
            return HomeCopy.string("home.overview.hero_feedback.empty", fallback: "先记下第一笔，首页就会开始变得有内容。")
        }

        return HomeCopy.format(
            "home.overview.hero_feedback.synced",
            fallback: "最近 %d 笔已经同步到首页。",
            summary.recentRecords.count
        )
    }

    private func monthDeltaText(for summary: DashboardSummary) -> String {
        if summary.monthIncomeCents == 0 && summary.monthExpenseCents == 0 {
            return HomeCopy.string("home.overview.delta_empty", fallback: "开始记录")
        }

        let ratio = Double(summary.monthNetCents) / Double(max(summary.monthExpenseCents, 1))
        return L10n.percentage(ratio, alwaysShowSign: summary.monthNetCents >= 0)
    }

    private func monthLabel(for date: Date) -> String {
        HomeCopy.format(
            "home.overview.month_label",
            fallback: "%d 月",
            Calendar.autoupdatingCurrent.component(.month, from: date)
        )
    }

    private func homeHeaderButton(symbol: String, accessibilityLabel: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(TallyPalette.textPrimary)
                .frame(width: 44, height: 44)
                .background(AppTheme.surfaceWarm.opacity(0.92), in: Circle())
                .overlay(
                    Circle()
                        .stroke(Color.white.opacity(0.86), lineWidth: 1)
                )
                .shadow(color: Color.black.opacity(0.05), radius: 12, x: 0, y: 8)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(accessibilityLabel)
        .accessibilityIdentifier("home-header-\(symbol)-button")
    }

    private func homeOverviewMetricCard(title: String, value: String, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: settingsStore.settings.compactMetrics ? 6 : 8) {
            Text(title)
                .font(.system(size: 15, weight: .bold, design: .rounded))
                .foregroundStyle(TallyPalette.textSecondary)

            Text(value)
                .font(.system(size: 22, weight: .bold, design: .rounded))
                .foregroundStyle(TallyPalette.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.78)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 24)
        .padding(.vertical, settingsStore.settings.compactMetrics ? 10 : 13)
        .background(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(tint)
        )
    }

    private func homeQuickAction(
        symbol: String,
        title: String,
        iconSize: CGFloat = 70,
        action: QuickActionItem
    ) -> some View {
        Button {
            onAction(action)
        } label: {
            VStack(spacing: 12) {
                Image(systemName: symbol)
                    .font(.system(size: max(21, iconSize * 0.36), weight: .medium))
                    .foregroundStyle(TallyPalette.textPrimary)
                    .frame(width: iconSize, height: iconSize)
                    .background(Color.white.opacity(0.94), in: Circle())
                    .overlay(
                        Circle()
                            .stroke(Color.white.opacity(0.9), lineWidth: 1)
                    )
                    .shadow(color: Color.black.opacity(0.04), radius: 14, x: 0, y: 8)

                Text(title)
                    .font(.system(size: 17, weight: .bold, design: .rounded))
                    .foregroundStyle(TallyPalette.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.82)
            }
            .frame(maxWidth: .infinity)
            .frame(minWidth: 0)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("home-action-\(action.id)")
    }
}

struct LedgerRecordsScreen: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var viewModel: LedgerRecordsViewModel
    @State private var selectedRecordId: UUID?
    @State private var searchText = ""
    @State private var kindFilter: LedgerRecordKindFilter = .all
    @State private var selectedCategoryId: UUID?
    @State private var collapsedGroupIdentifiers: Set<String> = []
    @State private var searchFocusDismissTask: Task<Void, Never>?
    @FocusState private var isSearchFocused: Bool

    let onClose: (() -> Void)?
    let onRecordChanged: () -> Void

    private let topContentInset: CGFloat = 20

    init(
        onClose: (() -> Void)? = nil,
        onRecordChanged: @escaping () -> Void = {}
    ) {
        _viewModel = StateObject(wrappedValue: LedgerRecordsViewModel())
        self.onClose = onClose
        self.onRecordChanged = onRecordChanged
    }

    var body: some View {
        GeometryReader { proxy in
            let viewportWidth = proxy.size.width
            let horizontalInset = TallyLayoutMetrics.screenPadding(for: viewportWidth)

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: TallyLayoutMetrics.sectionSpacing) {
                    TallyPageTopBar(
                        title: LedgerRecordsCopy.string("records.title", fallback: "全部流水"),
                        leadingSystemImage: "chevron.left",
                        trailingSystemImage: "arrow.clockwise",
                        leadingAccessibilityIdentifier: "records-back-button",
                        trailingAccessibilityIdentifier: "records-refresh-button"
                    ) {
                        if let onClose {
                            onClose()
                        } else {
                            dismiss()
                        }
                    } onTrailingTap: {
                        Task {
                            await viewModel.refresh()
                        }
                    }

                    monthSwitcher
                    summaryCard
                    if !viewModel.records.isEmpty {
                        recordsFilterSection
                    }

                    if viewModel.isLoading && viewModel.records.isEmpty {
                        ProgressView(LedgerRecordsCopy.string("records.loading", fallback: "正在读取流水..."))
                            .frame(maxWidth: .infinity, alignment: .center)
                            .padding(.top, 48)
                    } else if let errorMessage = viewModel.errorMessage, viewModel.records.isEmpty {
                        errorState(message: errorMessage)
                    } else if viewModel.records.isEmpty {
                        emptyState
                    } else if filteredRecords.isEmpty {
                        filterEmptyState
                    } else {
                        recordGroupsSection
                    }
                }
                .padding(.horizontal, horizontalInset)
                .padding(.top, topContentInset)
                .padding(.bottom, 104)
                .frame(width: viewportWidth, alignment: .leading)
            }
            .background(TallyWarmBackground())
        }
        .toolbar(.hidden, for: .navigationBar)
        .task {
            await viewModel.loadIfNeeded()
        }
        .refreshable {
            await viewModel.refresh()
        }
        .sheet(item: Binding(
            get: { selectedRecordId.map(RecordSheetItem.init(id:)) },
            set: { newValue in selectedRecordId = newValue?.id }
        )) { item in
            RecordDetailView(
                recordId: item.id,
                categories: viewModel.categories
            ) { _ in
                Task {
                    await viewModel.refresh()
                    onRecordChanged()
                }
            } onDeleted: {
                Task {
                    await viewModel.refresh()
                    onRecordChanged()
                }
            }
        }
        .accessibilityIdentifier("ledger-records-screen")
    }

    private var recordsFilterSection: some View {
        VStack(spacing: 12) {
            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(TallyPalette.textTertiary)
                    .frame(width: 18, height: 18)

                TextField(
                    LedgerRecordsCopy.string("records.search.placeholder", fallback: "搜索备注、分类、金额"),
                    text: $searchText
                )
                .font(.system(size: 15, weight: .regular))
                .textInputAutocapitalization(.never)
                .disableAutocorrection(true)
                .submitLabel(.search)
                .focused($isSearchFocused)
                .onSubmit {
                    isSearchFocused = false
                }
                .accessibilityIdentifier("ledger-record-search-field")

                if !searchText.isEmpty {
                    Button {
                        searchText = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(TallyPalette.textTertiary)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("ledger-record-search-clear-button")
                    .accessibilityLabel(LedgerRecordsCopy.string("records.search.clear", fallback: "清除搜索"))
                }
            }
            .padding(.horizontal, 14)
            .frame(height: 46)
            .background(Color.white.opacity(0.94), in: RoundedRectangle(cornerRadius: 18, style: .continuous))

            recordKindFilterControl

            categoryFilterBar
        }
        .padding(14)
        .background(AppTheme.surfaceWarm.opacity(0.82), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(Color.white.opacity(0.76), lineWidth: 1)
        )
        .onChange(of: kindFilter) { _, _ in
            isSearchFocused = false
            resetIncompatibleCategoryFilter()
        }
        .onChange(of: searchText) { _, newValue in
            scheduleSearchKeyboardDismiss(for: newValue)
        }
        .onChange(of: viewModel.categories) { _, _ in
            resetIncompatibleCategoryFilter()
        }
    }

    private var recordKindFilterControl: some View {
        HStack(spacing: 6) {
            ForEach(LedgerRecordKindFilter.allCases) { filter in
                let isSelected = kindFilter == filter
                Button {
                    isSearchFocused = false
                    kindFilter = filter
                } label: {
                    Text(filter.title)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(isSelected ? Color.white : TallyPalette.textSecondary)
                        .frame(maxWidth: .infinity)
                        .frame(height: 36)
                        .background(
                            Capsule()
                                .fill(isSelected ? TallyPalette.dark : Color.clear)
                        )
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("ledger-record-kind-filter-\(filter.id)")
                .accessibilityLabel(filter.title)
            }
        }
        .padding(4)
        .background(Color.white.opacity(0.86), in: Capsule())
        .overlay(
            Capsule()
                .stroke(TallyPalette.line, lineWidth: 1)
        )
    }

    private var categoryFilterBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                categoryFilterChip(
                    title: LedgerRecordsCopy.string("records.filter.all_categories", fallback: "全部分类"),
                    systemImage: "square.grid.2x2.fill",
                    tint: TallyPalette.blueGray,
                    isSelected: selectedCategoryId == nil,
                    accessibilityIdentifier: "ledger-record-category-filter-all"
                ) {
                    isSearchFocused = false
                    selectedCategoryId = nil
                }

                ForEach(categoryFilterOptions) { category in
                    categoryFilterChip(
                        title: category.localizedName,
                        systemImage: category.icon,
                        tint: Color(hex: category.tintHex),
                        isSelected: selectedCategoryId == category.id,
                        accessibilityIdentifier: "ledger-record-category-filter-\(category.id.uuidString)"
                    ) {
                        isSearchFocused = false
                        selectedCategoryId = category.id
                    }
                }
            }
            .padding(.vertical, 2)
        }
        .accessibilityIdentifier("ledger-record-category-filter")
    }

    private func categoryFilterChip(
        title: String,
        systemImage: String,
        tint: Color,
        isSelected: Bool,
        accessibilityIdentifier: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 7) {
                Image(systemName: systemImage)
                    .font(.system(size: 12, weight: .semibold))

                Text(title)
                    .font(.system(size: 13, weight: .semibold))
                    .lineLimit(1)
            }
            .padding(.horizontal, 12)
            .frame(height: 34)
            .foregroundStyle(isSelected ? Color.white : TallyPalette.textPrimary)
            .background(
                Capsule()
                    .fill(isSelected ? tint : Color.white.opacity(0.9))
            )
            .overlay(
                Capsule()
                    .stroke(isSelected ? Color.clear : tint.opacity(0.2), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityIdentifier(accessibilityIdentifier)
        .accessibilityLabel(LedgerRecordsCopy.format("records.filter.category_accessibility", fallback: "%@分类", title))
    }

    private var monthSwitcher: some View {
        VStack(spacing: 12) {
            HStack(spacing: 12) {
                monthStepButton(
                    systemImage: "chevron.left",
                    title: LedgerRecordsCopy.string("records.month.previous", fallback: "上个月"),
                    accessibilityIdentifier: "records-previous-month-button"
                ) {
                    await viewModel.moveMonth(by: -1)
                }

                VStack(alignment: .leading, spacing: 3) {
                    Text(Self.monthFormatter.string(from: viewModel.currentMonth))
                        .font(.system(size: 22, weight: .semibold, design: .rounded))
                        .foregroundStyle(TallyPalette.textPrimary)

                    Text(LedgerRecordsCopy.format("records.month.count", fallback: "%d 笔记录", viewModel.records.count))
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(TallyPalette.textSecondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                monthStepButton(
                    systemImage: "chevron.right",
                    title: LedgerRecordsCopy.string("records.month.next", fallback: "下个月"),
                    accessibilityIdentifier: "records-next-month-button",
                    isEnabled: canMoveForward
                ) {
                    await viewModel.moveMonth(by: 1)
                }
            }

            HStack(spacing: 8) {
                yearStepButton(
                    title: LedgerRecordsCopy.string("records.year.previous", fallback: "上一年"),
                    systemImage: "chevron.left.2",
                    accessibilityIdentifier: "records-previous-year-button"
                ) {
                    await viewModel.moveYear(by: -1)
                }

                Button {
                    Task {
                        await viewModel.moveToCurrentMonth()
                    }
                } label: {
                    Text(LedgerRecordsCopy.string("records.month.current", fallback: "回到本月"))
                        .font(.system(size: 12, weight: .semibold))
                        .frame(maxWidth: .infinity)
                        .frame(height: 34)
                        .foregroundStyle(TallyPalette.textPrimary)
                        .background(Color.white.opacity(0.84), in: Capsule())
                        .overlay(
                            Capsule()
                                .stroke(TallyPalette.line, lineWidth: 1)
                        )
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("records-current-month-button")

                yearStepButton(
                    title: LedgerRecordsCopy.string("records.year.next", fallback: "下一年"),
                    systemImage: "chevron.right.2",
                    accessibilityIdentifier: "records-next-year-button",
                    isEnabled: canMoveYearForward
                ) {
                    await viewModel.moveYear(by: 1)
                }
            }
        }
        .padding(12)
        .background(AppTheme.surfaceWarm.opacity(0.76), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(Color.white.opacity(0.76), lineWidth: 1)
        )
    }

    private var summaryCard: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 8) {
                    Text(LedgerRecordsCopy.string("records.summary.badge", fallback: "本月流水"))
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(TallyPalette.textSecondary)

                    Text(TallyAmountCodec.display(cents: viewModel.monthExpenseCents))
                        .font(.system(size: 38, weight: .semibold, design: .rounded))
                        .foregroundStyle(TallyPalette.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.72)

                    Text(LedgerRecordsCopy.string("records.summary.expense", fallback: "本月支出合计"))
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(TallyPalette.textSecondary)
                }

                Spacer(minLength: 16)

                VStack(alignment: .trailing, spacing: 8) {
                    summaryBadge(
                        title: LedgerRecordsCopy.string("records.summary.income", fallback: "收入"),
                        value: TallyAmountCodec.display(cents: viewModel.monthIncomeCents),
                        tint: TallyPalette.mint,
                        foreground: TallyPalette.success
                    )

                    summaryBadge(
                        title: LedgerRecordsCopy.string("records.summary.net", fallback: "净额"),
                        value: signedNetText,
                        tint: TallyPalette.blueGray,
                        foreground: viewModel.monthNetCents >= 0 ? TallyPalette.success : TallyPalette.danger
                    )
                }
            }
        }
        .padding(24)
        .background(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .fill(Color.white.opacity(0.95))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .stroke(Color.white.opacity(0.78), lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(0.07), radius: 20, x: 0, y: 12)
        .accessibilityIdentifier("records-month-summary-card")
    }

    private var recordGroupsSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            ForEach(recordGroups) { group in
                let isCollapsed = isGroupCollapsed(group)
                let groupIdentifier = groupIdentifier(for: group.date)

                VStack(alignment: .leading, spacing: 10) {
                    Button {
                        toggleGroup(group)
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: isCollapsed ? "chevron.right" : "chevron.down")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundStyle(TallyPalette.textTertiary)
                                .frame(width: 14, height: 14)

                            Text(Self.dayFormatter.string(from: group.date))
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(TallyPalette.textSecondary)

                            Spacer()

                            Text(LedgerRecordsCopy.format("records.group.count", fallback: "%d 笔", group.records.count))
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(TallyPalette.textTertiary)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityElement(children: .combine)
                    .padding(.horizontal, 4)
                    .accessibilityIdentifier("ledger-record-group-toggle-\(groupIdentifier)")
                    .accessibilityLabel(Self.dayFormatter.string(from: group.date))
                    .accessibilityValue(isCollapsed
                        ? LedgerRecordsCopy.string("records.group.collapsed", fallback: "已折叠")
                        : LedgerRecordsCopy.string("records.group.expanded", fallback: "已展开")
                    )

                    VStack(spacing: 10) {
                        ForEach(isCollapsed ? [] : group.records) { record in
                            Button {
                                selectedRecordId = record.id
                            } label: {
                                TallyRecordRow(record: record, category: record.category)
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("ledger-record-row-\(record.id.uuidString)")
                            .accessibilityLabel("\(record.note) \(TallyAmountCodec.signedDisplay(cents: record.amountCents, kind: record.kind))")
                        }
                    }
                    .accessibilityHidden(isCollapsed)
                }
                .id("\(groupIdentifier)-\(isCollapsed ? "collapsed" : "expanded")")
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("ledger-records-list")
    }

    private var filterEmptyState: some View {
        VStack(alignment: .leading, spacing: 14) {
            TallySectionHeader(
                title: LedgerRecordsCopy.string("records.filter.empty.title", fallback: "没有匹配流水"),
                subtitle: LedgerRecordsCopy.string("records.filter.empty.subtitle", fallback: "换个关键词或筛选条件再试。")
            )

            Button {
                searchText = ""
                kindFilter = .all
                selectedCategoryId = nil
                isSearchFocused = false
            } label: {
                Label(LedgerRecordsCopy.string("records.filter.reset", fallback: "重置筛选"), systemImage: "arrow.counterclockwise")
                    .font(.system(size: 15, weight: .semibold))
            }
            .buttonStyle(TallyPrimaryButtonStyle())
            .accessibilityIdentifier("ledger-record-filter-reset-button")
        }
        .tallyCard()
        .accessibilityIdentifier("ledger-records-filter-empty-state")
    }

    private var emptyState: some View {
        VStack(alignment: .leading, spacing: 12) {
            TallySectionHeader(
                title: LedgerRecordsCopy.string("records.empty.title", fallback: "这个月还没有流水"),
                subtitle: LedgerRecordsCopy.string("records.empty.subtitle", fallback: "回到首页记一笔，这里会按日期帮你收好。")
            )
        }
        .tallyCard()
    }

    private func errorState(message: String) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            TallySectionHeader(
                title: LedgerRecordsCopy.string("records.error.title", fallback: "流水暂时没读出来"),
                subtitle: message
            )

            Button(LedgerRecordsCopy.string("records.error.retry", fallback: "重试")) {
                Task {
                    await viewModel.refresh()
                }
            }
            .buttonStyle(TallyPrimaryButtonStyle())
        }
        .tallyCard()
    }

    private func summaryBadge(title: String, value: String, tint: Color, foreground: Color) -> some View {
        VStack(alignment: .trailing, spacing: 4) {
            Text(title)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(TallyPalette.textTertiary)

            Text(value)
                .font(.system(size: 13, weight: .semibold, design: .rounded))
                .foregroundStyle(foreground)
                .lineLimit(1)
                .minimumScaleFactor(0.76)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(tint.opacity(0.78), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private var recordGroups: [LedgerRecordGroup] {
        let calendar = Calendar.tallyDefault
        let grouped = Dictionary(grouping: filteredRecords) { record in
            calendar.startOfDay(for: record.occurredAt)
        }

        return grouped
            .map { LedgerRecordGroup(date: $0.key, records: $0.value.sorted { $0.occurredAt > $1.occurredAt }) }
            .sorted { $0.date > $1.date }
    }

    private var filteredRecords: [LedgerRecord] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)

        return viewModel.records.filter { record in
            if let requiredKind = kindFilter.recordKind, record.kind != requiredKind {
                return false
            }

            if let selectedCategoryId, record.category.id != selectedCategoryId {
                return false
            }

            guard !query.isEmpty else { return true }

            let searchableValues = [
                record.note,
                record.sourceText,
                record.category.localizedName,
                record.kind.title,
                TallyAmountCodec.display(cents: record.amountCents),
                TallyAmountCodec.signedDisplay(cents: record.amountCents, kind: record.kind)
            ]

            return searchableValues.contains { value in
                value.localizedCaseInsensitiveContains(query)
            }
        }
    }

    private var categoryFilterOptions: [Category] {
        let reservedKindTitles = Set(LedgerRecordKindFilter.allCases.map(\.title))
        let compatibleCategories = viewModel.categories.filter { category in
            guard !reservedKindTitles.contains(category.localizedName) else {
                return false
            }

            guard let kind = kindFilter.recordKind else { return true }
            return category.kind == kind
        }

        return compatibleCategories
            .sorted { lhs, rhs in
                if lhs.kind != rhs.kind {
                    return lhs.kind == .expense
                }

                if lhs.sortOrder != rhs.sortOrder {
                    return lhs.sortOrder < rhs.sortOrder
                }

                return lhs.localizedName.localizedStandardCompare(rhs.localizedName) == .orderedAscending
            }
    }

    private var canMoveForward: Bool {
        Calendar.tallyDefault.compare(viewModel.currentMonth, to: Date(), toGranularity: .month) == .orderedAscending
    }

    private var canMoveYearForward: Bool {
        let calendar = Calendar.tallyDefault
        guard let nextYear = calendar.date(byAdding: .year, value: 1, to: viewModel.currentMonth) else {
            return false
        }
        return calendar.compare(nextYear, to: Date(), toGranularity: .month) != .orderedDescending
    }

    private func monthStepButton(
        systemImage: String,
        title: String,
        accessibilityIdentifier: String,
        isEnabled: Bool = true,
        action: @escaping () async -> Void
    ) -> some View {
        Button {
            Task {
                await action()
            }
        } label: {
            Image(systemName: systemImage)
                .font(.system(size: 14, weight: .bold))
                .frame(width: 38, height: 38)
                .background(Color.white.opacity(isEnabled ? 0.9 : 0.46), in: Circle())
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled)
        .foregroundStyle(isEnabled ? TallyPalette.textPrimary : TallyPalette.textTertiary)
        .accessibilityIdentifier(accessibilityIdentifier)
        .accessibilityLabel(title)
    }

    private func yearStepButton(
        title: String,
        systemImage: String,
        accessibilityIdentifier: String,
        isEnabled: Bool = true,
        action: @escaping () async -> Void
    ) -> some View {
        Button {
            Task {
                await action()
            }
        } label: {
            Label(title, systemImage: systemImage)
                .font(.system(size: 12, weight: .semibold))
                .labelStyle(.titleAndIcon)
                .frame(maxWidth: .infinity)
                .frame(height: 34)
                .foregroundStyle(isEnabled ? TallyPalette.textPrimary : TallyPalette.textTertiary)
                .background(Color.white.opacity(isEnabled ? 0.84 : 0.42), in: Capsule())
                .overlay(
                    Capsule()
                        .stroke(TallyPalette.line, lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled)
        .accessibilityIdentifier(accessibilityIdentifier)
    }

    private func toggleGroup(_ group: LedgerRecordGroup) {
        isSearchFocused = false

        let identifier = groupIdentifier(for: group.date)
        var nextIdentifiers = collapsedGroupIdentifiers

        if nextIdentifiers.contains(identifier) {
            nextIdentifiers.remove(identifier)
        } else {
            nextIdentifiers.insert(identifier)
        }

        collapsedGroupIdentifiers = nextIdentifiers
    }

    private func isGroupCollapsed(_ group: LedgerRecordGroup) -> Bool {
        collapsedGroupIdentifiers.contains(groupIdentifier(for: group.date))
    }

    private func resetIncompatibleCategoryFilter() {
        guard let selectedCategoryId else { return }
        guard categoryFilterOptions.contains(where: { $0.id == selectedCategoryId }) else {
            self.selectedCategoryId = nil
            return
        }
    }

    private func scheduleSearchKeyboardDismiss(for query: String) {
        searchFocusDismissTask?.cancel()
        guard !query.isEmpty else { return }

        let delay: UInt64 = AppRuntime.isUITesting ? 120_000_000 : 800_000_000
        searchFocusDismissTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: delay)
            guard !Task.isCancelled, searchText == query else { return }
            isSearchFocused = false
        }
    }

    private func groupIdentifier(for date: Date) -> String {
        Self.groupIdentifierFormatter.string(from: date)
    }

    private var signedNetText: String {
        let cents = abs(viewModel.monthNetCents)
        let display = TallyAmountCodec.display(cents: cents)
        return viewModel.monthNetCents >= 0 ? "+\(display)" : "-\(display)"
    }

    private static let monthFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = .autoupdatingCurrent
        formatter.setLocalizedDateFormatFromTemplate("yMMMM")
        return formatter
    }()

    private static let dayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = .autoupdatingCurrent
        formatter.setLocalizedDateFormatFromTemplate("M月d日 EEEE")
        return formatter
    }()

    private static let groupIdentifierFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.calendar = .tallyDefault
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyyMMdd"
        return formatter
    }()
}

private struct LedgerRecordGroup: Identifiable {
    let date: Date
    let records: [LedgerRecord]

    var id: Date { date }
}

private enum LedgerRecordKindFilter: String, CaseIterable, Identifiable {
    case all
    case expense
    case income

    var id: String { rawValue }

    var title: String {
        switch self {
        case .all:
            return LedgerRecordsCopy.string("records.filter.all", fallback: "全部")
        case .expense:
            return LedgerRecordsCopy.string("records.filter.expense", fallback: "支出")
        case .income:
            return LedgerRecordsCopy.string("records.filter.income", fallback: "收入")
        }
    }

    var recordKind: RecordKind? {
        switch self {
        case .all:
            return nil
        case .expense:
            return .expense
        case .income:
            return .income
        }
    }
}

private struct RecordSheetItem: Identifiable {
    let id: UUID
}

private enum LedgerRecordsCopy {
    static func string(_ key: String, fallback: String) -> String {
        L10n.string(key, fallback: fallback)
    }

    static func format(_ key: String, fallback: String, _ arguments: CVarArg...) -> String {
        let template = string(key, fallback: fallback)
        return String(format: template, locale: .autoupdatingCurrent, arguments: arguments)
    }
}

private enum HomeCopy {
    static func string(_ key: String, fallback: String) -> String {
        L10n.string(key, fallback: fallback)
    }

    static func format(_ key: String, fallback: String, _ arguments: CVarArg...) -> String {
        let template = string(key, fallback: fallback)
        return String(format: template, locale: .autoupdatingCurrent, arguments: arguments)
    }
}
