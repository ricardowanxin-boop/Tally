import SwiftUI
import UIKit

private enum RootTab: String, Hashable, CaseIterable {
    case home
    case stats
    case profile

    var title: String {
        switch self {
        case .home:
            return RootCopy.string("root.tab.home", fallback: "首页")
        case .stats:
            return RootCopy.string("root.tab.stats", fallback: "统计")
        case .profile:
            return RootCopy.string("root.tab.profile", fallback: "我的")
        }
    }

    var systemImage: String {
        switch self {
        case .home:
            return "house"
        case .stats:
            return "chart.bar.xaxis"
        case .profile:
            return "person"
        }
    }

    var selectedSystemImage: String {
        switch self {
        case .home:
            return "house"
        case .stats:
            return "chart.bar.xaxis"
        case .profile:
            return "person"
        }
    }
}

private struct QuickAddLaunchRequest: Identifiable, Equatable {
    let id = UUID()
    var mode: QuickAddLaunchMode

    static let text = QuickAddLaunchRequest(mode: .text)
    static let voice = QuickAddLaunchRequest(mode: .voice)
    static let camera = QuickAddLaunchRequest(mode: .camera)
    static let receipt = QuickAddLaunchRequest(mode: .receipt)
}

struct RootView: View {
    @State private var selectedTab: RootTab = .home
    @State private var rootMessage: String?
    @State private var quickAddLaunchRequest: QuickAddLaunchRequest?
    @State private var hasPerformedInitialLoad = false
    @State private var isShowingLaunchSplash = true

    @ObservedObject var appContainer: AppContainer
    @ObservedObject var viewModel: HomeViewModel
    @ObservedObject var settingsStore: AppSettingsStore
    @StateObject private var quickAddViewModel: QuickAddViewModel
    @StateObject private var statsViewModel: StatsViewModel
    @StateObject private var profileViewModel: ProfileViewModel

