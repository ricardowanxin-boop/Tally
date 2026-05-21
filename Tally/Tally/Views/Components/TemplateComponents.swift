import AVFoundation
import PhotosUI
import Speech
import SwiftUI
import UIKit

enum TallyLayoutMetrics {
    static let screenPadding: CGFloat = 32
    static let sectionSpacing: CGFloat = 20
    static let cardRadius: CGFloat = 26
    static let controlRadius: CGFloat = 18
    static let pillRadius: CGFloat = 16
    static let bottomNavigationContentInset: CGFloat = 128

    static func screenPadding(for width: CGFloat) -> CGFloat {
        if width < 390 {
            return 24
        }
        if width < 430 {
            return 28
        }
        return screenPadding
    }
}

enum QuickAddLaunchMode: Hashable {
    case text
    case voice
    case camera
    case receipt
}

enum TallyPalette {
    static let background = Color(hex: "#F7F3EF")
    static let backgroundSecondary = Color(hex: "#FBF7F2")
    static let card = Color.white.opacity(0.94)
    static let warmCard = Color(hex: "#FFFDFC")
    static let surfaceWarm = warmCard
    static let line = Color.black.opacity(0.06)
    static let textPrimary = Color(hex: "#15191D")
    static let textSecondary = Color(hex: "#7A838D")
    static let textTertiary = Color(hex: "#A1A8B0")
    static let accent = Color(hex: "#7FC8AE")
    static let accentDeep = Color(hex: "#1F2733")
    static let accentSoft = Color(hex: "#E7C6C1")
    static let success = Color(hex: "#247A55")
    static let danger = Color(hex: "#C44D4D")
    static let dark = Color(hex: "#111820")
    static let mint = Color(hex: "#CFECE1")
    static let teal = Color(hex: "#CDE9E6")
    static let peach = Color(hex: "#F2D2CF")
    static let blueGray = Color(hex: "#DDE7EF")
    static let yellow = Color(hex: "#F2E2B8")
    static let lavender = Color(hex: "#E9E4F5")
}

struct TallyWarmBackground: View {
    var body: some View {
        ZStack {
            TallyPalette.background

            Circle()
                .fill(Color(hex: "#F3E4DE").opacity(0.32))
                .frame(width: 380, height: 380)
                .blur(radius: 70)
                .offset(x: -110, y: -230)

            Circle()
                .fill(Color(hex: "#CFE8DD").opacity(0.62))
                .frame(width: 420, height: 420)
                .blur(radius: 82)
                .offset(x: 140, y: 170)

            Circle()
                .fill(Color(hex: "#E8EEE8").opacity(0.5))
                .frame(width: 340, height: 340)
                .blur(radius: 76)
                .offset(x: -90, y: 360)
        }
        .ignoresSafeArea()
    }
}

private struct TallyCardModifier: ViewModifier {
    var highlighted: Bool

    func body(content: Content) -> some View {
        content
            .padding(18)
            .background(
                RoundedRectangle(cornerRadius: TallyLayoutMetrics.cardRadius, style: .continuous)
                    .fill(highlighted ? TallyPalette.warmCard : TallyPalette.card)
            )
            .overlay(
                RoundedRectangle(cornerRadius: TallyLayoutMetrics.cardRadius, style: .continuous)
                    .stroke(Color.white.opacity(highlighted ? 0.72 : 0.58), lineWidth: 1)
            )
            .shadow(color: Color.black.opacity(highlighted ? 0.08 : 0.06), radius: highlighted ? 22 : 18, x: 0, y: highlighted ? 12 : 10)
    }
}

extension View {
    func tallyCard(highlighted: Bool = false) -> some View {
        modifier(TallyCardModifier(highlighted: highlighted))
    }
}

struct TallySectionHeader: View {
    let title: String
    var subtitle: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.system(size: 28, weight: .semibold, design: .rounded))
                .foregroundStyle(TallyPalette.textPrimary)
                .lineLimit(2)
                .minimumScaleFactor(0.72)

            if let subtitle {
                Text(subtitle)
                    .font(.subheadline)
                    .foregroundStyle(TallyPalette.textSecondary)
                    .lineLimit(3)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct TallyBrandMark: View {
    var size: CGFloat = 40

    var body: some View {
        ZStack(alignment: .topLeading) {
            Capsule()
                .fill(TallyPalette.textPrimary.opacity(0.16))
                .frame(width: size * 0.26, height: size * 0.085)
                .offset(x: size * 0.08, y: 0)

            HStack(alignment: .center, spacing: size * 0.06) {
                Capsule()
                    .fill(Color(hex: "#1F2733"))
                    .frame(width: size * 0.48, height: size * 0.11)

                Circle()
                    .fill(Color(hex: "#7FC8AE"))
                    .frame(width: size * 0.22, height: size * 0.22)
                    .shadow(color: Color(hex: "#7FC8AE").opacity(0.45), radius: size * 0.08, x: 0, y: size * 0.04)
            }
            .offset(y: size * 0.18)
        }
        .frame(width: size, height: size * 0.52)
    }
}

struct TallyTopBarButton: View {
    let systemImage: String
    var tint: Color = TallyPalette.textPrimary
    var accessibilityIdentifier: String?
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: 44, height: 44)
                .background(Color.white.opacity(0.72), in: Circle())
                .overlay(
                    Circle()
                        .stroke(TallyPalette.line, lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
        .shadow(color: Color.black.opacity(0.06), radius: 10, x: 0, y: 6)
        .accessibilityIdentifier(accessibilityIdentifier ?? "")
    }
}

struct TallyPageTopBar: View {
    let title: String
    let leadingSystemImage: String
    var trailingSystemImage: String?
    var leadingAccessibilityIdentifier: String?
    var trailingAccessibilityIdentifier: String?
    let onLeadingTap: () -> Void
    var onTrailingTap: (() -> Void)?

    var body: some View {
        HStack(spacing: 12) {
            TallyTopBarButton(
                systemImage: leadingSystemImage,
                accessibilityIdentifier: leadingAccessibilityIdentifier,
                action: onLeadingTap
            )

            Spacer(minLength: 0)

            Text(title)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(TallyPalette.textPrimary)

            Spacer(minLength: 0)

            if let trailingSystemImage {
                TallyTopBarButton(
                    systemImage: trailingSystemImage,
                    accessibilityIdentifier: trailingAccessibilityIdentifier
                ) {
                        onTrailingTap?()
                    }
            } else {
                Color.clear
                    .frame(width: 44, height: 44)
            }
        }
    }
}

struct TallyPrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline.weight(.semibold))
            .lineLimit(1)
            .minimumScaleFactor(0.72)
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            .padding(.horizontal, 18)
            .padding(.vertical, 15)
            .frame(maxWidth: .infinity)
            .foregroundStyle(isEnabled ? Color.white : TallyPalette.textSecondary)
            .background(
                RoundedRectangle(cornerRadius: TallyLayoutMetrics.controlRadius, style: .continuous)
                    .fill(primaryFill(isPressed: configuration.isPressed))
            )
            .overlay(
                RoundedRectangle(cornerRadius: TallyLayoutMetrics.controlRadius, style: .continuous)
                    .stroke(isEnabled ? Color.clear : TallyPalette.line, lineWidth: 1)
            )
            .scaleEffect(isEnabled && configuration.isPressed ? 0.985 : 1)
            .animation(.easeOut(duration: 0.16), value: configuration.isPressed)
            .shadow(color: Color.black.opacity(isEnabled ? 0.18 : 0), radius: 12, x: 0, y: 8)
    }

    private func primaryFill(isPressed: Bool) -> Color {
        guard isEnabled else {
            return Color.white.opacity(0.72)
        }

        return isPressed ? Color(hex: "#1F2733").opacity(0.92) : TallyPalette.dark
    }
}

struct TallySecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline.weight(.semibold))
            .lineLimit(1)
            .minimumScaleFactor(0.72)
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            .padding(.horizontal, 18)
            .padding(.vertical, 15)
            .frame(maxWidth: .infinity)
            .foregroundStyle(TallyPalette.textPrimary)
            .background(
                RoundedRectangle(cornerRadius: TallyLayoutMetrics.controlRadius, style: .continuous)
                    .fill(Color.white.opacity(0.95))
            )
            .overlay(
                RoundedRectangle(cornerRadius: TallyLayoutMetrics.controlRadius, style: .continuous)
                    .stroke(TallyPalette.line, lineWidth: 1)
            )
            .scaleEffect(configuration.isPressed ? 0.985 : 1)
            .animation(.easeOut(duration: 0.16), value: configuration.isPressed)
    }
}

