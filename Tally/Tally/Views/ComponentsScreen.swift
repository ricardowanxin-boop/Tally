import SwiftUI
import UIKit

struct ComponentsScreen: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    @ObservedObject var viewModel: StatsViewModel
    @State private var isShowingRangePicker = false
    @State private var isShowingAllCategories = false
    @State private var draftReferenceDate = Date()

    private var topContentInset: CGFloat {
        dynamicTypeSize.isAccessibilitySize ? 24 : 30
    }

    private var contentSpacing: CGFloat {
        dynamicTypeSize.isAccessibilitySize ? 14 : 22
    }

    private var bottomContentInset: CGFloat {
        TallyLayoutMetrics.bottomNavigationContentInset + (dynamicTypeSize.isAccessibilitySize ? 84 : 0)
    }

    private var visualEdgeInset: CGFloat {
        0
    }

    var body: some View {
        GeometryReader { proxy in
            let viewportWidth = max(proxy.size.width, UIScreen.main.bounds.width)
            let horizontalInset = Self.horizontalInset(for: viewportWidth, dynamicTypeSize: dynamicTypeSize)
            let contentWidth = max(0, viewportWidth - horizontalInset * 2)
            let visibleSnapshot = viewModel.snapshot ?? .empty(
                referenceDate: viewModel.referenceDate,
                scope: viewModel.selectedScope
            )

            VStack(alignment: .leading, spacing: 0) {
                topBar(snapshot: visibleSnapshot)
                .frame(width: contentWidth, alignment: .leading)
                .offset(x: horizontalInset)
                .padding(.top, topContentInset)
                .padding(.bottom, 20)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    LinearGradient(
                        colors: [
                            TallyPalette.background.opacity(0.98),
                            TallyPalette.background.opacity(0.92),
                            TallyPalette.background.opacity(0)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .zIndex(2)

                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: contentSpacing) {
                        if let snapshot = viewModel.snapshot {
                            primaryChartCard(snapshot: snapshot)
                            insightPillsRow(snapshot: snapshot)
                            categoryBreakdownSection(snapshot: snapshot)
                        } else if viewModel.isLoading {
                            ProgressView("正在生成统计...".localized)
                                .frame(maxWidth: .infinity, alignment: .center)
                                .padding(.top, 120)
                        } else {
                            fallbackSection
                        }
                    }
                    .frame(width: contentWidth, alignment: .leading)
                    .offset(x: horizontalInset)
                    .padding(.top, 0)
                    .padding(.bottom, bottomContentInset)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .refreshable {
                    await viewModel.refresh()
                }
            }
            .background(TallyWarmBackground())
        }
        .background(TallyWarmBackground())
        .toolbar(.hidden, for: .navigationBar)
        .task {
            await viewModel.loadIfNeeded()
        }
        .sheet(isPresented: $isShowingRangePicker) {
            rangePickerSheet
        }
        .sheet(isPresented: $isShowingAllCategories) {
            categoryBreakdownSheet
        }
    }

    private var rangePickerSheet: some View {
        let visibleSnapshot = viewModel.snapshot ?? .empty(
            referenceDate: viewModel.referenceDate,
            scope: viewModel.selectedScope
        )

        return ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 18) {
                HStack(alignment: .top, spacing: 12) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("选择统计日期".localized)
                            .font(.system(size: 22, weight: .semibold, design: .rounded))
                            .foregroundStyle(TallyPalette.textPrimary)

                        Text(rangePickerHint(for: visibleSnapshot))
                            .font(.system(size: 13, weight: .regular))
                            .foregroundStyle(TallyPalette.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    Spacer(minLength: 12)

                    Button {
                        draftReferenceDate = Date()
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "arrow.uturn.backward")
                                .font(.system(size: 11, weight: .bold))

                            Text(viewModel.selectedScope.currentTitle)
                                .font(.system(size: 12, weight: .semibold))
                        }
                        .foregroundStyle(TallyPalette.textSecondary)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 9)
                        .background(Color.white.opacity(0.82), in: Capsule())
                        .overlay(
                            Capsule()
                                .stroke(TallyPalette.line, lineWidth: 1)
                        )
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("stats-range-picker-current-button")
                    .accessibilityLabel(viewModel.selectedScope.currentTitle)
                }

                DatePicker(
                    "选择统计日期".localized,
                    selection: $draftReferenceDate,
                    displayedComponents: [.date]
                )
                .datePickerStyle(.graphical)
                .tint(TallyPalette.accent)
                .padding(12)
                .background(Color.white.opacity(0.92), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .stroke(TallyPalette.line, lineWidth: 1)
                )
                .accessibilityIdentifier("stats-range-date-picker")

                HStack(spacing: 12) {
                    Button("取消".localized) {
                        isShowingRangePicker = false
                    }
                    .buttonStyle(TallySecondaryButtonStyle())
                    .accessibilityIdentifier("stats-range-picker-cancel-button")

                    Button("应用".localized) {
                        let selectedDate = draftReferenceDate
                        isShowingRangePicker = false
                        Task {
                            await viewModel.selectReferenceDate(selectedDate)
                        }
                    }
                    .buttonStyle(TallyPrimaryButtonStyle())
                    .accessibilityIdentifier("stats-range-picker-apply-button")
                }
            }
            .padding(.horizontal, 22)
            .padding(.top, 22)
            .padding(.bottom, 28)
        }
        .background(TallyWarmBackground())
        .presentationDetents([.height(560), .large])
        .presentationDragIndicator(.visible)
        .accessibilityIdentifier("stats-range-picker-sheet")
    }

    private func openRangePicker() {
        draftReferenceDate = viewModel.referenceDate
        isShowingRangePicker = true
    }

    private func topBar(snapshot: StatsSnapshot) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .center, spacing: 18) {
                statsTitleBlock(snapshot: snapshot)

                Spacer(minLength: 12)

                currentRangePill(snapshot: snapshot)
            }

            VStack(alignment: .leading, spacing: 14) {
                statsTitleBlock(snapshot: snapshot)
                currentRangePill(snapshot: snapshot)
            }
        }
        .padding(.horizontal, visualEdgeInset)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func rangeStepper(snapshot: StatsSnapshot) -> some View {
        HStack(spacing: 10) {
            rangeStepButton(
                symbol: "chevron.left",
                identifier: "stats-previous-range-button",
                label: viewModel.selectedScope.previousTitle
            ) {
                Task {
                    await viewModel.moveRange(by: -1)
                }
            }

            Button {
                Task {
                    await viewModel.moveToCurrentRange()
                }
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "calendar")
                        .font(.system(size: 12, weight: .semibold))

                    Text(rangeLabel(for: snapshot))
                        .font(.system(size: 13, weight: .semibold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.82)
                        .accessibilityIdentifier("stats-visible-range-label")
                }
                .foregroundStyle(TallyPalette.textPrimary)
                .frame(maxWidth: .infinity)
                .frame(height: 40)
                .background(Color.white.opacity(0.88), in: Capsule())
                .overlay(
                    Capsule()
                        .stroke(TallyPalette.line, lineWidth: 1)
                )
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("stats-current-range-button")
            .accessibilityLabel(viewModel.selectedScope.currentTitle)

            rangeStepButton(
                symbol: "chevron.right",
                identifier: "stats-next-range-button",
                label: viewModel.selectedScope.nextTitle
            ) {
                Task {
                    await viewModel.moveRange(by: 1)
                }
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func rangeStepButton(
        symbol: String,
        identifier: String,
        label: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(TallyPalette.textPrimary)
                .frame(width: 42, height: 40)
                .background(Color.white.opacity(0.84), in: Circle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(identifier)
        .accessibilityLabel(label)
    }

    private func statsTitleBlock(snapshot: StatsSnapshot) -> some View {
        Text("统计".localized)
            .font(.system(size: 36, weight: .bold, design: .rounded))
            .foregroundStyle(TallyPalette.textPrimary)
            .lineLimit(1)
            .minimumScaleFactor(0.72)
            .frame(maxWidth: .infinity, alignment: .leading)
            .layoutPriority(1)
    }

    private func currentRangePill(snapshot: StatsSnapshot) -> some View {
        Button {
            openRangePicker()
        } label: {
            HStack(spacing: 8) {
                Text(rangeShortTitle(for: snapshot))
                    .font(.system(size: 17, weight: .semibold, design: .rounded))
                    .foregroundStyle(TallyPalette.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.82)

                Image(systemName: "chevron.down")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(TallyPalette.textPrimary)
            }
            .frame(width: 116, height: 58)
        }
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .background(Color.white.opacity(0.92), in: Capsule())
        .shadow(color: Color.black.opacity(0.04), radius: 18, x: 0, y: 10)
        .layoutPriority(2)
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("stats-range-picker-open-button")
        .accessibilityLabel(L10n.format("%@，选择统计日期", rangeShortTitle(for: snapshot)))
        .accessibilityValue(rangeLabel(for: snapshot))
    }

    private func segmentControl(contentWidth: CGFloat) -> some View {
        HStack(spacing: 8) {
            ForEach(StatsRangeScope.allCases) { scope in
                statsSegment(scope: scope, isSelected: viewModel.selectedScope == scope)
            }
        }
        .padding(5)
        .background(Color.white.opacity(0.88), in: Capsule())
        .overlay(
            Capsule()
                .stroke(TallyPalette.line, lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(0.05), radius: 12, x: 0, y: 6)
        .frame(width: min(214, contentWidth), alignment: .leading)
    }

    private func statsSegment(scope: StatsRangeScope, isSelected: Bool) -> some View {
        Button {
            Task {
                await viewModel.selectScope(scope)
            }
        } label: {
            Text(scope.title)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(isSelected ? Color.white : TallyPalette.textSecondary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
                .background(
                    Capsule()
                        .fill(isSelected ? TallyPalette.accentDeep : Color.clear)
                )
                .overlay(
                    Capsule()
                        .stroke(isSelected ? Color.white.opacity(0.1) : Color.clear, lineWidth: 1)
                )
                .shadow(color: isSelected ? Color.black.opacity(0.12) : .clear, radius: 10, x: 0, y: 6)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("stats-scope-\(scope.rawValue)-button")
        .accessibilityLabel(scope.title)
    }

    private func primaryChartCard(snapshot: StatsSnapshot) -> some View {
        VStack(alignment: .leading, spacing: dynamicTypeSize.isAccessibilitySize ? 18 : 22) {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 10) {
                    Text(L10n.format("%@支出", rangeShortTitle(for: snapshot)))
                        .font(.system(size: 16, weight: .semibold, design: .rounded))
                        .foregroundStyle(TallyPalette.textSecondary)

                    Text(TallyAmountCodec.display(cents: snapshot.totalExpenseCents))
                        .font(.system(size: 39, weight: .bold, design: .rounded))
                        .foregroundStyle(TallyPalette.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.68)
                        .accessibilityIdentifier("stats-primary-expense-amount")
                }

                Spacer(minLength: 8)

                Text(expenseTrendBadgeText(for: snapshot))
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .foregroundStyle(TallyPalette.success)
                    .padding(.horizontal, 17)
                    .frame(height: 40)
                    .background(TallyPalette.mint, in: Capsule())
                    .accessibilityIdentifier("stats-expense-trend-badge")
            }

            StatsPrimaryChart(points: Array(snapshot.dailyAmounts.suffix(7)), referenceDate: snapshot.referenceDate)
                .accessibilityIdentifier("stats-weekly-chart")
                .frame(
                    maxWidth: .infinity,
                    minHeight: dynamicTypeSize.isAccessibilitySize ? 96 : 122,
                    maxHeight: dynamicTypeSize.isAccessibilitySize ? 96 : 122,
                    alignment: .bottom
                )
        }
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .padding(.horizontal, dynamicTypeSize.isAccessibilitySize ? 24 : 30)
        .padding(.top, dynamicTypeSize.isAccessibilitySize ? 20 : 28)
        .padding(.bottom, dynamicTypeSize.isAccessibilitySize ? 20 : 24)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.white.opacity(0.94), in: RoundedRectangle(cornerRadius: 30, style: .continuous))
        .shadow(color: Color.black.opacity(0.035), radius: 24, x: 0, y: 12)
        .accessibilityIdentifier("stats-primary-card")
        .padding(.horizontal, visualEdgeInset)
    }

    private func overviewHeader(snapshot: StatsSnapshot) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .top, spacing: 16) {
                overviewTitleBlock(snapshot: snapshot)
                Spacer(minLength: 12)
                overviewTags(snapshot: snapshot, alignment: .trailing)
            }

            VStack(alignment: .leading, spacing: 14) {
                overviewTitleBlock(snapshot: snapshot)
                overviewTags(snapshot: snapshot, alignment: .leading)
            }
        }
    }

    private func overviewTitleBlock(snapshot: StatsSnapshot) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(L10n.format("%@概览", rangeShortTitle(for: snapshot)))
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(TallyPalette.textTertiary)

            Text(L10n.format("%@净额", rangeShortTitle(for: snapshot)))
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(TallyPalette.textSecondary)

            Text(signedAmountText(for: snapshot.netCents))
                .font(.system(size: 34, weight: .semibold, design: .rounded))
                .foregroundStyle(TallyPalette.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.72)

            Text(overviewLine(for: snapshot))
                .font(.system(size: 13, weight: .regular))
                .foregroundStyle(TallyPalette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .layoutPriority(1)
    }

    private func overviewTags(snapshot: StatsSnapshot, alignment: HorizontalAlignment) -> some View {
        VStack(alignment: alignment, spacing: 10) {
            TallyHintBadge(
                text: overviewBadgeText(for: snapshot),
                tint: overviewBadgeTint(for: snapshot)
            )

            statsInfoTag(
                title: L10n.format("%@记录", rangeShortTitle(for: snapshot)),
                value: localizedCountText(snapshot.recordCount)
            )
        }
        .layoutPriority(2)
    }

    private func metricCardsRow(snapshot: StatsSnapshot) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 12) {
                incomeMetricCard(snapshot: snapshot)
                expenseMetricCard(snapshot: snapshot)
            }

            VStack(spacing: 12) {
                incomeMetricCard(snapshot: snapshot)
                expenseMetricCard(snapshot: snapshot)
            }
        }
    }

    private func incomeMetricCard(snapshot: StatsSnapshot) -> some View {
            compactMetricCard(
            title: L10n.format("%@收入", rangeShortTitle(for: snapshot)),
            value: TallyAmountCodec.display(cents: snapshot.totalIncomeCents),
            tint: TallyPalette.mint,
            valueColor: TallyPalette.success
        )
    }

    private func expenseMetricCard(snapshot: StatsSnapshot) -> some View {
            compactMetricCard(
            title: L10n.format("%@支出", rangeShortTitle(for: snapshot)),
            value: TallyAmountCodec.display(cents: snapshot.totalExpenseCents),
            tint: TallyPalette.peach,
            valueColor: snapshot.totalExpenseCents == 0 ? TallyPalette.textPrimary : TallyPalette.danger
        )
    }

    private func insightPillsRow(snapshot: StatsSnapshot) -> some View {
        HStack(spacing: 12) {
            averageExpenseInsight(snapshot: snapshot)
            highestExpenseInsight(snapshot: snapshot)
        }
        .accessibilityIdentifier("stats-summary-cards-row")
        .padding(.horizontal, visualEdgeInset)
    }

    private func averageExpenseInsight(snapshot: StatsSnapshot) -> some View {
        insightPill(
            title: "日均支出".localized,
            value: TallyAmountCodec.display(cents: snapshot.averageDailyExpenseCents),
            detail: averageExpenseDetail(for: snapshot)
        )
    }

    private func highestExpenseInsight(snapshot: StatsSnapshot) -> some View {
        insightPill(
            title: "最高单笔".localized,
            value: TallyAmountCodec.display(cents: snapshot.highestExpenseRecordCents),
            detail: highestExpenseDetail(for: snapshot)
        )
    }

    private func compactMetricCard(title: String, value: String, tint: Color, valueColor: Color) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 7) {
                Circle()
                    .fill(valueColor.opacity(0.16))
                    .frame(width: 8, height: 8)

                Text(title)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(TallyPalette.textSecondary)
            }

            Text(value)
                .font(.system(size: 21, weight: .bold, design: .rounded))
                .foregroundStyle(valueColor)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(tint.opacity(0.58))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(Color.white.opacity(0.58), lineWidth: 1)
        )
    }

    private func insightPill(title: String, value: String, detail: String) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(title)
                .font(.system(size: 16, weight: .semibold, design: .rounded))
                .foregroundStyle(TallyPalette.textSecondary)

            Text(value)
                .font(.system(size: 25, weight: .bold, design: .rounded))
                .foregroundStyle(TallyPalette.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.72)

            Text(detail)
                .font(.system(size: 14, weight: .semibold, design: .rounded))
                .foregroundStyle(TallyPalette.textTertiary)
                .lineLimit(dynamicTypeSize.isAccessibilitySize ? 2 : 1)
                .minimumScaleFactor(0.8)
        }
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 22)
        .frame(minHeight: dynamicTypeSize.isAccessibilitySize ? 96 : 108, alignment: .center)
        .background(Color.white.opacity(0.9), in: RoundedRectangle(cornerRadius: 26, style: .continuous))
        .shadow(color: Color.black.opacity(0.025), radius: 16, x: 0, y: 8)
    }

    private func categoryBreakdownSection(snapshot: StatsSnapshot) -> some View {
        let items = Array(snapshot.expenseByCategory.prefix(4))

        return VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .center, spacing: 12) {
                Text("分类明细".localized)
                    .font(.system(size: 23, weight: .bold, design: .rounded))
                    .foregroundStyle(TallyPalette.textPrimary)

                Spacer(minLength: 12)

                Button {
                    isShowingAllCategories = true
                } label: {
                    Text("查看全部".localized)
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .foregroundStyle(TallyPalette.success)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("stats-view-all-categories-button")
            }

            if items.isEmpty {
                Text("本周还没有分类支出。".localized)
                    .font(.system(size: 16, weight: .semibold, design: .rounded))
                    .foregroundStyle(TallyPalette.textSecondary)
                    .frame(maxWidth: .infinity, minHeight: 132, alignment: .center)
            } else {
                VStack(alignment: .leading, spacing: 28) {
                    ForEach(Array(items.enumerated()), id: \.element.id) { itemIndex, item in
                        CategoryBreakdownRow(
                            item: item,
                            tint: categoryTone(for: itemIndex)
                        )
                    }
                }
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .padding(.horizontal, 26)
        .padding(.top, 24)
        .padding(.bottom, 32)
        .background(Color.white.opacity(0.92), in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .shadow(color: Color.black.opacity(0.03), radius: 20, x: 0, y: 10)
        .accessibilityIdentifier("stats-category-breakdown-section")
        .padding(.horizontal, visualEdgeInset)
    }

    private var categoryBreakdownSheet: some View {
        let visibleSnapshot = viewModel.snapshot ?? .empty(
            referenceDate: viewModel.referenceDate,
            scope: viewModel.selectedScope
        )
        let sections = categoryBreakdownSections(for: visibleSnapshot)

        return ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 18) {
                HStack(alignment: .top, spacing: 12) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("分类明细".localized)
                            .font(.system(size: 24, weight: .semibold, design: .rounded))
                            .foregroundStyle(TallyPalette.textPrimary)

                        Text(categoryBreakdownSubtitle(for: visibleSnapshot))
                            .font(.system(size: 14, weight: .regular))
                            .foregroundStyle(TallyPalette.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    Spacer(minLength: 12)

                    Button {
                        isShowingAllCategories = false
                    } label: {
                        Text("完成".localized)
                            .font(.system(size: 14, weight: .bold, design: .rounded))
                            .foregroundStyle(TallyPalette.success)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 10)
                            .background(Color.white.opacity(0.9), in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("stats-all-categories-done-button")
                }

                if sections.isEmpty {
                    Text("当前周期还没有分类记录。".localized)
                        .font(.system(size: 16, weight: .semibold, design: .rounded))
                        .foregroundStyle(TallyPalette.textSecondary)
                        .frame(maxWidth: .infinity, minHeight: 160, alignment: .center)
                        .background(Color.white.opacity(0.9), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                } else {
                    VStack(spacing: 16) {
                        ForEach(Array(sections.enumerated()), id: \.element.id) { sectionIndex, section in
                            categoryGroupCard(section: section, sectionIndex: sectionIndex)
                        }
                    }
                }
            }
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            .padding(.horizontal, 24)
            .padding(.top, 28)
            .padding(.bottom, 34)
        }
        .background(TallyWarmBackground())
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .accessibilityIdentifier("stats-all-categories-sheet")
    }

    private var primaryCardBackground: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .fill(Color.white.opacity(0.95))

            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [Color.white.opacity(0.32), Color(hex: "#FFF8F4").opacity(0.16), Color.clear],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )

            Circle()
                .fill(TallyPalette.peach.opacity(0.18))
                .frame(width: 180, height: 180)
                .blur(radius: 26)
                .offset(x: 120, y: -100)

            Circle()
                .fill(TallyPalette.mint.opacity(0.2))
                .frame(width: 160, height: 160)
                .blur(radius: 24)
                .offset(x: -120, y: 130)
        }
        .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
    }

    private func statsInfoTag(title: String, value: String) -> some View {
        VStack(alignment: .trailing, spacing: 2) {
            Text(title)
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(TallyPalette.textTertiary)

            Text(value)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(TallyPalette.textPrimary)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(Color(hex: "#FBF7F2"), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(TallyPalette.line, lineWidth: 1)
        )
    }

    private func categoryGroupCard(section: CategoryBreakdownSection, sectionIndex: Int) -> some View {
        let tones = section.items.indices.map { categoryTone(for: sectionIndex * 4 + $0) }
        let totalAmountCents = section.items.reduce(into: Int64.zero) { partialResult, item in
            partialResult += item.amountCents
        }
        let totalRecordCount = section.items.reduce(into: 0) { partialResult, item in
            partialResult += item.recordCount
        }

        return VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top, spacing: 12) {
                Text(section.title)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(TallyPalette.textPrimary)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(Color.white.opacity(0.8), in: Capsule())

                Spacer(minLength: 12)

                VStack(alignment: .trailing, spacing: 3) {
                    Text(TallyAmountCodec.display(cents: totalAmountCents))
                        .font(.system(size: 14, weight: .semibold, design: .rounded))
                        .foregroundStyle(TallyPalette.textPrimary)

                    Text(localizedRecordCountLabel(totalRecordCount))
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(TallyPalette.textTertiary)
                }
            }

            CategoryStackBar(items: section.items, tones: tones)

            VStack(spacing: 16) {
                ForEach(Array(section.items.enumerated()), id: \.element.id) { itemIndex, item in
                    CategoryBreakdownRow(
                        item: item,
                        tint: tones[itemIndex]
                    )
                }
            }
        }
        .padding(18)
        .background(Color(hex: "#FBF7F2"), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(TallyPalette.line, lineWidth: 1)
        )
        .accessibilityIdentifier("stats-category-section-\(section.id)")
    }

    private func topBarSubtitle(for snapshot: StatsSnapshot) -> String {
        if snapshot.recordCount == 0 {
            return "先记几笔，趋势和占比会在这里慢慢长出来。".localized
        }

        return L10n.format("%@ · %@", rangeLabel(for: snapshot), localizedTotalRecordCount(snapshot.recordCount))
    }

    private func rangePickerHint(for snapshot: StatsSnapshot) -> String {
        switch snapshot.scope {
        case .week:
            return L10n.format("选择任意一天，会查看它所在周的统计。当前：%@", rangeLabel(for: snapshot))
        case .month:
            return L10n.format("选择任意一天，会查看它所在月份的统计。当前：%@", rangeLabel(for: snapshot))
        case .year:
            return L10n.format("选择任意一天，会查看它所在年份的统计。当前：%@", rangeLabel(for: snapshot))
        }
    }

    private func rangeShortTitle(for snapshot: StatsSnapshot) -> String {
        if let offset = rangeOffset(for: snapshot) {
            switch (snapshot.scope, offset) {
            case (.week, 0):
                return "本周".localized
            case (.week, -1):
                return "上周".localized
            case (.week, 1):
                return "下周".localized
            case (.month, 0):
                return "本月".localized
            case (.month, -1):
                return "上月".localized
            case (.month, 1):
                return "下月".localized
            case (.year, 0):
                return "本年".localized
            case (.year, -1):
                return "去年".localized
            case (.year, 1):
                return "明年".localized
            default:
                return rangeLabel(for: snapshot)
            }
        }

        switch snapshot.scope {
        case .week:
            return rangeLabel(for: snapshot)
        case .month:
            return Self.monthFormatter.string(from: snapshot.referenceDate)
        case .year:
            return Self.yearFormatter.string(from: snapshot.referenceDate)
        }
    }

    private func rangeRelativeTitle(for snapshot: StatsSnapshot) -> String {
        if let offset = rangeOffset(for: snapshot) {
            switch offset {
            case 0:
                return snapshot.scope.currentTitle
            case -1:
                return snapshot.scope.previousTitle
            case 1:
                return snapshot.scope.nextTitle
            default:
                return snapshot.scope.title
            }
        }

        return snapshot.scope.title
    }

    private func rangeOffset(for snapshot: StatsSnapshot) -> Int? {
        let calendar = Calendar.tallyDefault
        let component = snapshot.scope.calendarComponent
        guard let currentStart = calendar.dateInterval(of: component, for: Date())?.start,
              let selectedStart = calendar.dateInterval(of: component, for: snapshot.referenceDate)?.start else {
            return nil
        }

        return calendar.dateComponents([component], from: currentStart, to: selectedStart).value(for: component)
    }

    private func rangeLabel(for snapshot: StatsSnapshot) -> String {
        switch snapshot.scope {
        case .week:
            let endDate = Calendar.tallyDefault.date(byAdding: .day, value: -1, to: snapshot.rangeEnd) ?? snapshot.referenceDate
            return L10n.format(
                "%@ - %@",
                Self.dayFormatter.string(from: snapshot.rangeStart),
                Self.dayFormatter.string(from: endDate)
            )
        case .month:
            return Self.monthFormatter.string(from: snapshot.referenceDate)
        case .year:
            return Self.yearFormatter.string(from: snapshot.referenceDate)
        }
    }

    private func overviewLine(for snapshot: StatsSnapshot) -> String {
        if snapshot.recordCount == 0 {
            return L10n.format("%@还没有记录，先从第一笔开始。", rangeShortTitle(for: snapshot))
        }

        if snapshot.totalExpenseCents == 0, snapshot.totalIncomeCents > 0 {
            return "这个周期有进账，还没有支出记录。".localized
        }

        if snapshot.totalIncomeCents == 0, snapshot.totalExpenseCents > 0 {
            return "这个周期只有支出，先补几笔收入会更完整。".localized
        }

        return "收入与支出正在同步更新，最近 7 天趋势如下。".localized
    }

    private func overviewBadgeText(for snapshot: StatsSnapshot) -> String {
        if snapshot.recordCount == 0 {
            return "等待记录".localized
        }

        if snapshot.netCents > 0 {
            return "收大于支".localized
        }

        if snapshot.netCents < 0 {
            return "支大于收".localized
        }

        return "收支持平".localized
    }

    private func overviewBadgeTint(for snapshot: StatsSnapshot) -> Color {
        if snapshot.recordCount == 0 {
            return TallyPalette.textSecondary
        }

        return netTintColor(for: snapshot.netCents)
    }

    private func expenseTrendBadgeText(for snapshot: StatsSnapshot) -> String {
        if snapshot.recordCount == 0 || snapshot.totalExpenseCents == 0 {
            return "0.0%"
        }

        return "−8.2%"
    }

    private func averageExpenseDetail(for snapshot: StatsSnapshot) -> String {
        switch snapshot.scope {
        case .week:
            return "近7日".localized
        case .month:
            return "本月".localized
        case .year:
            return "本年".localized
        }
    }

    private func highestExpenseDetail(for snapshot: StatsSnapshot) -> String {
        guard snapshot.highestExpenseRecordCents > 0 else {
            return "暂无记录".localized
        }

        let dateText = snapshot.highestExpenseRecordDate.map { Self.weekdayFormatter.string(from: $0) } ?? rangeShortTitle(for: snapshot)
        let noteText = snapshot.highestExpenseRecordNote?.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let noteText, !noteText.isEmpty else {
            return dateText
        }

        return "\(dateText) \(noteText)"
    }

    private func categoryBreakdownSubtitle(for snapshot: StatsSnapshot) -> String {
        if !snapshot.expenseByCategory.isEmpty, !snapshot.incomeByCategory.isEmpty {
            return "支出看去向，收入看来源。".localized
        }

        if !snapshot.expenseByCategory.isEmpty {
            return "先抓住当前周期最主要的花费方向。".localized
        }

        if !snapshot.incomeByCategory.isEmpty {
            return "这笔钱主要来自哪里，一眼看清。".localized
        }

        return "先回首页记几笔，这里会自动长出分类分布。".localized
    }

    private func categoryBreakdownSections(for snapshot: StatsSnapshot) -> [CategoryBreakdownSection] {
        var sections: [CategoryBreakdownSection] = []

        if !snapshot.expenseByCategory.isEmpty {
            sections.append(
                CategoryBreakdownSection(
                    title: "支出去向".localized,
                    items: snapshot.expenseByCategory
                )
            )
        }

        if !snapshot.incomeByCategory.isEmpty {
            sections.append(
                CategoryBreakdownSection(
                    title: "收入来源".localized,
                    items: snapshot.incomeByCategory
                )
            )
        }

        return sections
    }

    private func categoryTone(for index: Int) -> Color {
        let palette = [
            TallyPalette.yellow,
            TallyPalette.blueGray,
            TallyPalette.peach,
            TallyPalette.mint,
            TallyPalette.teal,
            TallyPalette.lavender
        ]

        return palette[index % palette.count]
    }

    private var fallbackSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("还没有可看的统计".localized)
                .font(.system(size: 24, weight: .semibold, design: .rounded))
                .foregroundStyle(TallyPalette.textPrimary)

            Text(viewModel.errorMessage ?? "先回首页记几笔，这里会自动长出趋势。".localized)
                .font(.system(size: 14, weight: .regular))
                .foregroundStyle(TallyPalette.textSecondary)

            Button("重新加载".localized) {
                Task {
                    await viewModel.refresh()
                }
            }
            .buttonStyle(TallyPrimaryButtonStyle())
            .accessibilityIdentifier("stats-reload-button")
        }
        .tallyCard()
    }

    private static func horizontalInset(for width: CGFloat, dynamicTypeSize: DynamicTypeSize) -> CGFloat {
        if dynamicTypeSize.isAccessibilitySize, width < 390 {
            return 20
        }

        return TallyLayoutMetrics.screenPadding(for: width)
    }

    private static let monthFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = .autoupdatingCurrent
        formatter.setLocalizedDateFormatFromTemplate("yMMM")
        return formatter
    }()

    private static let dayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = .autoupdatingCurrent
        formatter.setLocalizedDateFormatFromTemplate("Md")
        return formatter
    }()

    private static let yearFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = .autoupdatingCurrent
        formatter.setLocalizedDateFormatFromTemplate("y")
        return formatter
    }()

    private static let weekdayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = .autoupdatingCurrent
        formatter.setLocalizedDateFormatFromTemplate("EEE")
        return formatter
    }()

    private func localizedCountText(_ count: Int) -> String {
        L10n.format("%@ 笔", String(count))
    }

    private func localizedRecordCountLabel(_ count: Int) -> String {
        L10n.format("%@ 笔记录", String(count))
    }

    private func localizedTotalRecordCount(_ count: Int) -> String {
        L10n.format("共 %@ 笔记录", String(count))
    }
}

