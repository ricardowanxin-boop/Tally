import AVFoundation
import PhotosUI
import Speech
import SwiftUI
import UIKit

private enum CurrencyPickerTarget: String, Identifiable {
    case display
    case exchange

    var id: String { rawValue }
}

enum ProfileAvatarStore {
    static let avatarFilename = "profile-avatar.jpg"
    static let maxSide: CGFloat = 320

    static func loadImage(filename: String?, directoryURL: URL = defaultDirectoryURL) -> UIImage? {
        guard let filename, !filename.isEmpty else { return nil }
        return UIImage(contentsOfFile: avatarURL(filename: filename, directoryURL: directoryURL).path)
    }

    static func saveImage(_ image: UIImage, directoryURL: URL = defaultDirectoryURL) throws -> String {
        try FileManager.default.createDirectory(at: directoryURL, withIntermediateDirectories: true)
        guard let data = image.jpegData(compressionQuality: 0.86) else {
            throw CocoaError(.fileWriteUnknown)
        }
        try data.write(to: avatarURL(filename: avatarFilename, directoryURL: directoryURL), options: .atomic)
        return avatarFilename
    }

    static func downscaledImage(from image: UIImage, maxSide: CGFloat = Self.maxSide) -> UIImage {
        let pixelSize = pixelSize(for: image)
        let largestSide = max(pixelSize.width, pixelSize.height)
        let targetSize: CGSize

        if largestSide > maxSide {
            let scaleRatio = maxSide / largestSide
            targetSize = CGSize(
                width: max(1, floor(pixelSize.width * scaleRatio)),
                height: max(1, floor(pixelSize.height * scaleRatio))
            )
        } else {
            targetSize = pixelSize
        }

        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: targetSize, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: targetSize))
        }
    }

    private static func pixelSize(for image: UIImage) -> CGSize {
        if let cgImage = image.cgImage {
            return CGSize(width: cgImage.width, height: cgImage.height)
        }

        return CGSize(width: image.size.width * image.scale, height: image.size.height * image.scale)
    }

    static var defaultDirectoryURL: URL {
        let baseURL = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return baseURL.appendingPathComponent("Profile", isDirectory: true)
    }

    static func avatarURL(filename: String, directoryURL: URL = defaultDirectoryURL) -> URL {
        directoryURL.appendingPathComponent(filename)
    }
}

struct SettingsScreen: View {
    @Environment(\.openURL) private var openURL
    @ObservedObject var settingsStore: AppSettingsStore
    @ObservedObject var profileViewModel: ProfileViewModel
    let onMessage: (String) -> Void

    @StateObject private var appUpdateStore = AppUpdateStore()
    @State private var currencyPickerTarget: CurrencyPickerTarget?
    @State private var avatarPhotoItem: PhotosPickerItem?
    @State private var avatarUIImage: UIImage?

    private let topContentInset: CGFloat = 20
    private let bottomContentInset: CGFloat = TallyLayoutMetrics.bottomNavigationContentInset

    init(
        settingsStore: AppSettingsStore,
        profileViewModel: ProfileViewModel,
        onMessage: @escaping (String) -> Void
    ) {
        self.settingsStore = settingsStore
        self.profileViewModel = profileViewModel
        self.onMessage = onMessage
    }