struct TallyAmountText: View {
    enum Style {
        case hero
        case section
        case compact
    }

    let cents: Int64
    var style: Style = .section
    var color: Color = TallyPalette.textPrimary

    private var font: Font {
        switch style {
        case .hero:
            return .system(size: 44, weight: .black, design: .rounded)
        case .section:
            return .system(size: 24, weight: .bold, design: .rounded)
        case .compact:
            return .system(size: 16, weight: .semibold, design: .rounded)
        }
    }

    var body: some View {
        Text(TallyAmountCodec.display(cents: cents))
            .font(font)
            .foregroundStyle(color)
            .lineLimit(1)
            .minimumScaleFactor(0.75)
    }
}

struct TallyCategoryChip: View {
    let category: Category
    var isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: category.icon)
                    .font(.caption.weight(.semibold))

                Text(category.localizedName)
                    .font(.subheadline.weight(.semibold))
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .foregroundStyle(isSelected ? .white : TallyPalette.textPrimary)
            .background(
                Capsule()
                    .fill(isSelected ? Color(hex: category.tintHex) : Color.white.opacity(0.92))
            )
            .overlay(
                Capsule()
                    .stroke(isSelected ? Color.clear : TallyPalette.line, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }
}

struct TallyMiniStatCard: View {
    let title: String
    let value: String
    var tint: Color = TallyPalette.textPrimary

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.caption.weight(.medium))
                .foregroundStyle(TallyPalette.textSecondary)

            Text(value)
                .font(.system(size: 20, weight: .bold, design: .rounded))
                .foregroundStyle(tint)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(Color.white.opacity(0.82), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(TallyPalette.line, lineWidth: 1)
        )
    }
}

struct TallyInfoRow: View {
    let title: String
    let value: String

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Text(title)
                .font(.subheadline)
                .foregroundStyle(TallyPalette.textSecondary)

            Spacer(minLength: 12)

            Text(value)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(TallyPalette.textPrimary)
                .multilineTextAlignment(.trailing)
        }
    }
}

struct TallyHintBadge: View {
    let text: String
    var tint: Color = TallyPalette.accent

    var body: some View {
        Text(text)
            .font(.caption.weight(.semibold))
            .foregroundStyle(tint)
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(tint.opacity(0.12), in: Capsule())
    }
}

struct TallyRecordRow: View {
    let record: LedgerRecord
    let category: Category?

    private var accentColor: Color {
        category.map { Color(hex: $0.tintHex) } ?? (record.kind == .income ? TallyPalette.success : TallyPalette.accent)
    }

    var body: some View {
        HStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(accentColor.opacity(0.14))
                    .frame(width: 44, height: 44)

                Image(systemName: category?.icon ?? record.category.icon)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(accentColor)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(record.note)
                    .font(.headline.weight(.semibold))
                    .foregroundStyle(TallyPalette.textPrimary)
                    .lineLimit(1)

                HStack(spacing: 6) {
                    Text(category?.localizedName ?? record.category.localizedName)
                    Text("·")
                    Text(Self.recordTimeFormatter.string(from: record.occurredAt))
                }
                .font(.subheadline)
                .foregroundStyle(TallyPalette.textSecondary)
            }

            Spacer(minLength: 10)

            Text(TallyAmountCodec.signedDisplay(cents: record.amountCents, kind: record.kind))
                .font(.system(size: 16, weight: .bold, design: .rounded))
                .foregroundStyle(record.kind == .income ? TallyPalette.success : TallyPalette.danger)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.white.opacity(0.92), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(TallyPalette.line, lineWidth: 1)
        )
        .contentShape(Rectangle())
    }

    private static let recordTimeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = .autoupdatingCurrent
        formatter.setLocalizedDateFormatFromTemplate("Mdjm")
        return formatter
    }()
}

struct TallyBottomBarItem: Identifiable, Hashable {
    let id: String
    let title: String
    let systemImage: String
}

struct TallyBottomNavigationBar: View {
    let items: [TallyBottomBarItem]
    @Binding var selection: String

    var body: some View {
        HStack(spacing: 8) {
            ForEach(items) { item in
                let isSelected = selection == item.id
                Button {
                    selection = item.id
                } label: {
                    Image(systemName: item.systemImage)
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(isSelected ? TallyPalette.accentDeep : TallyPalette.textSecondary)
                    .frame(maxWidth: .infinity)
                    .frame(height: 42)
                    .background(
                        Circle()
                            .fill(isSelected ? Color.white.opacity(0.8) : Color.clear)
                            .frame(width: 40, height: 40)
                    )
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("root-tab-\(item.id)")
                .accessibilityLabel(item.title)
            }
        }
        .padding(10)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 999, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 999, style: .continuous)
                .stroke(Color.white.opacity(0.7), lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(0.12), radius: 18, x: 0, y: 10)
    }
}

struct QuickAddView: View {
    @ObservedObject var viewModel: QuickAddViewModel
    var launchMode: QuickAddLaunchMode = .text
    var isReceiptRecognitionEnabled = true
    let onClose: () -> Void
    let onSettings: () -> Void
    let onSaved: (LedgerRecord) -> Void

    @StateObject private var voiceInput = QuickAddVoiceInputController()
    @StateObject private var receiptInput = QuickAddReceiptInputController()
    @State private var didHandleInitialLaunchRequest = false
    @State private var receiptPhotoItem: PhotosPickerItem?
    @State private var isShowingCameraCapture = false
    @State private var receiptBatchItems: [ReceiptBatchDraftItem] = []
    @State private var isSavingReceiptBatch = false
    @State private var receiptBatchError: String?
    @FocusState private var isInputFocused: Bool

    var body: some View {
        GeometryReader { proxy in
            let viewportWidth = max(proxy.size.width, UIScreen.main.bounds.width)
            let horizontalInset = Self.visualHorizontalInset(for: viewportWidth)
            let contentWidth = max(0, viewportWidth - horizontalInset * 2)

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 20) {
                    TallyPageTopBar(
                        title: "快速记账".localized,
                        leadingSystemImage: "chevron.left",
                        trailingSystemImage: "gearshape",
                        leadingAccessibilityIdentifier: "quickadd-close-button",
                        trailingAccessibilityIdentifier: "quickadd-settings-button"
                    ) {
                        onClose()
                    } onTrailingTap: {
                        onSettings()
                    }

                    inputCard
                    if receiptBatchItems.isEmpty {
                        resultCard
                    } else {
                        receiptBatchCard
                    }
                }
                .frame(width: contentWidth, alignment: .leading)
                .offset(x: horizontalInset)
                .padding(.top, 12)
                .padding(.bottom, 40)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .background(TallyWarmBackground())
            .safeAreaInset(edge: .bottom) {
                if canShowSaveArea {
                    VStack(spacing: 10) {
                        saveButton
                        helperText
                    }
                    .padding(.horizontal, horizontalInset)
                    .padding(.top, 12)
                    .padding(.bottom, 10)
                    .background(
                        LinearGradient(
                            colors: [TallyPalette.background.opacity(0), TallyPalette.background.opacity(0.96)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                }
            }
        }
        .onChange(of: viewModel.draft) { _, newValue in
            if newValue != nil {
                isInputFocused = false
            }
        }
        .onChange(of: receiptPhotoItem) { _, newValue in
            guard let newValue else { return }
            Task {
                await processReceiptPhotoItem(newValue)
            }
        }
        .task {
            await viewModel.loadCategoriesIfNeeded()
        }
        .task(id: launchMode) {
            guard !didHandleInitialLaunchRequest else { return }
            didHandleInitialLaunchRequest = true
            await viewModel.loadCategoriesIfNeeded()
            await handleInitialLaunchMode()
        }
        .onDisappear {
            voiceInput.cancel()
        }
        .fullScreenCover(isPresented: $isShowingCameraCapture) {
            TallyCameraCaptureView { imageData in
                guard let imageData else { return }
                Task {
                    await processReceiptImageData(imageData, sourceLabel: "小票拍照".localized)
                }
            }
            .ignoresSafeArea()
        }
    }

    private static func visualHorizontalInset(for width: CGFloat) -> CGFloat {
        max(10, TallyLayoutMetrics.screenPadding(for: width) - 18)
    }

    private var inputCard: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("说一句就能记".localized)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(TallyPalette.textPrimary)

                    Text("金额、时间和分类会自动整理成一条待保存记录。".localized)
                        .font(.system(size: 13, weight: .regular))
                        .foregroundStyle(TallyPalette.textSecondary)
                }

                Spacer(minLength: 12)

                TallyHintBadge(
                    text: viewModel.currentKind == .income ? "收入".localized : "支出".localized,
                    tint: viewModel.currentKind == .income ? TallyPalette.success : TallyPalette.accentDeep
                )
            }