    init(
        appContainer: AppContainer,
        viewModel: HomeViewModel,
        settingsStore: AppSettingsStore
    ) {
        self.appContainer = appContainer
        self.viewModel = viewModel
        self.settingsStore = settingsStore
        let initialTab = RootTab(rawValue: AppRuntime.initialTabRawValue ?? "") ?? .home
        _quickAddViewModel = StateObject(wrappedValue: QuickAddViewModel(categories: []))
        _statsViewModel = StateObject(wrappedValue: StatsViewModel())
        _profileViewModel = StateObject(wrappedValue: ProfileViewModel())
        _selectedTab = State(initialValue: initialTab)
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            AppBackgroundView()

            tabScreens
                .overlay {
                    RootShellAmbientOverlay()
                        .allowsHitTesting(false)
                }
                .safeAreaInset(edge: .bottom) {
                    Color.clear
                        .frame(height: RootBottomNavMetrics.contentReserveHeight)
                        .allowsHitTesting(false)
                }

            bottomBar
                .padding(.horizontal, RootBottomNavMetrics.outerHorizontalPadding)
                .padding(.bottom, RootBottomNavMetrics.outerBottomPadding)

            if isShowingLaunchSplash {
                TallyLaunchSplashView()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .transition(.opacity)
                .zIndex(20)
            }
        }
        .background(AppBackgroundView())
        .task {
            guard !hasPerformedInitialLoad else { return }
            hasPerformedInitialLoad = true
            await appContainer.bootstrapIfNeeded()
            await TallyLedgerEnvironment.sharedStore.recordAnalyticsEvent(
                .appOpened,
                payload: ["initial_tab": selectedTab.rawValue]
            )
            await viewModel.loadIfNeeded()
            quickAddViewModel.replaceCategories(viewModel.categories)
            if AppRuntime.shouldLaunchQuickAdd {
                quickAddLaunchRequest = .text
            }
        }
        .task(id: isShowingLaunchSplash) {
            guard isShowingLaunchSplash else { return }
            let splashDuration: UInt64 = AppRuntime.isUITesting ? 1_000_000 : 3_200_000_000
            do {
                try await Task.sleep(nanoseconds: splashDuration)
            } catch {
                return
            }
            guard !Task.isCancelled else { return }
            await MainActor.run {
                withAnimation(.easeInOut(duration: 0.34)) {
                    isShowingLaunchSplash = false
                }
            }
        }
        .onChange(of: viewModel.categories) { _, newValue in
            quickAddViewModel.replaceCategories(newValue)
        }
        .onChange(of: viewModel.transientMessage) { _, newValue in
            guard let newValue else { return }
            rootMessage = newValue
            viewModel.transientMessage = nil
        }
        .fullScreenCover(item: $quickAddLaunchRequest, onDismiss: {
            quickAddViewModel.reset()
        }) { launchRequest in
            QuickAddView(
                viewModel: quickAddViewModel,
                launchMode: launchRequest.mode,
                isReceiptRecognitionEnabled: true,
                onClose: {
                    quickAddLaunchRequest = nil
                },
                onSettings: {
                    quickAddLaunchRequest = nil
                    selectedTab = .profile
                }
            ) { _ in
                Task {
                    TallyHaptics.recordSaved(isEnabled: settingsStore.settings.enableHaptics)
                    await refreshLedgerRecordConsumers()
                    quickAddLaunchRequest = nil
                }
            }
            .background {
                ZStack {
                    AppBackgroundView()
                    RootShellAmbientOverlay(intensity: 0.48)
                }
            }
            .task {
                await TallyLedgerEnvironment.sharedStore.recordAnalyticsEvent(
                    .quickAddOpened,
                    payload: ["mode": "\(launchRequest.mode)"]
                )
            }
        }
        .fullScreenCover(
            isPresented: Binding(
                get: { !isShowingLaunchSplash && !settingsStore.settings.hasSeenWelcome },
                set: { isPresented in
                    if !isPresented {
                        settingsStore.settings.hasSeenWelcome = true
                    }
                }
            )
        ) {
            WelcomeOverlay {
                settingsStore.settings.hasSeenWelcome = true
                Task {
                    await TallyLedgerEnvironment.sharedStore.recordAnalyticsEvent(.onboardingCompleted)
                }
            }
        }
        .alert(
            RootCopy.string("root.alert.title", fallback: "提示"),
            isPresented: Binding(
                get: { rootMessage != nil },
                set: { isPresented in
                    if !isPresented {
                        rootMessage = nil
                    }
                }
            )
        ) {
            Button(RootCopy.string("root.alert.confirm", fallback: "知道了"), role: .cancel) {
                rootMessage = nil
            }
        } message: {
            Text(rootMessage ?? "")
        }
    }

    @ViewBuilder
    private var tabScreens: some View {
        tabScreen(selectedTab)
            .transaction { transaction in
                transaction.animation = nil
            }
    }

    @ViewBuilder
    private func tabScreen(_ tab: RootTab) -> some View {
        switch tab {
        case .home:
            navigationShell {
                HomeScreen(
                    viewModel: viewModel,
                    settingsStore: settingsStore,
                    onAction: handleQuickAction(_:),
                    onLedgerRecordChanged: {
                        Task {
                            await refreshLedgerRecordConsumers(refreshHome: false)
                        }
                    }
                )
            }
        case .stats:
            navigationShell {
                ComponentsScreen(viewModel: statsViewModel)
            }
        case .profile:
            navigationShell {
                SettingsScreen(
                    settingsStore: settingsStore,
                    profileViewModel: profileViewModel,
                    onMessage: { rootMessage = $0 }
                )
            }
        }
    }

    private func navigationShell<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        NavigationStack {
            content()
        }
        .toolbarBackground(.hidden, for: .navigationBar)
        .toolbarColorScheme(.light, for: .navigationBar)
        .tint(AppTheme.accentDeep)
    }

    @ViewBuilder
    private var bottomBar: some View {
        if #available(iOS 26.0, *) {
            GlassEffectContainer(spacing: 18) {
                bottomBarContent
            }
        } else {
            bottomBarContent
        }
    }

    private var bottomBarContent: some View {
        RootLiquidNavigationBar(selection: $selectedTab) {
            quickAddLaunchRequest = .text
        }
    }

    private func handleQuickAction(_ action: QuickActionItem) {
        switch action.id {
        case "open-quick-add":
            quickAddLaunchRequest = .text
        case "open-voice-add":
            quickAddLaunchRequest = .voice
        case "open-camera-receipt":
            quickAddLaunchRequest = .camera
        case "open-bill-receipt":
            quickAddLaunchRequest = .receipt
        case "open-components":
            selectedTab = .stats
        case "open-settings":
            selectedTab = .profile
        default:
            rootMessage = action.feedbackMessage
        }
    }

    private func refreshLedgerRecordConsumers(refreshHome: Bool = true) async {
        // 账本写入后首页、统计和我的页都有缓存状态，这里统一刷新避免切页后看到旧金额。
        if refreshHome {
            await viewModel.refresh(showMessage: false)
        }
        await statsViewModel.refresh()
        await profileViewModel.refresh()
    }
}

