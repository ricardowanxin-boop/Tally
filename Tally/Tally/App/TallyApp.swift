import SwiftUI
import UIKit

@main
struct TallyApp: App {
    @StateObject private var appContainer: AppContainer
    @StateObject private var settingsStore: AppSettingsStore
    @StateObject private var viewModel: HomeViewModel

    init() {
        AppRuntime.prepareForUITesting()
        Self.configureAppearance()

        let appContainer = AppContainer()
        let settingsStore = AppSettingsStore()
        let viewModel = HomeViewModel()

        _appContainer = StateObject(wrappedValue: appContainer)
        _settingsStore = StateObject(wrappedValue: settingsStore)
        _viewModel = StateObject(wrappedValue: viewModel)
    }

    var body: some Scene {
        WindowGroup {
            RootView(
                appContainer: appContainer,
                viewModel: viewModel,
                settingsStore: settingsStore
            )
            .preferredColorScheme(.light)
        }
    }

    private static func configureAppearance() {
        let accent = UIColor(AppTheme.accent)
        let background = UIColor(AppTheme.surface)
        let border = UIColor(AppTheme.divider)
        let textPrimary = UIColor(AppTheme.textPrimary)
        let textSecondary = UIColor(AppTheme.textSecondary)

        let navigation = UINavigationBarAppearance()
        navigation.configureWithOpaqueBackground()
        navigation.backgroundColor = background
        navigation.shadowColor = border
        navigation.titleTextAttributes = [.foregroundColor: textPrimary]
        navigation.largeTitleTextAttributes = [.foregroundColor: textPrimary]
        UINavigationBar.appearance().standardAppearance = navigation
        UINavigationBar.appearance().scrollEdgeAppearance = navigation
        UINavigationBar.appearance().compactAppearance = navigation

        let tab = UITabBarAppearance()
        tab.configureWithOpaqueBackground()
        tab.backgroundColor = background
        tab.shadowColor = border

        for layout in [tab.stackedLayoutAppearance, tab.inlineLayoutAppearance, tab.compactInlineLayoutAppearance] {
            layout.selected.iconColor = accent
            layout.selected.titleTextAttributes = [.foregroundColor: accent]
            layout.normal.iconColor = textSecondary
            layout.normal.titleTextAttributes = [.foregroundColor: textSecondary]
        }

        UITabBar.appearance().standardAppearance = tab
        UITabBar.appearance().scrollEdgeAppearance = tab

        UISegmentedControl.appearance().selectedSegmentTintColor = accent.withAlphaComponent(0.16)
        UISegmentedControl.appearance().setTitleTextAttributes([.foregroundColor: textPrimary], for: .selected)
        UISegmentedControl.appearance().setTitleTextAttributes([.foregroundColor: textSecondary], for: .normal)
    }
}