    var body: some View {
        GeometryReader { proxy in
            let viewportWidth = proxy.size.width
            let horizontalInset = TallyLayoutMetrics.screenPadding(for: viewportWidth)

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 16) {
                    headerBar
                    profileHeader

                    if let errorMessage = profileViewModel.errorMessage {
                        errorBanner(message: errorMessage)
                    }

                    sectionHeader(
                        SettingsCopy.string("settings.section.preferences.title", fallback: "偏好设置"),
                        detail: SettingsCopy.string("settings.section.preferences.detail", fallback: "保留最常用的本地偏好，让首页和记账体验更顺手。")
                    )
                    featureListGroup

                    sectionHeader(
                        SettingsCopy.string("settings.section.about.title", fallback: "关于 Tally"),
                        detail: SettingsCopy.string("settings.section.about.production_detail", fallback: "支持入口和隐私说明都在这里查看。")
                    )
                    appInfoGroup
                    footerNote
                }
                .padding(.horizontal, horizontalInset)
                .padding(.top, topContentInset)
                .padding(.bottom, bottomContentInset)
                .frame(width: viewportWidth, alignment: .leading)
            }
            .accessibilityIdentifier("profile-scroll-view")
            .background(TallyWarmBackground())
        }
        .toolbar(.hidden, for: .navigationBar)
        .sheet(item: $appUpdateStore.presentedUpdate) { update in
            AppUpdateSheet(update: update) {
                appUpdateStore.dismissPresentedUpdate()
            }
        }
        .sheet(item: $currencyPickerTarget) { target in
            CurrencySelectionSheet(
                title: currencyPickerTitle(for: target),
                selectedCurrency: currentCurrency(for: target),
                detailProvider: { currencyDetail(for: $0, target: target) }
            ) { currency in
                applyCurrencySelection(currency, for: target)
            }
        }
        .task {
            await profileViewModel.loadIfNeeded()
            loadAvatarImage()
        }
        .onChange(of: settingsStore.settings.profileAvatarFilename) { _, _ in
            loadAvatarImage()
        }
        .onChange(of: avatarPhotoItem) { _, newValue in
            guard let newValue else { return }
            Task {
                await processAvatarPhotoItem(newValue)
            }
        }
    }

    private var headerBar: some View {
        HStack {
            Spacer()

            Text(SettingsCopy.string("settings.header.title", fallback: "我的"))
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(TallyPalette.textPrimary)

            Spacer()
        }
        .frame(height: 44)
    }

    private var profileHeader: some View {
        VStack(spacing: 12) {
            avatarPicker

            VStack(spacing: 4) {
                Text(SettingsCopy.string("settings.profile.name", fallback: "本地账本"))
                    .font(.system(size: 19, weight: .semibold))
                    .foregroundStyle(TallyPalette.textPrimary)

                Text(SettingsCopy.string("settings.profile.production_subtitle", fallback: "一次购买后可长期使用，数据保存在这台设备"))
                    .font(.system(size: 12, weight: .regular))
                    .foregroundStyle(TallyPalette.textSecondary)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 2)
        .padding(.bottom, 2)
    }

    private var avatarPicker: some View {
        PhotosPicker(selection: $avatarPhotoItem, matching: .images) {
            ZStack(alignment: .bottomTrailing) {
                avatarCircle

                Circle()
                    .fill(Color.white)
                    .frame(width: 22, height: 22)
                    .overlay(
                        Image(systemName: "camera.fill")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(TallyPalette.accentDeep)
                    )
                    .offset(x: 2, y: 2)
            }
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("profile-avatar-picker")
        .accessibilityLabel("更换头像")
    }

    @ViewBuilder
    private var avatarCircle: some View {
        if let avatarUIImage {
            Image(uiImage: avatarUIImage)
                .resizable()
                .scaledToFill()
                .frame(width: 72, height: 72)
                .clipShape(Circle())
                .overlay(
                    Circle()
                        .stroke(Color.white.opacity(0.9), lineWidth: 2)
                )
                .shadow(color: Color.black.opacity(0.08), radius: 18, x: 0, y: 12)
        } else {
            Circle()
                .fill(
                    LinearGradient(
                        colors: [
                            TallyPalette.mint.opacity(0.95),
                            TallyPalette.teal.opacity(0.82)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .frame(width: 72, height: 72)
                .overlay(
                    Circle()
                        .stroke(Color.white.opacity(0.9), lineWidth: 2)
                )
                .overlay(
                    Text("M")
                        .font(.system(size: 24, weight: .bold, design: .rounded))
                        .foregroundStyle(TallyPalette.accentDeep)
                )
                .shadow(color: Color.black.opacity(0.08), radius: 18, x: 0, y: 12)
        }
    }

    private var featureListGroup: some View {
        VStack(spacing: 0) {
            ProfileToggleRow(
                icon: "iphone.radiowaves.left.and.right",
                title: SettingsCopy.string("settings.feature.haptics.title", fallback: "轻触感反馈"),
                subtitle: SettingsCopy.string("settings.feature.haptics.subtitle", fallback: "保存记录时给一点明确反馈"),
                accessibilityIdentifier: "profile-haptics-toggle",
                isOn: $settingsStore.settings.enableHaptics
            )

            divider

            ProfileStaticRow(
                icon: "waveform",
                title: SettingsCopy.string("settings.feature.voice_permission.title", fallback: "语音权限状态"),
                value: voicePermissionSummary,
                accessibilityIdentifier: "profile-voice-permission-row"
            )

            divider

            ProfileCurrencyRow(
                icon: "dollarsign.circle",
                title: SettingsCopy.string("settings.feature.display_currency.title", fallback: "金额单位"),
                value: settingsStore.settings.displayCurrency.title,
                detail: SettingsCopy.string("settings.feature.display_currency.subtitle", fallback: "首页、流水和统计按这个单位显示"),
                accessibilityIdentifier: "profile-display-currency-picker"
            ) {
                currencyPickerTarget = .display
            }

            divider

            ProfileCurrencyRow(
                icon: "arrow.left.arrow.right",
                title: SettingsCopy.string("settings.feature.exchange_reference.title", fallback: "汇率参考"),
                value: settingsStore.settings.exchangeReferenceCurrency.title,
                detail: TallyAmountCodec.conversionSummary(for: settingsStore.settings.exchangeReferenceCurrency),
                accessibilityIdentifier: "profile-exchange-summary"
            ) {
                currencyPickerTarget = .exchange
            }
        }
        .profileListCard()
    }

    private func currencyPickerTitle(for target: CurrencyPickerTarget) -> String {
        switch target {
        case .display:
            return SettingsCopy.string("settings.feature.display_currency.title", fallback: "金额单位")
        case .exchange:
            return SettingsCopy.string("settings.feature.exchange_reference.title", fallback: "汇率参考")
        }
    }

    private func currentCurrency(for target: CurrencyPickerTarget) -> TallyCurrencyUnit {
        switch target {
        case .display:
            return settingsStore.settings.displayCurrency
        case .exchange:
            return settingsStore.settings.exchangeReferenceCurrency
        }
    }

    private func currencyDetail(for currency: TallyCurrencyUnit, target: CurrencyPickerTarget) -> String {
        switch target {
        case .display:
            return "显示符号 \(currency.symbol)"
        case .exchange:
            return TallyAmountCodec.conversionSummary(for: currency)
        }
    }

    private func applyCurrencySelection(_ currency: TallyCurrencyUnit, for target: CurrencyPickerTarget) {
        guard currentCurrency(for: target) != currency else { return }

        switch target {
        case .display:
            settingsStore.settings.displayCurrency = currency
            // 金额格式化读取本地设置；选择货币时立即落盘，保证首页、流水和统计下一次重绘拿到新单位。
            SharedDefaults.saveSettings(settingsStore.settings)
            onMessage(
                SettingsCopy.format(
                    "settings.feature.display_currency.message",
                    fallback: "金额单位已切换为 %@。",
                    currency.title
                )
            )
        case .exchange:
            settingsStore.settings.exchangeReferenceCurrency = currency
            SharedDefaults.saveSettings(settingsStore.settings)
            onMessage(
                SettingsCopy.format(
                    "settings.feature.exchange_reference.message",
                    fallback: "汇率参考已切换为 %@。",
                    currency.title
                )
            )
        }
    }

    private func loadAvatarImage() {
        avatarUIImage = ProfileAvatarStore.loadImage(filename: settingsStore.settings.profileAvatarFilename)
    }

    @MainActor
    private func processAvatarPhotoItem(_ item: PhotosPickerItem) async {
        do {
            guard let data = try await item.loadTransferable(type: Data.self),
                  let sourceImage = UIImage(data: data) else {
                onMessage("头像图片读取失败，请重新选择。")
                return
            }

            let avatar = ProfileAvatarStore.downscaledImage(from: sourceImage)
            let filename = try ProfileAvatarStore.saveImage(avatar)
            avatarUIImage = avatar
            settingsStore.settings.profileAvatarFilename = filename
            // 头像文件名是本地 UI 状态，立即落盘以保证重启后仍能显示同一张图片。
            SharedDefaults.saveSettings(settingsStore.settings)
            onMessage("头像已更新。")
        } catch {
            onMessage(error.localizedDescription)
        }
    }

    private var appInfoGroup: some View {
        VStack(spacing: 0) {
            ProfileStaticRow(
                icon: "bubble.left.and.bubble.right",
                title: SettingsCopy.string("settings.info.support_contact", fallback: "反馈方式"),
                value: AppConfig.supportContactDisplay,
                accessibilityIdentifier: "profile-support-contact-row"
            )

            divider

            ProfileButtonRow(
                icon: "book.pages",
                title: "使用文档",
                subtitle: "打开 Tally 文档页面",
                accessibilityIdentifier: "profile-docs-link-row"
            ) {
                openExternalPage(title: "使用文档", url: AppConfig.docsURL)
            }

            divider

            ProfileButtonRow(
                icon: "questionmark.bubble",
                title: "支持中心",
                subtitle: "打开 Tally 支持页面",
                accessibilityIdentifier: "profile-support-link-row"
            ) {
                openExternalPage(title: "支持中心", url: AppConfig.supportURL)
            }

            divider

            ProfileButtonRow(
                icon: "hand.raised",
                title: "隐私政策",
                subtitle: "查看 Tally 隐私政策",
                accessibilityIdentifier: "profile-privacy-link-row"
            ) {
                openExternalPage(title: "隐私政策", url: AppConfig.privacyPolicyURL)
            }

            divider

            ProfileButtonRow(
                icon: "person.text.rectangle",
                title: "关于开发者",
                subtitle: "打开开发者主页",
                accessibilityIdentifier: "profile-developer-link-row"
            ) {
                openExternalPage(title: "关于开发者", url: AppConfig.developerWebsiteURL)
            }

            divider

            ProfileButtonRow(
                icon: "arrow.down.circle",
                title: "检查更新",
                subtitle: appUpdateStore.settingsStatusSummary,
                accessibilityIdentifier: "profile-app-update-check-row"
            ) {
                Task {
                    let result = await appUpdateStore.checkForUpdates(trigger: .manual)
                    switch result {
                    case .skippedAutomaticWindow:
                        break
                    case .checkingInProgress:
                        onMessage("正在连接 App Store…")
                    case .upToDate:
                        onMessage("当前已是最新版本。")
                    case .updateAvailable:
                        break
                    case .unavailable(let message):
                        onMessage(message)
                    }
                }
            }
        }
        .profileListCard()
    }

    private var footerNote: some View {
        Text(SettingsCopy.string("settings.footer.production_note", fallback: "Tally 会把你的账本数据保存在本机。"))
            .font(.system(size: 12, weight: .regular))
            .foregroundStyle(TallyPalette.textTertiary)
            .frame(maxWidth: .infinity, alignment: .center)
            .multilineTextAlignment(.center)
            .padding(.top, 4)
    }

    private var divider: some View {
        Rectangle()
            .fill(TallyPalette.line)
            .frame(height: 1)
            .padding(.leading, 62)
    }

    private var voicePermissionSummary: String {
        let speech = SFSpeechRecognizer.authorizationStatus()
        let microphoneAllowed: Bool
        let microphoneDenied: Bool

        if #available(iOS 17.0, *) {
            switch AVAudioApplication.shared.recordPermission {
            case .granted:
                microphoneAllowed = true
                microphoneDenied = false
            case .denied:
                microphoneAllowed = false
                microphoneDenied = true
            case .undetermined:
                microphoneAllowed = false
                microphoneDenied = false
            @unknown default:
                microphoneAllowed = false
                microphoneDenied = false
            }
        } else {
            switch AVAudioSession.sharedInstance().recordPermission {
            case .granted:
                microphoneAllowed = true
                microphoneDenied = false
            case .denied:
                microphoneAllowed = false
                microphoneDenied = true
            case .undetermined:
                microphoneAllowed = false
                microphoneDenied = false
            @unknown default:
                microphoneAllowed = false
                microphoneDenied = false
            }
        }

        if speech == .authorized, microphoneAllowed {
            return SettingsCopy.string("settings.feature.voice_permission.authorized", fallback: "已允许")
        }
        if speech == .denied || speech == .restricted || microphoneDenied {
            return SettingsCopy.string("settings.feature.voice_permission.denied", fallback: "需到系统设置开启")
        }
        return SettingsCopy.string("settings.feature.voice_permission.pending", fallback: "首次使用时请求")
    }

    private func openExternalPage(title: String, url: URL) {
        guard !ProcessInfo.processInfo.arguments.contains("-ui-testing") else {
            onMessage("\(title)链接已配置，可在正式环境打开。")
            return
        }

        openURL(url) { accepted in
            if !accepted {
                onMessage("暂时无法打开\(title)，请稍后重试。")
            }
        }
    }

    private func sectionHeader(_ title: String, detail: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(TallyPalette.textSecondary)

            Text(detail)
                .font(.system(size: 12, weight: .regular))
                .foregroundStyle(TallyPalette.textTertiary)
        }
        .padding(.horizontal, 4)
        .padding(.top, 2)
    }

    private func errorBanner(message: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "exclamationmark.circle.fill")
                .foregroundStyle(TallyPalette.danger)

            Text(message)
                .font(.footnote)
                .foregroundStyle(TallyPalette.danger)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.white.opacity(0.92), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(TallyPalette.danger.opacity(0.16), lineWidth: 1)
        )
    }
}