            HStack(spacing: 12) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 20, weight: .medium))
                    .foregroundStyle(TallyPalette.textSecondary)

                TextField("输入“咖啡 18”或“打车 32”".localized, text: $viewModel.inputText)
                    .font(.system(size: 18, weight: .medium))
                    .foregroundStyle(TallyPalette.textPrimary)
                    .focused($isInputFocused)
                    .accessibilityIdentifier("quickadd-input-field")
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 16)
            .background(Color.white, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .stroke(isInputFocused ? TallyPalette.accent : TallyPalette.line, lineWidth: 1.2)
            )

            VStack(alignment: .leading, spacing: 8) {
                Text("当前识别金额".localized)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(TallyPalette.textTertiary)

                Text(signedAmountText)
                    .font(.system(size: 46, weight: .bold, design: .rounded))
                    .foregroundStyle(viewModel.currentKind == .income ? TallyPalette.success : TallyPalette.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, 2)

            if shouldShowVoiceInteraction {
                voiceInteractionPanel
            } else {
                HStack(spacing: 24) {
                    voiceShortcut
                    cameraShortcut
                    receiptPhotoShortcut
                }
                .frame(maxWidth: .infinity)
            }

            if let voiceMessage = voiceInput.message {
                Text(voiceMessage)
                    .font(.footnote)
                    .foregroundStyle(voiceInput.isUnavailable ? TallyPalette.danger : TallyPalette.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityIdentifier("quickadd-voice-message")
            }

            if let receiptMessage = receiptInput.message {
                receiptStatusView(receiptMessage)
            }

            HStack(spacing: 10) {
                quickKindPill(for: .expense)
                quickKindPill(for: .income)
            }
        }
        .padding(24)
        .frame(maxWidth: .infinity, alignment: .leading)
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
                    .fill(TallyPalette.peach.opacity(0.16))
                    .frame(width: 180, height: 180)
                    .blur(radius: 28)
                    .offset(x: 100, y: -70)

                Circle()
                    .fill(TallyPalette.mint.opacity(0.18))
                    .frame(width: 170, height: 170)
                    .blur(radius: 28)
                    .offset(x: -90, y: 110)
            }
            .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        )
        .shadow(color: Color.black.opacity(0.08), radius: 24, x: 0, y: 14)
    }

    private var resultCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("待保存记录".localized)
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(TallyPalette.textPrimary)

                    Text("继续确认细节后保存到首页和统计。".localized)
                        .font(.system(size: 13, weight: .regular))
                        .foregroundStyle(TallyPalette.textSecondary)
                }

                Spacer()

                if viewModel.isParsing {
                    ProgressView()
                        .controlSize(.small)
                } else {
                    TallyHintBadge(
                        text: statusText,
                        tint: viewModel.currentKind == .income ? TallyPalette.success : TallyPalette.accent
                    )
                }
            }

            HStack(spacing: 10) {
                resultPill(text: selectedCategoryName, tint: selectedCategoryTint)
                resultPill(text: detailTimeText, tint: TallyPalette.blueGray)
                resultPill(text: viewModel.currentKind.title, tint: viewModel.currentKind == .income ? TallyPalette.mint : TallyPalette.peach)
            }

            VStack(spacing: 14) {
                TallyInlineField(label: "金额".localized) {
                    TextField("0".localized, text: $viewModel.amountText)
                        .keyboardType(.decimalPad)
                        .multilineTextAlignment(.trailing)
                        .foregroundStyle(TallyPalette.textPrimary)
                        .accessibilityIdentifier("quickadd-amount-field")
                }

                TallyInlineField(label: "备注".localized) {
                    TextField(
                        viewModel.currentKind == .income ? "这笔收入来自哪里".localized : "这笔花在哪儿了".localized,
                        text: $viewModel.noteText
                    )
                        .multilineTextAlignment(.trailing)
                        .foregroundStyle(TallyPalette.textPrimary)
                        .accessibilityIdentifier("quickadd-note-field")
                }
            }
            .padding(18)
            .background(Color.white.opacity(0.92), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(TallyPalette.line, lineWidth: 1)
            )

            DatePicker(
                "时间".localized,
                selection: $viewModel.occurredAt,
                displayedComponents: [.date, .hourAndMinute]
            )
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(TallyPalette.textPrimary)
            .tint(TallyPalette.accent)
            .accessibilityIdentifier("quickadd-date-picker")

            VStack(alignment: .leading, spacing: 12) {
                Text("分类".localized)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(TallyPalette.textPrimary)

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(viewModel.categories) { category in
                            TallyCategoryChip(
                                category: category,
                                isSelected: category.id == viewModel.selectedCategoryId
                            ) {
                                viewModel.selectedCategoryId = category.id
                            }
                            .accessibilityIdentifier("quickadd-category-\(category.id.uuidString)")
                        }
                    }
                    .padding(.vertical, 1)
                }
                .accessibilityIdentifier("quickadd-category-scroll")
            }

            if let message = viewModel.parseError ?? viewModel.saveError {
                Text(message)
                    .font(.footnote)
                    .foregroundStyle(viewModel.saveError != nil ? TallyPalette.danger : TallyPalette.textSecondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .tallyCard()
    }

    private var saveButton: some View {
        Button {
            Task {
                if receiptBatchItems.isEmpty {
                    if let record = await viewModel.saveDraft() {
                        onSaved(record)
                        isInputFocused = false
                    }
                } else {
                    await saveSelectedReceiptBatch()
                }
            }
        } label: {
            HStack {
                if viewModel.isSaving || isSavingReceiptBatch {
                    ProgressView()
                        .tint(.white)
                }

                Text(saveButtonTitle)
            }
        }
        .buttonStyle(TallyPrimaryButtonStyle())
        .disabled(isSaveDisabled)
        .accessibilityIdentifier("quickadd-save-button")
    }

    private var helperText: some View {
        Text(receiptBatchItems.isEmpty ? "文本、语音、账单截图都会整理成同一张待确认草稿。".localized : "只保存已勾选账单，未勾选的会被忽略。".localized)
            .font(.system(size: 12, weight: .medium))
            .foregroundStyle(TallyPalette.textSecondary)
            .frame(maxWidth: .infinity, alignment: .center)
    }

    private var receiptBatchCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("识别到 \(receiptBatchItems.count) 条账单".localized)
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(TallyPalette.textPrimary)

                    Text("确认分类后可一次保存，金额或商户不准的先取消勾选。".localized)
                        .font(.system(size: 13, weight: .regular))
                        .foregroundStyle(TallyPalette.textSecondary)
                }

                Spacer()

                TallyHintBadge(text: "\(selectedReceiptBatchCount)/\(receiptBatchItems.count)", tint: TallyPalette.accent)
            }

            VStack(spacing: 10) {
                ForEach($receiptBatchItems) { $item in
                    ReceiptBatchDraftRow(
                        item: $item,
                        categories: viewModel.categories(for: item.kind),
                        selectedCategoryName: viewModel.category(id: item.categoryID)?.localizedName ?? "未分类".localized,
                        selectedCategoryTintHex: viewModel.category(id: item.categoryID)?.tintHex ?? "#DDE7EF"
                    )
                }
            }
            .accessibilityIdentifier("quickadd-receipt-batch-list")

            if let receiptBatchError {
                Text(receiptBatchError)
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(TallyPalette.danger)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .tallyCard()
        .accessibilityIdentifier("quickadd-receipt-batch-card")
    }

    private var canShowSaveArea: Bool {
        viewModel.canSave || viewModel.isSaving || !receiptBatchItems.isEmpty || isSavingReceiptBatch
    }

    private var selectedReceiptBatchCount: Int {
        receiptBatchItems.filter(\.isSelected).count
    }

    private var saveButtonTitle: String {
        if isSavingReceiptBatch || viewModel.isSaving {
            return "保存中...".localized
        }
        if receiptBatchItems.isEmpty {
            return "保存这笔".localized
        }
        return "保存 \(selectedReceiptBatchCount) 笔".localized
    }

    private var isSaveDisabled: Bool {
        if receiptBatchItems.isEmpty {
            return !viewModel.canSave
        }
        return isSavingReceiptBatch || selectedReceiptBatchCount == 0
    }

    private var signedAmountText: String {
        guard let cents = TallyAmountCodec.cents(from: viewModel.amountText) else {
            return TallyAmountCodec.zeroDisplay(kind: viewModel.currentKind)
        }
        return TallyAmountCodec.signedDisplay(cents: cents, kind: viewModel.currentKind)
    }

    private var statusText: String {
        if let draft = viewModel.draft {
            return draft.needsUserConfirmation ? "已识别".localized : "已确认".localized
        }
        return viewModel.inputText.isEmpty ? "未识别".localized : "待确认".localized
    }

    private var selectedCategoryName: String {
        viewModel.categories.first(where: { $0.id == viewModel.selectedCategoryId })?.localizedName ?? "未分类".localized
    }

    private var selectedCategoryTint: Color {
        let tintHex = viewModel.categories.first(where: { $0.id == viewModel.selectedCategoryId })?.tintHex ?? "#DDE7EF"
        return Color(hex: tintHex)
    }

    private var detailTimeText: String {
        Self.detailTimeFormatter.string(from: viewModel.occurredAt)
    }

    private var shouldShowVoiceInteraction: Bool {
        launchMode == .voice || voiceInput.isListening || voiceInput.message != nil || !voiceInput.transcript.isEmpty
    }

    private var voiceInteractionPanel: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                Image(systemName: voiceInput.isListening ? "waveform" : "sparkles")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(Color.white)
                    .frame(width: 30, height: 30)
                    .background(TallyPalette.dark, in: Circle())

                VStack(alignment: .leading, spacing: 2) {
                    Text(voicePanelTitle)
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .foregroundStyle(TallyPalette.textPrimary)

                    Text(voicePanelSubtitle)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(TallyPalette.textSecondary)
                }

                Spacer(minLength: 10)

                if voiceInput.isListening {
                    Button {
                        voiceInput.cancel()
                    } label: {
                        Text("取消".localized)
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(TallyPalette.textSecondary)
                            .padding(.horizontal, 11)
                            .padding(.vertical, 7)
                            .background(Color.white.opacity(0.78), in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }

            if !voiceInput.transcript.isEmpty {
                Text(voiceInput.transcript)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(TallyPalette.textPrimary)
                    .lineLimit(3)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 12)
                    .background(Color.white.opacity(0.72), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            }

            Button {
                Task {
                    await handleVoiceShortcutTap()
                }
            } label: {
                HStack(spacing: 12) {
                    VoiceInputWaveformView(isActive: voiceInput.isListening)
                        .frame(minWidth: 0, maxWidth: .infinity)

                    Image(systemName: voiceInput.isListening ? "checkmark" : "mic.fill")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundStyle(Color.white.opacity(0.94))
                }
                .padding(.horizontal, 24)
                .frame(height: 60)
                .background(voiceInput.isListening ? Color(hex: "#3A9CF5") : TallyPalette.dark, in: Capsule())
                .overlay(
                    Capsule()
                        .stroke(Color.white.opacity(0.18), lineWidth: 1)
                )
                .shadow(color: (voiceInput.isListening ? Color(hex: "#3A9CF5") : TallyPalette.dark).opacity(0.22), radius: 16, x: 0, y: 10)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("quickadd-voice-button")
            .accessibilityLabel(voiceInput.isListening ? "完成语音输入".localized : "开始语音输入".localized)

            HStack {
                Text(voiceInput.isListening ? "轻点结束并整理成记账草稿".localized : "点一下开始说，系统会自动整理金额和备注".localized)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(TallyPalette.textSecondary)

                Spacer(minLength: 10)

                Text(voiceInput.statusText)
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(voiceInput.isUnavailable ? TallyPalette.danger : TallyPalette.success)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(TallyPalette.mint.opacity(0.5))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(Color.white.opacity(0.78), lineWidth: 1)
        )
    }

    private var voicePanelTitle: String {
        if voiceInput.isListening {
            return "正在转成文字".localized
        }
        if voiceInput.isUnavailable {
            return "语音权限需要处理".localized
        }
        return "说一句，自动填入".localized
    }

    private var voicePanelSubtitle: String {
        if voiceInput.isListening {
            return "例如：午饭 28，或者昨天打车 42。".localized
        }
        if !voiceInput.transcript.isEmpty {
            return "识别结果已经填入上方输入框。".localized
        }
        return "说完后轻点波形，Tally 会整理成草稿。".localized
    }

    private var voiceShortcut: some View {
        Button {
            Task {
                await handleVoiceShortcutTap()
            }
        } label: {
            VStack(spacing: 8) {
                Image(systemName: voiceInput.isListening ? "waveform" : "mic")
                    .font(.system(size: 20, weight: .medium))
                    .foregroundStyle(voiceInput.isListening ? Color(hex: "#3A9CF5") : TallyPalette.success)
                    .frame(width: 52, height: 52)
                    .background(Color.white.opacity(0.72), in: Circle())
                    .overlay(
                        Circle()
                            .stroke((voiceInput.isListening ? Color(hex: "#3A9CF5") : TallyPalette.mint).opacity(0.72), lineWidth: 1)
                    )

                Text("语音".localized)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(TallyPalette.textSecondary)

                Text(voiceInput.statusText)
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(voiceInput.isListening ? Color(hex: "#3A9CF5") : TallyPalette.success)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background((voiceInput.isListening ? Color(hex: "#D8ECFF") : TallyPalette.mint).opacity(0.72), in: Capsule())
            }
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("quickadd-voice-button")
        .accessibilityLabel(voiceInput.isListening ? "完成语音输入".localized : "开始语音输入".localized)
    }

    private var cameraShortcut: some View {
        Button {
            guard isReceiptRecognitionEnabled else {
                receiptInput.showMessage("账单识别 Beta 已关闭，可在我的页重新开启。".localized, isError: true)
                return
            }

            if AppRuntime.isUITesting {
                applyUITestReceiptInput(sourceLabel: "拍照".localized)
                return
            }

            guard UIImagePickerController.isSourceTypeAvailable(.camera) else {
                receiptInput.showMessage("当前设备没有可用相机，可以先用账单截图导入。".localized, isError: true)
                return
            }

            presentCameraCapture()
        } label: {
            quickShortcut(
                symbol: "camera",
                title: "拍照".localized,
                status: receiptInput.isProcessing ? "识别中".localized : "识别".localized
            )
        }
        .buttonStyle(.plain)
        .disabled(receiptInput.isProcessing)
        .accessibilityIdentifier("quickadd-camera-receipt-button")
        .accessibilityLabel("拍照识别小票".localized)
    }

    @ViewBuilder
    private var receiptPhotoShortcut: some View {
        if AppRuntime.isUITesting || !isReceiptRecognitionEnabled {
            Button {
                guard isReceiptRecognitionEnabled else {
                    receiptInput.showMessage("账单识别 Beta 已关闭，可在我的页重新开启。".localized, isError: true)
                    return
                }
                applyUITestReceiptBatchInput(sourceLabel: "账单".localized)
            } label: {
                quickShortcut(
                    symbol: "photo.on.rectangle",
                    title: "账单".localized,
                    status: receiptInput.isProcessing ? "识别中".localized : "识别".localized
                )
            }
            .buttonStyle(.plain)
            .disabled(receiptInput.isProcessing)
            .accessibilityIdentifier("quickadd-receipt-photo-button")
            .accessibilityLabel("账单截图识别".localized)
        } else {
            let status = receiptInput.isProcessing ? "识别中".localized : "识别".localized
            PhotosPicker(selection: $receiptPhotoItem, matching: .images) {
                quickShortcut(
                    symbol: "photo.on.rectangle",
                    title: "账单".localized,
                    status: status
                )
            }
            .buttonStyle(.plain)
            .disabled(receiptInput.isProcessing)
            .accessibilityIdentifier("quickadd-receipt-photo-picker")
            .accessibilityLabel("选择账单截图识别".localized)
        }
    }

    private func quickShortcut(symbol: String, title: String, status: String) -> some View {
        VStack(spacing: 8) {
            Image(systemName: symbol)
                .font(.system(size: 20, weight: .medium))
                .foregroundStyle(receiptInput.isProcessing && (title == "拍照".localized || title == "账单".localized) ? TallyPalette.textTertiary : TallyPalette.textPrimary)
                .frame(width: 52, height: 52)
                .background(Color.white.opacity(0.62), in: Circle())
                .overlay(
                    Circle()
                        .stroke(Color.white.opacity(0.72), lineWidth: 1)
                )

            Text(title)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(TallyPalette.textSecondary)

            Text(status)
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(status == "识别中".localized ? TallyPalette.success : TallyPalette.textTertiary)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background((status == "识别中".localized ? TallyPalette.mint : TallyPalette.line), in: Capsule())
        }
    }

    private func receiptStatusView(_ message: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: receiptInput.isProcessing ? "doc.text.viewfinder" : "checkmark.seal.fill")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(receiptInput.isError ? TallyPalette.danger : TallyPalette.success)

                Text(message)
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(receiptInput.isError ? TallyPalette.danger : TallyPalette.textSecondary)
                    .lineLimit(2)
            }

            if !receiptInput.previewText.isEmpty {
                Text(receiptInput.previewText)
                    .font(.system(size: 12, weight: .regular))
                    .foregroundStyle(TallyPalette.textTertiary)
                    .lineLimit(2)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(Color.white.opacity(0.68), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .accessibilityIdentifier("quickadd-receipt-message")
    }

    private func quickKindPill(for kind: RecordKind) -> some View {
        let isSelected = viewModel.currentKind == kind
        return Button {
            viewModel.currentKind = kind
        } label: {
            Text(kind.title)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(isSelected ? .white : TallyPalette.textPrimary)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(
                    Capsule()
                        .fill(isSelected ? TallyPalette.accentDeep : Color.white.opacity(0.88))
                )
                .overlay(
                    Capsule()
                        .stroke(isSelected ? Color.clear : TallyPalette.line, lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("quickadd-kind-\(kind.rawValue)-button")
    }

    private func resultPill(text: String, tint: Color) -> some View {
        Text(text)
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(TallyPalette.textPrimary)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(tint.opacity(0.82), in: Capsule())
    }

    private func handleVoiceShortcutTap() async {
        if voiceInput.isListening {
            let transcript = voiceInput.stop()
            applyVoiceTranscript(transcript)
            return
        }

        await startVoiceInput()
    }

    private func startVoiceInput() async {
        let transcript = await voiceInput.start()
        applyVoiceTranscript(transcript)
    }

    private func applyVoiceTranscript(_ transcript: String) {
        let trimmed = transcript.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        viewModel.inputText = trimmed
        applyVoiceFallbackIfNeeded(trimmed)
        isInputFocused = false
    }

    private func applyVoiceFallbackIfNeeded(_ transcript: String) {
        guard AppRuntime.isUITesting else { return }
        guard transcript.contains("午饭") else { return }
        viewModel.applyUITestVoiceDraft(transcript: transcript)
    }

    private func handleInitialLaunchMode() async {
        switch launchMode {
        case .text:
            return
        case .voice:
            await startVoiceInput()
        case .camera:
            guard isReceiptRecognitionEnabled else {
                receiptInput.showMessage("账单识别 Beta 已关闭，可在我的页重新开启。".localized, isError: true)
                return
            }

            if AppRuntime.isUITesting {
                applyUITestReceiptInput(sourceLabel: "拍照".localized)
            } else if UIImagePickerController.isSourceTypeAvailable(.camera) {
                await presentCameraCaptureAfterLaunchTransition()
            } else {
                receiptInput.showMessage("当前设备没有可用相机，可以先用账单截图导入。".localized, isError: true)
            }
        case .receipt:
            guard isReceiptRecognitionEnabled else {
                receiptInput.showMessage("账单识别 Beta 已关闭，可在我的页重新开启。".localized, isError: true)
                return
            }

            if AppRuntime.isUITesting {
                applyUITestReceiptBatchInput(sourceLabel: "账单".localized)
            } else {
                receiptInput.showMessage("点“账单”选择支付截图，Tally 会识别金额并生成草稿。".localized, isError: false)
            }
        }
    }

    private func processReceiptPhotoItem(_ item: PhotosPickerItem) async {
        defer { receiptPhotoItem = nil }

        do {
            guard let imageData = try await item.loadTransferable(type: Data.self) else {
                receiptInput.showMessage("没有读取到图片内容，请换一张清晰截图。".localized, isError: true)
                return
            }

            await processReceiptImageData(imageData, sourceLabel: "账单截图".localized)
        } catch {
            receiptInput.showMessage("读取图片失败，请重新选择。".localized, isError: true)
        }
    }

    private func processReceiptImageData(_ imageData: Data, sourceLabel: String) async {
        let outcome = await receiptInput.recognize(imageData: imageData, sourceLabel: sourceLabel)
        guard let outcome else { return }

        applyReceiptRecognitionOutcome(outcome)
        isInputFocused = false
    }

    private func applyUITestReceiptInput(sourceLabel: String) {
        let result = receiptInput.applyUITestResult(sourceLabel: sourceLabel)
        receiptBatchItems = []
        receiptBatchError = nil
        viewModel.inputText = result.inputText
        isInputFocused = false
    }

    private func applyUITestReceiptBatchInput(sourceLabel: String) {
        let outcome = receiptInput.applyUITestBatchResult(sourceLabel: sourceLabel)
        applyReceiptRecognitionOutcome(outcome)
        isInputFocused = false
    }

    private func applyReceiptRecognitionOutcome(_ outcome: ReceiptRecognitionOutcome) {
        if outcome.transactions.count > 1 {
            receiptBatchItems = outcome.transactions.map(makeReceiptBatchItem(from:))
            receiptBatchError = nil
            viewModel.clearReceiptBatchSourceDraft()
            return
        }

        receiptBatchItems = []
        receiptBatchError = nil
        viewModel.inputText = outcome.singleResult.inputText
    }

    private func makeReceiptBatchItem(from candidate: ReceiptTransactionCandidate) -> ReceiptBatchDraftItem {
        let categoryID = viewModel.category(id: candidate.suggestedCategoryID)?.id
            ?? viewModel.defaultCategoryID(for: candidate.kind)
        return ReceiptBatchDraftItem(
            merchant: candidate.merchant,
            sourceCategory: candidate.sourceCategory,
            timeText: candidate.timeText,
            amountCents: candidate.amountCents,
            kind: candidate.kind,
            occurredAt: candidate.occurredAt,
            categoryID: categoryID,
            suggestedCategoryID: candidate.suggestedCategoryID,
            sourceText: candidate.sourceText,
            confidence: candidate.confidence
        )
    }

    private func saveSelectedReceiptBatch() async {
        guard !isSavingReceiptBatch else { return }
        let selectedItems = receiptBatchItems.filter(\.isSelected)
        guard !selectedItems.isEmpty else {
            receiptBatchError = "请至少选择一条账单。".localized
            return
        }

        isSavingReceiptBatch = true
        receiptBatchError = nil
        var failedItems: [ReceiptBatchDraftItem] = []
        var savedRecords: [LedgerRecord] = []

        for item in selectedItems {
            guard let categoryID = item.categoryID else {
                var failed = item
                failed.errorMessage = "缺少分类，请先选择分类。".localized
                failedItems.append(failed)
                continue
            }

            let now = Date()
            let draft = RecordDraft(
                sourceText: item.sourceText,
                kind: item.kind,
                amountCents: item.amountCents,
                categoryID: categoryID,
                suggestedCategoryID: item.suggestedCategoryID,
                note: item.merchant,
                occurredAt: item.occurredAt,
                createdAt: now,
                updatedAt: now
            )

            do {
                let saved = try await viewModel.saveReceiptDraft(draft)
                savedRecords.append(saved)
            } catch {
                var failed = item
                failed.errorMessage = error.localizedDescription
                failedItems.append(failed)
            }
        }

        isSavingReceiptBatch = false
        receiptBatchItems = failedItems

        if let firstSaved = savedRecords.first, failedItems.isEmpty {
            onSaved(firstSaved)
            isInputFocused = false
        } else if !savedRecords.isEmpty {
            receiptBatchError = "已保存 \(savedRecords.count) 条，\(failedItems.count) 条失败，请检查后重试。".localized
        } else {
            receiptBatchError = failedItems.first?.errorMessage ?? "保存失败，请重试。".localized
        }
    }

    private func presentCameraCapture() {
        isInputFocused = false
        isShowingCameraCapture = true
    }

    private func presentCameraCaptureAfterLaunchTransition() async {
        do {
            try await Task.sleep(nanoseconds: 450_000_000)
        } catch {
            return
        }

        guard !Task.isCancelled else { return }
        await MainActor.run {
            presentCameraCapture()
        }
    }

    private static let detailTimeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = .autoupdatingCurrent
        formatter.setLocalizedDateFormatFromTemplate("Mdjm")
        return formatter
    }()
}

private struct ReceiptBatchDraftItem: Identifiable, Equatable {
    var id = UUID()
    var merchant: String
    var sourceCategory: String?
    var timeText: String?
    var amountCents: Int64
    var kind: RecordKind
    var occurredAt: Date
    var categoryID: UUID?
    var suggestedCategoryID: UUID?
    var sourceText: String
    var confidence: Double
    var isSelected = true
    var errorMessage: String?
}

private struct ReceiptBatchDraftRow: View {
    @Binding var item: ReceiptBatchDraftItem
    let categories: [Category]
    let selectedCategoryName: String
    let selectedCategoryTintHex: String

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 12) {
                Button {
                    item.isSelected.toggle()
                } label: {
                    Image(systemName: item.isSelected ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 22, weight: .semibold))
                        .foregroundStyle(item.isSelected ? TallyPalette.success : TallyPalette.textTertiary)
                        .frame(width: 32, height: 32)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("quickadd-receipt-batch-toggle-\(item.id.uuidString)")

                VStack(alignment: .leading, spacing: 5) {
                    Text(item.merchant)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(TallyPalette.textPrimary)
                        .lineLimit(2)

                    HStack(spacing: 6) {
                        if let sourceCategory = item.sourceCategory {
                            receiptMetaPill(sourceCategory, tint: TallyPalette.blueGray)
                        }
                        if let timeText = item.timeText {
                            receiptMetaPill(timeText, tint: TallyPalette.mint)
                        }
                        receiptMetaPill(item.kind.title, tint: item.kind == .income ? TallyPalette.mint : TallyPalette.peach)
                    }
                }

                Spacer(minLength: 8)

                Text(TallyAmountCodec.signedDisplay(cents: item.amountCents, kind: item.kind))
                    .font(.system(size: 17, weight: .bold, design: .rounded))
                    .foregroundStyle(item.kind == .income ? TallyPalette.success : TallyPalette.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.82)
            }

            HStack(spacing: 10) {
                Menu {
                    ForEach(categories) { category in
                        Button(category.localizedName) {
                            item.categoryID = category.id
                        }
                    }
                } label: {
                    HStack(spacing: 7) {
                        Circle()
                            .fill(Color(hex: selectedCategoryTintHex))
                            .frame(width: 9, height: 9)

                        Text(selectedCategoryName)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(TallyPalette.textPrimary)

                        Image(systemName: "chevron.down")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(TallyPalette.textTertiary)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(Color.white.opacity(0.92), in: Capsule())
                }
                .buttonStyle(.plain)
                .disabled(categories.isEmpty)
                .accessibilityIdentifier("quickadd-receipt-batch-category-\(item.id.uuidString)")

                Spacer()

                Text("\(Int(item.confidence * 100))%")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(TallyPalette.textTertiary)
            }

            if let errorMessage = item.errorMessage {
                Text(errorMessage)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(TallyPalette.danger)
            }
        }
        .padding(14)
        .background(Color.white.opacity(item.isSelected ? 0.92 : 0.58), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(item.isSelected ? TallyPalette.accent.opacity(0.34) : TallyPalette.line, lineWidth: 1)
        )
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("quickadd-receipt-batch-row-\(item.id.uuidString)")
    }

    private func receiptMetaPill(_ text: String, tint: Color) -> some View {
        Text(text)
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(TallyPalette.textSecondary)
            .lineLimit(1)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(tint.opacity(0.72), in: Capsule())
    }
}

@MainActor
private final class QuickAddReceiptInputController: ObservableObject {
    @Published private(set) var isProcessing = false
    @Published private(set) var isError = false
    @Published private(set) var message: String?
    @Published private(set) var previewText = ""

    private let ocrService = OCRService()
    private let receiptParseService = ReceiptParseService()

    func recognize(imageData: Data, sourceLabel: String) async -> ReceiptRecognitionOutcome? {
        isProcessing = true
        isError = false
        message = "正在识别\(sourceLabel)...".localized
        previewText = ""
        await TallyLedgerEnvironment.sharedStore.recordAnalyticsEvent(
            .ocrStarted,
            payload: ["source": sourceLabel, "bytes": "\(imageData.count)"]
        )
        defer { isProcessing = false }

        do {
            let recognizedLines = try await ocrService.recognizeLines(from: imageData)
            let lines = recognizedLines.map(\.text)
            let result = receiptParseService.parse(lines: lines, sourceLabel: sourceLabel)
            let transactions = receiptParseService.parseTransactions(
                lines: recognizedLines,
                sourceLabel: sourceLabel
            )
            previewText = result.previewText
            message = transactions.count > 1
                ? "已识别 \(transactions.count) 条账单，请确认后批量保存。".localized
                : "已识别账单，草稿已经填入输入框。".localized
            isError = false
            await TallyLedgerEnvironment.sharedStore.recordAnalyticsEvent(
                .ocrSucceeded,
                payload: ["source": sourceLabel, "line_count": "\(lines.count)"]
            )
            return ReceiptRecognitionOutcome(singleResult: result, transactions: transactions)
        } catch {
            let fallbackText = receiptParseService.fallbackInput(from: imageData, sourceLabel: sourceLabel)
            previewText = ""
            isError = true
            message = error.localizedDescription
            await TallyLedgerEnvironment.sharedStore.recordAnalyticsEvent(
                .ocrFailed,
                payload: ["source": sourceLabel, "error": error.localizedDescription]
            )
            guard let fallbackText else { return nil }
            return ReceiptRecognitionOutcome(singleResult: fallbackText, transactions: [])
        }
    }

    func applyUITestResult(sourceLabel: String) -> ReceiptRecognitionResult {
        let result = receiptParseService.parse(
            lines: [
                "微信支付",
                "商户 鱼小馆",
                "支付金额 ￥36.80",
                "付款时间 今天 12:32"
            ],
            sourceLabel: sourceLabel
        )
        previewText = result.previewText
        message = "已识别账单，草稿已经填入输入框。".localized
        isError = false
        Task {
            await TallyLedgerEnvironment.sharedStore.recordAnalyticsEvent(.ocrStarted, payload: ["source": sourceLabel, "mode": "ui_test"])
            await TallyLedgerEnvironment.sharedStore.recordAnalyticsEvent(.ocrSucceeded, payload: ["source": sourceLabel, "mode": "ui_test"])
        }
        return result
    }

    func applyUITestBatchResult(sourceLabel: String) -> ReceiptRecognitionOutcome {
        let lines = Self.uiTestBillListLines()
        let singleResult = receiptParseService.parse(lines: lines.map(\.text), sourceLabel: sourceLabel)
        let transactions = receiptParseService.parseTransactions(
            lines: lines,
            sourceLabel: sourceLabel,
            referenceDate: Date(timeIntervalSince1970: 1_747_219_500)
        )
        previewText = transactions.prefix(3).map { "\($0.merchant) \($0.rawAmount)" }.joined(separator: " / ")
        message = "已识别 \(transactions.count) 条账单，请确认后批量保存。".localized
        isError = false
        Task {
            await TallyLedgerEnvironment.sharedStore.recordAnalyticsEvent(.ocrStarted, payload: ["source": sourceLabel, "mode": "ui_test_batch"])
            await TallyLedgerEnvironment.sharedStore.recordAnalyticsEvent(.ocrSucceeded, payload: ["source": sourceLabel, "mode": "ui_test_batch"])
        }
        return ReceiptRecognitionOutcome(singleResult: singleResult, transactions: transactions)
    }

    func showMessage(_ message: String, isError: Bool) {
        self.message = message
        self.isError = isError
        previewText = ""
    }

    private static func uiTestBillListLines() -> [OCRRecognizedLine] {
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

private struct TallyCameraCaptureView: UIViewControllerRepresentable {
    let onComplete: (Data?) -> Void

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.delegate = context.coordinator
        picker.allowsEditing = false
        return picker
    }

    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator(onComplete: onComplete)
    }

    final class Coordinator: NSObject, UINavigationControllerDelegate, UIImagePickerControllerDelegate {
        let onComplete: (Data?) -> Void

        init(onComplete: @escaping (Data?) -> Void) {
            self.onComplete = onComplete
        }

        func imagePickerController(
            _ picker: UIImagePickerController,
            didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]
        ) {
            let image = info[.originalImage] as? UIImage
            picker.dismiss(animated: true) {
                self.onComplete(image?.jpegData(compressionQuality: 0.9))
            }
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            picker.dismiss(animated: true) {
                self.onComplete(nil)
            }
        }
    }
}

@MainActor
private final class QuickAddVoiceInputController: ObservableObject {
    enum State: Equatable {
        case idle
        case requestingPermission
        case recording
        case unavailable(String)
    }

    @Published private(set) var state: State = .idle
    @Published private(set) var transcript = ""
    @Published private(set) var message: String?

    private let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "zh_CN")) ?? SFSpeechRecognizer()
    private let audioEngine = AVAudioEngine()
    private var recognitionRequest: SFSpeechAudioBufferRecognitionRequest?
    private var recognitionTask: SFSpeechRecognitionTask?

    var isRecording: Bool {
        state == .recording
    }

    var isListening: Bool {
        state == .recording || state == .requestingPermission
    }

    var isUnavailable: Bool {
        if case .unavailable = state { return true }
        return false
    }

    var statusText: String {
        switch state {
        case .idle:
            return "轻点说".localized
        case .requestingPermission:
            return "准备中".localized
        case .recording:
            return "输入中".localized
        case .unavailable:
            return "需授权".localized
        }
    }

    func start() async -> String {
        cancel()
        transcript = ""
        message = nil
        await TallyLedgerEnvironment.sharedStore.recordAnalyticsEvent(.voiceInputStarted)

        if AppRuntime.isUITesting {
            transcript = "午饭 28"
            message = "已从 UI 测试语音生成文字。".localized
            state = .idle
            await TallyLedgerEnvironment.sharedStore.recordAnalyticsEvent(
                .voiceInputFinished,
                payload: ["transcript_length": "\(transcript.count)", "mode": "ui_test"]
            )
            return transcript
        }

        state = .requestingPermission

        guard recognizer != nil else {
            return fail("当前系统暂不支持语音识别。".localized)
        }

        let speechStatus = await speechAuthorizationStatus()
        guard speechStatus == .authorized else {
            return fail("请在系统设置中允许 Tally 使用语音识别。".localized)
        }

        let microphoneAllowed = await microphonePermissionAllowed()
        guard microphoneAllowed else {
            return fail("请在系统设置中允许 Tally 使用麦克风。".localized)
        }

        do {
            try beginAudioRecognition()
            message = "正在把你的语音转成文字。".localized
            return ""
        } catch {
            return fail(error.localizedDescription)
        }
    }

    func stop() -> String {
        let finalTranscript = transcript
        stopAudioRecognition(cancelTask: false)
        state = .idle
        message = finalTranscript.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? "没有听到可用内容，可以再试一次。".localized
            : "语音已整理成文字，已填入输入框。".localized
        Task {
            await TallyLedgerEnvironment.sharedStore.recordAnalyticsEvent(
                .voiceInputFinished,
                payload: ["transcript_length": "\(finalTranscript.count)"]
            )
        }
        return finalTranscript
    }

    func cancel() {
        stopAudioRecognition(cancelTask: true)
        if state == .recording || state == .requestingPermission {
            state = .idle
        }
    }

    private func beginAudioRecognition() throws {
        let audioSession = AVAudioSession.sharedInstance()
        try audioSession.setCategory(.record, mode: .measurement, options: [.duckOthers])
        try audioSession.setActive(true, options: .notifyOthersOnDeactivation)

        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        recognitionRequest = request

        guard let recognizer else {
            throw VoiceInputError.speechRecognizerUnavailable
        }

        recognitionTask = recognizer.recognitionTask(with: request) { [weak self] result, error in
            Task { @MainActor in
                guard let self else { return }

                if let result {
                    self.transcript = result.bestTranscription.formattedString
                }

                if error != nil || result?.isFinal == true {
                    self.stopAudioRecognition(cancelTask: false)
                    if self.state == .recording {
                        self.state = .idle
                    }
                }
            }
        }

        let inputNode = audioEngine.inputNode
        let recordingFormat = inputNode.outputFormat(forBus: 0)
        guard recordingFormat.sampleRate > 0, recordingFormat.channelCount > 0 else {
            throw VoiceInputError.microphoneInputUnavailable
        }

        inputNode.removeTap(onBus: 0)
        inputNode.installTap(onBus: 0, bufferSize: 1024, format: recordingFormat) { [weak request] buffer, _ in
            request?.append(buffer)
        }

        audioEngine.prepare()
        try audioEngine.start()
        state = .recording
    }

    private func stopAudioRecognition(cancelTask: Bool) {
        if audioEngine.isRunning {
            audioEngine.stop()
        }

        audioEngine.inputNode.removeTap(onBus: 0)
        recognitionRequest?.endAudio()
        recognitionRequest = nil

        if cancelTask {
            recognitionTask?.cancel()
        } else {
            recognitionTask?.finish()
        }
        recognitionTask = nil

        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    private func speechAuthorizationStatus() async -> SFSpeechRecognizerAuthorizationStatus {
        await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { status in
                continuation.resume(returning: status)
            }
        }
    }

    private func microphonePermissionAllowed() async -> Bool {
        await withCheckedContinuation { continuation in
            if #available(iOS 17.0, *) {
                AVAudioApplication.requestRecordPermission { allowed in
                    continuation.resume(returning: allowed)
                }
            } else {
                AVAudioSession.sharedInstance().requestRecordPermission { allowed in
                    continuation.resume(returning: allowed)
                }
            }
        }
    }

    private func fail(_ message: String) -> String {
        self.message = message
        state = .unavailable(message)
        return ""
    }
}