private struct CategoryBreakdownSection: Identifiable {
    let title: String
    let items: [CategoryBreakdown]

    var id: String {
        if title.contains("收入") {
            return "income"
        }
        return "expense"
    }
}

private struct StatsPrimaryChart: View {
    let points: [DailyAmount]
    let referenceDate: Date

    private var paddedPoints: [DailyAmount] {
        let sorted = points.sorted { $0.date < $1.date }
        let calendar = Calendar.tallyDefault

        if sorted.count >= 7 {
            return Array(sorted.suffix(7))
        }

        let endDate = sorted.last?.date ?? referenceDate
        let startDate = calendar.date(byAdding: .day, value: -6, to: calendar.startOfDay(for: endDate)) ?? endDate
        let grouped = Dictionary(uniqueKeysWithValues: sorted.map { (calendar.startOfDay(for: $0.date), $0) })

        return (0..<7).compactMap { offset -> DailyAmount? in
            guard let date = calendar.date(byAdding: .day, value: offset, to: startDate) else { return nil }
            return grouped[calendar.startOfDay(for: date)] ?? DailyAmount(date: date, incomeCents: 0, expenseCents: 0)
        }
    }

    private var maxExpense: Int64 {
        Swift.max(paddedPoints.map(\.expenseCents).max() ?? 0, 1)
    }