private struct ProfileButtonRow: View {
    let icon: String
    let title: String
    let subtitle: String
    var accessibilityIdentifier: String?
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                rowIcon

                Text(title)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(TallyPalette.textPrimary)

                Spacer(minLength: 12)

                Image(systemName: "chevron.right")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(TallyPalette.textTertiary)
            }
            .frame(maxWidth: .infinity, minHeight: 58, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(accessibilityIdentifier ?? "")
    }

    private var rowIcon: some View {
        Image(systemName: icon)
            .font(.system(size: 15, weight: .semibold))
            .foregroundStyle(TallyPalette.accentDeep)
            .frame(width: 32, height: 32)
            .background(TallyPalette.warmCard, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

private struct ProfileToggleRow: View {
    let icon: String
    let title: String
    let subtitle: String
    var accessibilityIdentifier: String?
    @Binding var isOn: Bool

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: icon)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(TallyPalette.accentDeep)
                .frame(width: 32, height: 32)
                .background(TallyPalette.warmCard, in: RoundedRectangle(cornerRadius: 12, style: .continuous))

            Text(title)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(TallyPalette.textPrimary)

            Spacer(minLength: 12)

            Toggle("", isOn: $isOn)
                .labelsHidden()
                .tint(TallyPalette.accentDeep)
                .accessibilityHidden(true)
        }
        .frame(maxWidth: .infinity, minHeight: 58, alignment: .leading)
        .contentShape(Rectangle())
        .onTapGesture {
            isOn.toggle()
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityValue(isOn ? "1" : "0")
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier(accessibilityIdentifier ?? "")
    }
}