private enum VoiceInputError: LocalizedError {
    case speechRecognizerUnavailable
    case microphoneInputUnavailable

    var errorDescription: String? {
        switch self {
        case .speechRecognizerUnavailable:
            return "当前系统暂不支持语音识别。".localized
        case .microphoneInputUnavailable:
            return "当前麦克风输入不可用，请在真机上重试或检查系统权限。".localized
        }
    }
}

private struct VoiceInputWaveformView: View {
    let isActive: Bool

    @State private var animates = false

    private let barHeights: [CGFloat] = [
        12, 18, 10, 22, 16, 28, 14, 34, 20, 13,
        30, 18, 42, 26, 16, 36, 20, 12, 28, 18,
        34, 16, 11, 24, 14, 30, 18, 12
    ]

    var body: some View {
        GeometryReader { proxy in
            let spacing = min(5, max(2.5, proxy.size.width / 80))
            let availableBarWidth = max(0, proxy.size.width - spacing * CGFloat(barHeights.count - 1))
            let barWidth = min(4, max(2.2, availableBarWidth / CGFloat(barHeights.count)))

            HStack(spacing: spacing) {
                ForEach(barHeights.indices, id: \.self) { index in
                    Capsule(style: .continuous)
                        .fill(Color.white.opacity(isActive ? 0.95 : 0.72))
                        .frame(width: barWidth, height: barHeights[index])
                        .scaleEffect(
                            x: 1,
                            y: isActive && animates ? activeScale(for: index) : 0.58,
                            anchor: .center
                        )
                        .animation(
                            .easeInOut(duration: 0.58 + Double(index % 5) * 0.06)
                                .repeatForever(autoreverses: true)
                                .delay(Double(index % 7) * 0.035),
                            value: animates
                        )
                }
            }
            .frame(width: proxy.size.width, height: proxy.size.height, alignment: .center)
        }
        .frame(height: 44)
        .frame(minWidth: 0, maxWidth: .infinity)
        .clipped()
        .onAppear {
            animates = isActive
        }
        .onChange(of: isActive) { _, newValue in
            animates = newValue
        }
    }