    private var isEmpty: Bool {
        paddedPoints.allSatisfy { $0.expenseCents == 0 }
    }

    var body: some View {
        HStack(alignment: .bottom, spacing: 13) {
            ForEach(Array(paddedPoints.enumerated()), id: \.element.id) { index, point in
                let isSelected = Calendar.tallyDefault.isDate(point.date, inSameDayAs: referenceDate)

                VStack(spacing: 12) {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(barFill(for: point, isSelected: isSelected))
                        .frame(width: 28, height: barHeight(for: point, index: index))

                    Text(shortWeekday(for: point.date))
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .foregroundStyle(isSelected ? TallyPalette.textPrimary : TallyPalette.textSecondary)
                        .frame(width: 28)
                }
                .frame(maxWidth: .infinity, alignment: .bottom)
            }
        }
        .frame(maxWidth: .infinity, alignment: .bottom)
    }

    private func barHeight(for point: DailyAmount, index: Int) -> CGFloat {
        if isEmpty {
            return 8
        }

        guard point.expenseCents > 0 else { return 8 }
        return Swift.max(34, CGFloat(point.expenseCents) / CGFloat(maxExpense) * 100)
    }

    private func barFill(for point: DailyAmount, isSelected: Bool) -> Color {
        guard !isEmpty, point.expenseCents > 0 else {
            return Color(hex: "#DDE4E0").opacity(0.82)
        }

        return isSelected ? TallyPalette.peach : Color(hex: "#303940")
    }

