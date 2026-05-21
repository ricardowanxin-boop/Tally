import Foundation

enum AppRuntime {
    private static let uiTestingArgument = "-ui-testing"
    private static let initialTabArgument = "-initial-tab"
    private static let launchQuickAddArgument = "-launch-quick-add"
    private static let launchFirstRecordDetailArgument = "-launch-first-record-detail"

    static var isUITesting: Bool {
        ProcessInfo.processInfo.arguments.contains(uiTestingArgument)
    }

    static var initialTabRawValue: String? {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: initialTabArgument) else { return nil }
        let nextIndex = arguments.index(after: index)
        guard nextIndex < arguments.endIndex else { return nil }
        return arguments[nextIndex]
    }

    static var shouldLaunchQuickAdd: Bool {
        ProcessInfo.processInfo.arguments.contains(launchQuickAddArgument)
    }

    static var shouldLaunchFirstRecordDetail: Bool {
        ProcessInfo.processInfo.arguments.contains(launchFirstRecordDetailArgument)
    }

    static func prepareForUITesting() {
        guard isUITesting else { return }
        SharedDefaults.clearAppState()
        var settings = AppSettings()
        settings.hasSeenWelcome = true
        SharedDefaults.saveSettings(settings)
        SharedDefaults.saveFeatureFlags(FeatureFlags())
    }
}