    private func activeScale(for index: Int) -> CGFloat {
        let pattern: [CGFloat] = [0.74, 1.08, 0.82, 1.2, 0.92, 1.32, 0.86]
        return pattern[index % pattern.count]
    }
}

struct RecordDetailView: View {
    let recordId: UUID
    var store: LedgerStore = TallyLedgerEnvironment.sharedStore
    let categories: [Category]
    let onSaved: (LedgerRecord) -> Void
    let onDeleted: () -> Void

    @Environment(\.dismiss) private var dismiss

    @State private var record: LedgerRecord?
    @State private var amountText = ""
    @State private var selectedCategoryId: UUID?
    @State private var noteText = ""
    @State private var occurredAt = Date()
    @State private var isLoading = false
    @State private var isSaving = false
    @State private var isDeleting = false
    @State private var errorMessage: String?
    @State private var showDeleteConfirm = false

    var body: some View {
        NavigationStack {
            GeometryReader { proxy in
                let viewportWidth = proxy.size.width
                let horizontalInset = TallyLayoutMetrics.screenPadding(for: viewportWidth)

                ScrollView {
                    VStack(alignment: .leading, spacing: TallyLayoutMetrics.sectionSpacing) {
                        TallyPageTopBar(
                            title: "记录详情".localized,
                            leadingSystemImage: "chevron.left",
                            trailingSystemImage: "ellipsis"
                        ) {
                            dismiss()
                        } onTrailingTap: {}

                        if isLoading {
                            ProgressView("正在加载...".localized)
                                .frame(maxWidth: .infinity, alignment: .center)
                                .padding(.top, 32)
                        } else {
                            detailCard
                        }
                    }
                    .padding(.horizontal, horizontalInset)
                    .padding(.top, horizontalInset)
                    .padding(.bottom, 40)
                    .frame(width: viewportWidth, alignment: .leading)
                }
                .accessibilityIdentifier("recorddetail-scroll-view")
                .background(TallyWarmBackground())
                .safeAreaInset(edge: .bottom) {
                    actionBar(horizontalInset: horizontalInset)
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .task(id: recordId) {
                await loadRecord()
            }
            .alert("删除这条记录？".localized, isPresented: $showDeleteConfirm) {
                Button("取消".localized, role: .cancel) {}
                Button("删除".localized, role: .destructive) {
                    Task {
                        await deleteRecord()
                    }
                }
            } message: {
                Text("删除后不会恢复。".localized)
            }
        }
    }

    private var detailCard: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(spacing: 10) {
                Text("这条记录".localized)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(TallyPalette.textSecondary)

                Text(detailAmountText)
                    .font(.system(size: 48, weight: .bold, design: .rounded))
                    .foregroundStyle(detailKind == .income ? TallyPalette.success : TallyPalette.textPrimary)
                    .frame(maxWidth: .infinity)

                if let category = selectedCategory {
                    HStack(spacing: 8) {
                        Image(systemName: category.icon)
                            .font(.system(size: 12, weight: .semibold))

                        Text(category.localizedName)
                            .font(.system(size: 13, weight: .semibold))
                    }
                    .foregroundStyle(TallyPalette.textPrimary)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 9)
                    .background(Color(hex: category.tintHex).opacity(0.88), in: Capsule())
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)

            VStack(spacing: 14) {
                RecordDetailInfoRow(title: "类型".localized, value: detailKind.title)
                Divider().overlay(TallyPalette.line)
                RecordDetailInfoRow(title: "时间".localized, value: DisplayFormatters.dateTime(occurredAt))
                Divider().overlay(TallyPalette.line)
                RecordDetailInfoRow(title: "备注".localized, value: noteText.isEmpty ? "未添加备注".localized : noteText)
            }
            .padding(20)
            .background(Color.white.opacity(0.92), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .stroke(TallyPalette.line, lineWidth: 1)
            )

            VStack(alignment: .leading, spacing: 14) {
                Text("编辑内容".localized)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(TallyPalette.textPrimary)

                TallyInlineField(label: "金额".localized) {
                    TextField("0".localized, text: $amountText)
                        .keyboardType(.decimalPad)
                        .multilineTextAlignment(.trailing)
                        .foregroundStyle(TallyPalette.textPrimary)
                        .accessibilityIdentifier("recorddetail-amount-field")
                }

                Divider().overlay(TallyPalette.line)

                DatePicker(
                    "时间".localized,
                    selection: $occurredAt,
                    displayedComponents: [.date, .hourAndMinute]
                )
                .tint(TallyPalette.accent)
            }
            .padding(20)
            .background(Color.white.opacity(0.92), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .stroke(TallyPalette.line, lineWidth: 1)
            )

            VStack(alignment: .leading, spacing: 12) {
                Text("备注".localized)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(TallyPalette.textPrimary)

                TextField("给这笔写个备注".localized, text: $noteText, axis: .vertical)
                    .lineLimit(3...6)
                    .frame(minHeight: 72, alignment: .topLeading)
                    .padding(12)
                    .foregroundStyle(TallyPalette.textPrimary)
                    .background(Color.white.opacity(0.86), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .stroke(TallyPalette.line, lineWidth: 1)
                    )
                    .accessibilityIdentifier("recorddetail-note-field")
            }
            .padding(20)
            .background(Color.white.opacity(0.92), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .stroke(TallyPalette.line, lineWidth: 1)
            )

            VStack(alignment: .leading, spacing: 10) {
                Text("分类".localized)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(TallyPalette.textPrimary)

                Text("切换到收入分类时，这条记录会自动变成收入。".localized)
                    .font(.footnote)
                    .foregroundStyle(TallyPalette.textSecondary)

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(categories) { category in
                            TallyCategoryChip(
                                category: category,
                                isSelected: category.id == selectedCategoryId
                            ) {
                                selectedCategoryId = category.id
                            }
                        }
                    }
                    .padding(.vertical, 1)
                }
            }
            .padding(20)
            .background(Color.white.opacity(0.92), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .stroke(TallyPalette.line, lineWidth: 1)
            )