private struct TallyLaunchSplashView: View {
    @State private var contentAppeared = false
    @State private var glowMoves = false

    var body: some View {
        ZStack {
            TallyPalette.background
                .ignoresSafeArea()

            TallyWarmBackground()
                .opacity(0.96)

            ZStack {
                Circle()
                    .fill(TallyPalette.mint.opacity(glowMoves ? 0.72 : 0.42))
                    .frame(width: glowMoves ? 300 : 236, height: glowMoves ? 300 : 236)
                    .blur(radius: glowMoves ? 64 : 54)
                    .offset(x: glowMoves ? 78 : 38, y: glowMoves ? 74 : 104)

                Circle()
                    .fill(TallyPalette.peach.opacity(glowMoves ? 0.34 : 0.2))
                    .frame(width: glowMoves ? 240 : 190, height: glowMoves ? 240 : 190)
                    .blur(radius: 58)
                    .offset(x: glowMoves ? -88 : -122, y: glowMoves ? -114 : -72)

                LinearGradient(
                    colors: [
                        Color.white.opacity(0.18),
                        Color.white.opacity(0),
                        TallyPalette.mint.opacity(0.12)
                    ],
                    startPoint: glowMoves ? .topLeading : .top,
                    endPoint: glowMoves ? .bottomTrailing : .bottom
                )
                .blendMode(.softLight)
            }
            .ignoresSafeArea()

            VStack(spacing: 14) {
                Spacer()

                VStack(spacing: 16) {
                    TallyBrandMark(size: 82)
                        .scaleEffect(contentAppeared ? 1 : 0.92)
                        .shadow(color: TallyPalette.accent.opacity(contentAppeared ? 0.28 : 0), radius: 24, x: 0, y: 14)

                    Text("Tally")
                        .font(.system(size: 42, weight: .semibold, design: .rounded))
                        .foregroundStyle(TallyPalette.textPrimary)

                    Text(RootCopy.string("welcome.subtitle", fallback: "简单记账，清晰生活"))
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(TallyPalette.textSecondary)
                }
                .opacity(contentAppeared ? 1 : 0)
                .offset(y: contentAppeared ? 0 : 18)
                .animation(.spring(response: 0.82, dampingFraction: 0.84), value: contentAppeared)

                Spacer()

                Text("v1.0.0")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(TallyPalette.textTertiary)
                    .tracking(0.6)
                    .opacity(contentAppeared ? 1 : 0)
                    .padding(.bottom, 54)
            }
            .padding(.horizontal, TallyLayoutMetrics.screenPadding)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .ignoresSafeArea()
        .accessibilityIdentifier("launch-splash")
        .task {
            contentAppeared = true
            withAnimation(.easeInOut(duration: 1.28).repeatForever(autoreverses: true)) {
                glowMoves = true
            }
        }
    }
}

private struct WelcomeOverlay: View {
    let onContinue: () -> Void