private struct ProfileCurrencyRow: View {
    let icon: String
    let title: String
    let value: String
    let detail: String
    var accessibilityIdentifier: String?
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                Image(systemName: icon)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(TallyPalette.accentDeep)
                    .frame(width: 32, height: 32)
                    .background(TallyPalette.warmCard, in: RoundedRectangle(cornerRadius: 12, style: .continuous))

                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(TallyPalette.textPrimary)

                    Text(detail)
                        .font(.system(size: 11, weight: .regular))
                        .foregroundStyle(TallyPalette.textTertiary)
                        .lineLimit(2)
                }

                Spacer(minLength: 12)

                HStack(spacing: 6) {
                    Text(value)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(TallyPalette.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.78)

                    Image(systemName: "chevron.right")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(TallyPalette.textTertiary)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 62, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(accessibilityIdentifier ?? "")
    }
}

private struct CurrencySelectionSheet: View {
    @Environment(\.dismiss) private var dismiss
    let title: String
    let selectedCurrency: TallyCurrencyUnit
    let detailProvider: (TallyCurrencyUnit) -> String
    let onSelect: (TallyCurrencyUnit) -> Void

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 0) {
                    ForEach(TallyCurrencyUnit.allCases) { currency in
                        currencyButton(currency)

                        if currency.id != TallyCurrencyUnit.allCases.last?.id {
                            Rectangle()
                                .fill(TallyPalette.line)
                                .frame(height: 1)
                                .padding(.leading, 54)
                        }
                    }
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 10)
                .background(Color.white.opacity(0.94), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .stroke(Color.white.opacity(0.74), lineWidth: 1)
                )
                .padding(20)
            }
            .background(TallyWarmBackground())
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(SettingsCopy.string("common.done", fallback: "完成")) {
                        dismiss()
                    }
                    .font(.system(size: 15, weight: .semibold))
                }
            }
        }
        .accessibilityIdentifier("profile-currency-selection-sheet")
    }

    private func currencyButton(_ currency: TallyCurrencyUnit) -> some View {
        Button {
            onSelect(currency)
            dismiss()
        } label: {
            HStack(spacing: 12) {
                Text(currency.symbol)
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .foregroundStyle(TallyPalette.accentDeep)
                    .frame(width: 34, height: 34)
                    .background(TallyPalette.warmCard, in: RoundedRectangle(cornerRadius: 12, style: .continuous))

                VStack(alignment: .leading, spacing: 3) {
                    Text(currency.title)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(TallyPalette.textPrimary)

                    Text(detailProvider(currency))
                        .font(.system(size: 11, weight: .regular))
                        .foregroundStyle(TallyPalette.textTertiary)
                }

                Spacer(minLength: 12)

                if currency == selectedCurrency {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(TallyPalette.accentDeep)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 58, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("profile-currency-option-\(currency.code.lowercased())")
        .accessibilityLabel(currency.title)
    }
}

private struct ProfileStaticRow: View {
    let icon: String
    let title: String
    let value: String
    var accessibilityIdentifier: String?

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: icon)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(TallyPalette.accentDeep)
                .frame(width: 32, height: 32)
                .background(TallyPalette.warmCard, in: RoundedRectangle(cornerRadius: 12, style: .continuous))

            Text(title)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(TallyPalette.textPrimary)

            Spacer(minLength: 12)

            Text(value)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(TallyPalette.textSecondary)
                .multilineTextAlignment(.trailing)
                .lineLimit(2)
        }
        .frame(maxWidth: .infinity, minHeight: 58, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(accessibilityIdentifier ?? "")
    }
}

private extension View {
    func profileListCard() -> some View {
        self
            .padding(.horizontal, 18)
            .padding(.vertical, 10)
            .background(Color.white.opacity(0.94), in: RoundedRectangle(cornerRadius: 26, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 26, style: .continuous)
                    .stroke(Color.white.opacity(0.74), lineWidth: 1)
            )
            .shadow(color: Color.black.opacity(0.045), radius: 16, x: 0, y: 8)
    }
}

private enum SettingsCopy {
    static func string(_ key: String, fallback: String) -> String {
        L10n.string(key, fallback: fallback)
    }

    static func format(_ key: String, fallback: String, _ arguments: CVarArg...) -> String {
        let template = string(key, fallback: fallback)
        return String(format: template, locale: .autoupdatingCurrent, arguments: arguments)
    }
}