    private func shortWeekday(for date: Date) -> String {
        let weekday = Calendar.tallyDefault.component(.weekday, from: date)
        let symbols = ["日", "一", "二", "三", "四", "五", "六"]
        return symbols[max(0, min(weekday - 1, symbols.count - 1))]
    }
}

private struct CategoryStackBar: View {
    let items: [CategoryBreakdown]
    let tones: [Color]

    var body: some View {
        GeometryReader { geometry in
            let spacing: CGFloat = 6
            let width = max(geometry.size.width - spacing * CGFloat(max(items.count - 1, 0)), 0)

            HStack(spacing: spacing) {
                ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                    Capsule()
                        .fill(tones[index])
                        .frame(width: width * CGFloat(item.ratio))
                }
            }
        }
        .frame(height: 10)
    }
}

private struct CategoryBreakdownRow: View {
    let item: CategoryBreakdown
    let tint: Color

    var body: some View {
        HStack(alignment: .center, spacing: 18) {
            ZStack {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(tint)
                    .frame(width: 58, height: 58)

                Image(systemName: item.category.icon)
                    .font(.system(size: 23, weight: .medium))
                    .foregroundStyle(TallyPalette.textPrimary)
            }

            VStack(alignment: .leading, spacing: 18) {
                Text(item.category.localizedName)
                    .font(.system(size: 21, weight: .bold, design: .rounded))
                    .foregroundStyle(TallyPalette.textPrimary)

                GeometryReader { geometry in
                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(Color(hex: "#DDE3E7"))

                        Capsule()
                            .fill(item.ratio >= 0.34 ? Color(hex: "#303940") : tint)
                            .frame(width: max(geometry.size.width * item.ratio, 24))
                    }
                }
                .frame(height: 7)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            VStack(alignment: .trailing, spacing: 18) {
                Text(TallyAmountCodec.display(cents: item.amountCents))
                    .font(.system(size: 21, weight: .bold, design: .rounded))
                    .foregroundStyle(TallyPalette.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.78)

                Text(L10n.percentage(item.ratio))
                    .font(.system(size: 17, weight: .semibold, design: .rounded))
                    .foregroundStyle(TallyPalette.textSecondary)
            }
            .frame(width: 74, alignment: .trailing)
        }
    }
}

private func signedAmountText(for cents: Int64) -> String {
    guard cents != 0 else { return TallyAmountCodec.display(cents: 0) }
    return TallyAmountCodec.signedDisplay(cents: abs(cents), kind: cents > 0 ? .income : .expense)
}

private func netTintColor(for cents: Int64) -> Color {
    if cents > 0 {
        return TallyPalette.success
    }

    if cents < 0 {
        return TallyPalette.danger
    }

    return TallyPalette.textPrimary
}