    var body: some View {
        ZStack {
            AppBackgroundView()
            RootShellAmbientOverlay(intensity: 0.82)

            VStack {
                Spacer()

                VStack(spacing: 18) {
                    TallyBrandMark(size: 120)

                    Text("Tally")
                        .font(.system(size: 40, weight: .semibold, design: .rounded))
                        .foregroundStyle(AppTheme.brandInk)

                    Text(RootCopy.string("welcome.subtitle", fallback: "简单记账，清晰生活"))
                        .font(.system(size: 13, weight: .regular))
                        .foregroundStyle(AppTheme.textSecondary)
                        .tracking(0.4)
                }

                Spacer()

                VStack(spacing: 18) {
                    Button(RootCopy.string("welcome.primary_action", fallback: "开始使用")) {
                        onContinue()
                    }
                    .buttonStyle(TallyPrimaryButtonStyle())
                    .accessibilityIdentifier("welcome-start-button")

                    Text("v1.0.0")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(AppTheme.textTertiary)
                        .tracking(0.6)
                }
                .padding(.horizontal, TallyLayoutMetrics.screenPadding)
                .padding(.bottom, 58)
            }
        }
    }
}

private enum RootCopy {
    static func string(_ key: String, fallback: String) -> String {
        L10n.string(key, fallback: fallback)
    }
}

private enum TallyHaptics {
    @MainActor
    static func recordSaved(isEnabled: Bool) {
        guard isEnabled, !AppRuntime.isUITesting else { return }
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }
}

private struct RootShellAmbientOverlay: View {
    var intensity: Double = 1

