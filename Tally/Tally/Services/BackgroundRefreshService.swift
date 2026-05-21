import Foundation

enum BackgroundRefreshRegistration {
    static func registerIfNeeded() {}
}

actor BackgroundRefreshService {
    static let shared = BackgroundRefreshService()

    func schedule(force: Bool = false) async {}
}

@MainActor
final class AppContainer: ObservableObject {
    let store = TallyLedgerEnvironment.sharedStore

    @Published private(set) var isBootstrapped = false
    @Published private(set) var bootstrapErrorMessage: String?

    func bootstrapIfNeeded() async {
        guard !isBootstrapped else { return }

        do {
            try await store.bootstrap()
            isBootstrapped = true
            bootstrapErrorMessage = nil
        } catch {
            bootstrapErrorMessage = "数据初始化失败，请重新打开应用。"
        }
    }
}
