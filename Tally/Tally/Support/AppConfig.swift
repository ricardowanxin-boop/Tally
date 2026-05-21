import Foundation

enum AppConfig {
    static let projectName = "Tally"
    static let appDisplayName = "Tally"
    static let fallbackBundleIdentifier = "com.ricardowanxin.Tally"
    static var bundleIdentifier: String {
        Bundle.main.bundleIdentifier ?? fallbackBundleIdentifier
    }
    static let cacheDirectoryName = "TallyCache"
    static let databaseFilename = "tally-ledger.sqlite3"
    static let supportEmail = "ricardowanxin@gmail.com"
    static var supportContactDisplay: String {
        supportEmail.isEmpty ? "内测阶段请通过 TestFlight 反馈" : supportEmail
    }
    static let docsURL = URL(string: "https://ricardo1994.notion.site/Tally-34ec3ee4a53180f99edfd5385c8df52d")!
    static let supportURL = URL(string: "https://ricardo1994.notion.site/Tally-34ec3ee4a531803bb8c4d776fbffa73a")!
    static let privacyPolicyURL = URL(string: "https://ricardo1994.notion.site/Tally-34ec3ee4a5318062a532e24b458186ce")!
    static let developerWebsiteURL = URL(string: "https://www.ricardowanxin.me/")!
    static let preferredStorefronts = ["CN", "US"]
    static let templateVersion = "2026.04"
    static let minimumOSVersion = "iOS 17+"
    static var usesPlaceholderBundleIdentifier: Bool {
        bundleIdentifier == fallbackBundleIdentifier || bundleIdentifier.hasPrefix("com.example.")
    }
    static var canCheckAppStoreUpdates: Bool {
        !usesPlaceholderBundleIdentifier
    }
}