    var body: some View {
        ZStack {
            Ellipse()
                .fill(AppTheme.shellTopGlowStrong.opacity(0.22 * intensity))
                .frame(width: 314, height: 186)
                .blur(radius: 46)
                .offset(x: -126, y: -344)

            Ellipse()
                .fill(AppTheme.shellCenterGlow.opacity(0.18 * intensity))
                .frame(width: 248, height: 214)
                .blur(radius: 48)
                .offset(x: 104, y: -124)

            Ellipse()
                .fill(AppTheme.accentGlow.opacity(0.14 * intensity))
                .frame(width: 214, height: 180)
                .blur(radius: 46)
                .offset(x: 168, y: -176)

            Circle()
                .fill(AppTheme.shellBottomGlow.opacity(0.18 * intensity))
                .frame(width: 232, height: 232)
                .blur(radius: 50)
                .offset(x: 152, y: 346)

            Ellipse()
                .fill(AppTheme.shellBottomGlowWarm.opacity(0.14 * intensity))
                .frame(width: 248, height: 164)
                .blur(radius: 48)
                .offset(x: -86, y: 368)

            LinearGradient(
                colors: [
                    Color.white.opacity(0.14 * intensity),
                    .clear,
                    Color.white.opacity(0.08 * intensity)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .blendMode(.softLight)
        }
        .ignoresSafeArea()
    }
}

private enum RootBottomNavMetrics {
    // 参考尺寸表：底部导航采用“同一胶囊内切换选中背景”的简单模型。
    static let outerHorizontalPadding: CGFloat = 20
    static let outerBottomPadding: CGFloat = 22
    static let barHorizontalPadding: CGFloat = 10
    static let barVerticalPadding: CGFloat = 6
    static let barMaxWidth: CGFloat = 324
    static let barHeight: CGFloat = 60
    static let slotHeight: CGFloat = 46
    static let selectedCircleSize: CGFloat = 50
    static let contentReserveHeight: CGFloat = outerBottomPadding + barHeight + 44
}

private struct RootLiquidNavigationBar: View {
    @Binding var selection: RootTab
    let onQuickAdd: () -> Void

    var body: some View {
        HStack(spacing: 0) {
            tabButton(.home)
            quickAddButton
            tabButton(.stats)
            tabButton(.profile)
        }
        .padding(.horizontal, RootBottomNavMetrics.barHorizontalPadding)
        .padding(.vertical, RootBottomNavMetrics.barVerticalPadding)
        .frame(maxWidth: RootBottomNavMetrics.barMaxWidth)
        .frame(height: RootBottomNavMetrics.barHeight)
        .background {
            Capsule(style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(0.98),
                            Color(hex: "#FFFDFC").opacity(0.95)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
        }
        .overlay {
            Capsule(style: .continuous)
                .stroke(Color(hex: "#E9E3DB").opacity(0.82), lineWidth: 1)
                .overlay(alignment: .top) {
                    Capsule(style: .continuous)
                        .fill(Color.white.opacity(0.82))
                        .frame(height: 1)
                        .padding(.horizontal, 18)
                        .padding(.top, 1)
                }
        }
        .shadow(
            color: Color.black.opacity(0.06),
            radius: 15,
            x: 0,
            y: 8
        )
        .shadow(
            color: Color.white.opacity(0.22),
            radius: 8,
            x: 0,
            y: -2
        )
    }

    private func tabButton(_ tab: RootTab) -> some View {
        let isSelected = selection == tab

        return Button {
            guard selection != tab else { return }
            selection = tab
        } label: {
            ZStack {
                if isSelected {
                    Circle()
                        .fill(AppTheme.dark)
                        .frame(
                            width: RootBottomNavMetrics.selectedCircleSize,
                            height: RootBottomNavMetrics.selectedCircleSize
                        )
                        .shadow(color: AppTheme.buttonPrimaryShadow.opacity(0.18), radius: 8, x: 0, y: 4)
                        .overlay(
                            Circle()
                                .stroke(Color.white.opacity(0.08), lineWidth: 1)
                        )
                }

                Image(systemName: isSelected ? tab.selectedSystemImage : tab.systemImage)
                    .font(.system(size: 23, weight: .regular))
                    .foregroundStyle(isSelected ? Color.white : AppTheme.textPrimary)
            }
            .frame(maxWidth: .infinity)
            .frame(height: RootBottomNavMetrics.slotHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityIdentifier("root-tab-\(tab.rawValue)")
        .accessibilityLabel(tab.title)
    }

    private var quickAddButton: some View {
        Button(action: onQuickAdd) {
            Image(systemName: "plus")
                .font(.system(size: 24, weight: .regular))
                .foregroundStyle(AppTheme.textPrimary)
                .frame(maxWidth: .infinity)
                .frame(height: RootBottomNavMetrics.slotHeight)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("root-quickadd-button")
        .accessibilityLabel("快速记账".localized)
    }
}

private struct RootGlassSurfaceModifier: ViewModifier {
    let cornerRadius: CGFloat
    let tint: Color
    let shadowRadius: CGFloat
    let shadowY: CGFloat

    func body(content: Content) -> some View {
        content
            .background {
                if #available(iOS 26.0, *) {
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .fill(AppTheme.glassFill.opacity(0.68))
                        .glassEffect(.regular.tint(tint), in: .rect(cornerRadius: cornerRadius))
                } else {
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .fill(AppTheme.glassFillStrong)
                        .background(
                            .ultraThinMaterial,
                            in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        )
                }
            }
            .overlay {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(0.34),
                                Color.white.opacity(0.06),
                                .clear
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .opacity(0.72)
                    .mask(
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    )
            }
            .overlay {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .stroke(AppTheme.glassLine.opacity(0.86), lineWidth: 1)
                    .overlay(alignment: .top) {
                        Capsule(style: .continuous)
                            .fill(Color.white.opacity(0.44))
                            .frame(height: 1)
                            .padding(.horizontal, 18)
                            .padding(.top, 1)
                    }
                    .overlay(alignment: .bottom) {
                        Capsule(style: .continuous)
                            .fill(AppTheme.glassLowlight.opacity(0.28))
                            .frame(height: 1)
                            .padding(.horizontal, 20)
                            .padding(.bottom, 1)
                    }
            }
            .shadow(
                color: shadowRadius > 0 ? AppTheme.glassNavShadow : .clear,
                radius: shadowRadius,
                x: 0,
                y: shadowY
            )
    }
}

private extension View {
    func rootGlassSurface(
        cornerRadius: CGFloat,
        tint: Color,
        shadowRadius: CGFloat,
        shadowY: CGFloat
    ) -> some View {
        modifier(
            RootGlassSurfaceModifier(
                cornerRadius: cornerRadius,
                tint: tint,
                shadowRadius: shadowRadius,
                shadowY: shadowY
            )
        )
    }
}