            if let errorMessage {
                Text(errorMessage)
                    .font(.footnote)
                    .foregroundStyle(TallyPalette.danger)
            }
        }
    }

    private func actionBar(horizontalInset: CGFloat) -> some View {
        VStack(spacing: 12) {
            Button {
                Task {
                    await saveRecord()
                }
            } label: {
                HStack {
                    if isSaving {
                        ProgressView()
                            .tint(.white)
                    }
                    Text(isSaving ? "保存中...".localized : "保存修改".localized)
                }
            }
            .buttonStyle(TallyPrimaryButtonStyle())
            .disabled(isSaving || isDeleting)
            .accessibilityIdentifier("recorddetail-save-button")

            Button {
                showDeleteConfirm = true
            } label: {
                HStack(spacing: 8) {
                    if isDeleting {
                        ProgressView()
                            .tint(TallyPalette.danger)
                    }
                    Text("删除这条记录".localized)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(TallyPalette.danger)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
            }
            .buttonStyle(.plain)
            .disabled(isSaving || isDeleting)
            .accessibilityIdentifier("recorddetail-delete-button")
        }
        .padding(.horizontal, horizontalInset)
        .padding(.top, 12)
        .padding(.bottom, 10)
        .background(
            VStack(spacing: 0) {
                Rectangle()
                    .fill(TallyPalette.line)
                    .frame(height: 1)
                    .opacity(0.4)

                LinearGradient(
                    colors: [TallyPalette.background.opacity(0.2), TallyPalette.background.opacity(0.94)],
                    startPoint: .top,
                    endPoint: .bottom
                )
            }
        )
    }

    private var selectedCategory: Category? {
        categories.first(where: { $0.id == selectedCategoryId }) ?? record?.category
    }

    private var detailKind: RecordKind {
        selectedCategory?.kind ?? record?.kind ?? .expense
    }

    private var detailAmountText: String {
        guard let cents = TallyAmountCodec.cents(from: amountText) ?? record?.amountCents else {
            return TallyAmountCodec.zeroDisplay(kind: detailKind)
        }
        return TallyAmountCodec.signedDisplay(cents: cents, kind: detailKind)
    }

    private func loadRecord() async {
        isLoading = true
        defer { isLoading = false }

        do {
            guard let loaded = try await store.record(id: recordId) else {
                errorMessage = "没有找到这条记录。".localized
                return
            }

            record = loaded
            amountText = TallyAmountCodec.editorText(from: loaded.amountCents)
            selectedCategoryId = loaded.category.id
            noteText = loaded.note
            occurredAt = loaded.occurredAt
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func saveRecord() async {
        guard let amount = TallyAmountCodec.cents(from: amountText) else {
            errorMessage = "请输入有效金额。".localized
            return
        }

        guard let selectedCategoryId, var record else {
            errorMessage = "请选择一个分类。".localized
            return
        }

        guard let selectedCategory = categories.first(where: { $0.id == selectedCategoryId }) else {
            errorMessage = "当前分类不可用，请重新选择。".localized
            return
        }

        isSaving = true
        defer { isSaving = false }

        record.amountCents = amount
        record.category = selectedCategory
        record.kind = selectedCategory.kind
        let fallbackNote = selectedCategory.kind == .income ? "收入入账".localized : "日常支出".localized
        record.note = noteText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? fallbackNote : noteText
        record.occurredAt = occurredAt
        record.updatedAt = Date()

        do {
            try await store.updateRecord(record)
            onSaved(record)
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func deleteRecord() async {
        isDeleting = true
        defer { isDeleting = false }

        do {
            try await store.deleteRecord(id: recordId)
            onDeleted()
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

private struct RecordDetailInfoRow: View {
    let title: String
    let value: String

    var body: some View {
        HStack(spacing: 16) {
            Text(title)
                .font(.system(size: 13, weight: .regular))
                .foregroundStyle(TallyPalette.textSecondary)

            Spacer()

            Text(value)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(TallyPalette.textPrimary)
                .multilineTextAlignment(.trailing)
        }
    }
}

private struct TallyInlineField<Content: View>: View {
    let label: String
    let content: Content

    init(label: String, @ViewBuilder content: () -> Content) {
        self.label = label
        self.content = content()
    }

    var body: some View {
        HStack(spacing: 12) {
            Text(label)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(TallyPalette.textPrimary)

            Spacer(minLength: 12)

            content
                .font(.subheadline.weight(.semibold))
        }
    }
}
