import Foundation
import ImageIO
@preconcurrency import Vision

struct OCRRecognizedLine: Equatable {
    var text: String
    var boundingBox: CGRect
    var confidence: Float

    init(text: String, boundingBox: CGRect, confidence: Float = 1) {
        self.text = text
        self.boundingBox = boundingBox
        self.confidence = confidence
    }
}

struct ReceiptRecognitionResult: Equatable {
    var inputText: String
    var previewText: String
}

struct ReceiptTransactionCandidate: Identifiable, Equatable {
    var id = UUID()
    var merchant: String
    var sourceCategory: String?
    var timeText: String?
    var amountCents: Int64
    var kind: RecordKind
    var rawAmount: String
    var rawLines: [String]
    var occurredAt: Date
    var suggestedCategoryID: UUID?
    var confidence: Double

    var sourceText: String {
        rawLines.joined(separator: " / ")
    }
}

struct ReceiptRecognitionOutcome: Equatable {
    var singleResult: ReceiptRecognitionResult
    var transactions: [ReceiptTransactionCandidate]
}

struct OCRService {
    func recognizeText(from imageData: Data) async throws -> [String] {
        try await recognizeLines(from: imageData).map(\.text)
    }

    func recognizeLines(from imageData: Data) async throws -> [OCRRecognizedLine] {
        guard let source = CGImageSourceCreateWithData(imageData as CFData, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else {
            throw ReceiptInputError.imageDecodeFailed
        }

        return try await withCheckedThrowingContinuation { continuation in
            let request = VNRecognizeTextRequest { request, error in
                if let error {
                    continuation.resume(throwing: error)
                    return
                }

                let observations = (request.results as? [VNRecognizedTextObservation]) ?? []
                let lines = observations
                    .compactMap { observation -> OCRRecognizedLine? in
                        guard let candidate = observation.topCandidates(1).first else { return nil }
                        let text = candidate.string.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !text.isEmpty else { return nil }
                        return OCRRecognizedLine(
                            text: text,
                            boundingBox: observation.boundingBox,
                            confidence: candidate.confidence
                        )
                    }

                guard !lines.isEmpty else {
                    continuation.resume(throwing: ReceiptInputError.noTextFound)
                    return
                }

                continuation.resume(returning: lines)
            }

            request.recognitionLevel = .accurate
            request.usesLanguageCorrection = true
            request.recognitionLanguages = ["zh-Hans", "zh-Hant", "en-US"]

            let handler = VNImageRequestHandler(cgImage: image, options: [:])
            DispatchQueue.global(qos: .userInitiated).async {
                do {
                    try handler.perform([request])
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
    }
}

struct ReceiptParseService {
    func parse(lines: [String], sourceLabel: String) -> ReceiptRecognitionResult {
        let cleanedLines = lines
            .map { normalizeLine($0) }
            .filter { !$0.isEmpty }

        let amountCandidate = bestAmountCandidate(in: cleanedLines)
        let merchant = bestMerchantName(in: cleanedLines, amountLine: amountCandidate?.line)
        let note = merchant ?? sourceLabel
        let amountText = amountCandidate.map { TallyAmountCodec.editorText(from: $0.cents) } ?? ""

        let inputText: String
        if amountText.isEmpty {
            inputText = "\(note) \(cleanedLines.prefix(4).joined(separator: " "))"
                .trimmingCharacters(in: .whitespacesAndNewlines)
        } else {
            inputText = "\(note) \(amountText)"
        }

        let preview = cleanedLines.prefix(5).joined(separator: " / ")
        return ReceiptRecognitionResult(inputText: inputText, previewText: preview)
    }

    func parseTransactions(
        lines: [OCRRecognizedLine],
        sourceLabel: String,
        referenceDate: Date = Date()
    ) -> [ReceiptTransactionCandidate] {
        let positionedLines = lines.enumerated()
            .map { index, line in
                PositionedReceiptLine(
                    index: index,
                    text: normalizeLine(line.text),
                    boundingBox: line.boundingBox,
                    confidence: line.confidence
                )
            }
            .filter { !$0.text.isEmpty }

        let anchors = positionedLines
            .compactMap(transactionAmountAnchor(from:))
            .sorted { $0.centerY > $1.centerY }

        guard !anchors.isEmpty else { return [] }

        return anchors.enumerated().compactMap { index, anchor in
            let previousCenterY = index == 0 ? min(1, anchor.centerY + 0.15) : anchors[index - 1].centerY
            let nextCenterY = index == anchors.count - 1 ? max(0, anchor.centerY - 0.15) : anchors[index + 1].centerY
            let topBoundary = min(1, (previousCenterY + anchor.centerY) / 2)
            let bottomBoundary = max(0, (anchor.centerY + nextCenterY) / 2)
            let groupLines = positionedLines
                .filter { line in
                    line.index != anchor.line.index
                        && line.centerY <= topBoundary
                        && line.centerY >= bottomBoundary
                        && line.boundingBox.minX >= 0.12
                        && line.boundingBox.minX < 0.78
                }
                .sorted { lhs, rhs in
                    if abs(lhs.centerY - rhs.centerY) < 0.006 {
                        return lhs.boundingBox.minX < rhs.boundingBox.minX
                    }
                    return lhs.centerY > rhs.centerY
                }

            let sourceCategory = bestSourceCategory(in: groupLines)
            let timeText = bestTimeText(in: groupLines)
            let groupText = ([anchor.line.text] + groupLines.map(\.text)).joined(separator: " ")
            let kind = resolvedKind(for: anchor, sourceCategory: sourceCategory, groupText: groupText)
            let merchant = bestTransactionMerchant(in: groupLines, sourceLabel: sourceLabel)
            let occurredAt = resolveReceiptDate(from: timeText, referenceDate: referenceDate)
            let categoryID = suggestedCategoryID(
                sourceCategory: sourceCategory,
                merchant: merchant,
                kind: kind
            )
            let confidence = transactionConfidence(
                anchor: anchor,
                merchant: merchant,
                sourceCategory: sourceCategory,
                timeText: timeText
            )
            let rawLines = ([merchant] + [sourceCategory, timeText].compactMap { $0 } + [anchor.line.text])
                .filter { !$0.isEmpty }

            guard !merchant.isEmpty else { return nil }
            return ReceiptTransactionCandidate(
                merchant: merchant,
                sourceCategory: sourceCategory,
                timeText: timeText,
                amountCents: anchor.amountCents,
                kind: kind,
                rawAmount: anchor.rawAmount,
                rawLines: rawLines,
                occurredAt: occurredAt,
                suggestedCategoryID: categoryID,
                confidence: confidence
            )
        }
    }

    func fallbackInput(from imageData: Data, sourceLabel: String) -> ReceiptRecognitionResult? {
        guard !imageData.isEmpty else { return nil }
        return ReceiptRecognitionResult(
            inputText: "\(sourceLabel) ",
            previewText: ""
        )
    }

    private func normalizeLine(_ line: String) -> String {
        (line.applyingTransform(.fullwidthToHalfwidth, reverse: false) ?? line)
            .replacingOccurrences(of: "\u{00A0}", with: " ")
            .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func bestAmountCandidate(in lines: [String]) -> ReceiptAmountCandidate? {
        let keywordWeights = [
            "支付金额": 80, "实付": 78, "应付": 72, "合计": 70, "总计": 70,
            "总额": 68, "付款": 60, "收款": 60, "金额": 54, "￥": 40, "¥": 40
        ]

        let pattern = #"(?:(?:¥|￥|rmb|cny)\s*)?([+-]?(?:(?:\d{1,3}(?:,\d{3})+|\d{1,6})(?:\.\d{1,2})?|\d{1,6},\d{1,2}))(?:\s*(?:元|块|人民币|rmb|cny|¥|￥))?"#
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else {
            return nil
        }

        var candidates: [ReceiptAmountCandidate] = []
        for (lineIndex, line) in lines.enumerated() {
            let nsLine = line as NSString
            let matches = regex.matches(in: line, range: NSRange(location: 0, length: nsLine.length))
            for match in matches {
                let fullRange = match.range(at: 0)
                let numberRange = match.range(at: 1)
                guard fullRange.location != NSNotFound, numberRange.location != NSNotFound else { continue }

                let raw = nsLine.substring(with: fullRange)
                let number = normalizedNumber(nsLine.substring(with: numberRange))
                guard let parsedCents = DraftRecordBuilder.cents(from: number) else { continue }
                let cents = abs(parsedCents)
                guard cents > 0, cents < 10_000_000 else { continue }

                var score = max(0, 28 - lineIndex)
                if raw.contains("¥") || raw.contains("￥") || raw.contains("元") || raw.contains("块") { score += 18 }
                if raw.contains("-") || line.range(of: #"-\s*\d"#, options: .regularExpression) != nil { score += 95 }
                if amountIsNearLineEnd(fullRange: fullRange, lineLength: nsLine.length) { score += 36 }
                for (keyword, weight) in keywordWeights where line.localizedCaseInsensitiveContains(keyword) {
                    score += weight
                }
                if looksLikeSummaryLine(line) {
                    score -= 120
                }
                if line.localizedCaseInsensitiveContains("优惠") || line.localizedCaseInsensitiveContains("折扣") {
                    score -= 42
                }

                candidates.append(
                    ReceiptAmountCandidate(
                        cents: cents,
                        score: score,
                        line: line,
                        rawAmount: raw,
                        lineIndex: lineIndex
                    )
                )
            }
        }

        return candidates.max { lhs, rhs in
            if lhs.score == rhs.score {
                return lhs.lineIndex > rhs.lineIndex
            }
            return lhs.score < rhs.score
        }
    }

    private func transactionAmountAnchor(from line: PositionedReceiptLine) -> ReceiptTransactionAmountAnchor? {
        guard line.boundingBox.minX > 0.72 else { return nil }
        guard line.centerY < 0.68 else { return nil }
        guard !looksLikeSummaryLine(line.text) else { return nil }

        if let signed = signedAmount(from: line.text) {
            return ReceiptTransactionAmountAnchor(
                line: line,
                amountCents: signed.amountCents,
                rawAmount: signed.rawAmount,
                explicitSign: signed.sign
            )
        }

        guard !line.text.contains("¥"), !line.text.contains("￥") else { return nil }
        guard let unsigned = unsignedTransactionAmount(from: line.text) else { return nil }
        return ReceiptTransactionAmountAnchor(
            line: line,
            amountCents: unsigned.amountCents,
            rawAmount: unsigned.rawAmount,
            explicitSign: nil
        )
    }

    private func signedAmount(from text: String) -> (amountCents: Int64, rawAmount: String, sign: String)? {
        let pattern = #"^([+-])\s*(?:(?:¥|￥|rmb|cny)\s*)?((?:\d{1,3}(?:,\d{3})+|\d{1,6})(?:\.\d{1,2})?|\d{1,6},\d{1,2})$"#
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else { return nil }
        let nsText = text as NSString
        guard let match = regex.firstMatch(in: text, range: NSRange(location: 0, length: nsText.length)) else {
            return nil
        }

        let sign = nsText.substring(with: match.range(at: 1))
        let number = normalizedNumber(nsText.substring(with: match.range(at: 2)))
        guard let cents = DraftRecordBuilder.cents(from: number), cents > 0 else { return nil }
        return (cents, text, sign)
    }

    private func unsignedTransactionAmount(from text: String) -> (amountCents: Int64, rawAmount: String)? {
        let pattern = #"^((?:\d{1,3}(?:,\d{3})+|\d{1,6})(?:\.\d{2})|\d{1,6},\d{2})$"#
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else { return nil }
        let nsText = text as NSString
        guard let match = regex.firstMatch(in: text, range: NSRange(location: 0, length: nsText.length)) else {
            return nil
        }

        let number = normalizedNumber(nsText.substring(with: match.range(at: 1)))
        guard let cents = DraftRecordBuilder.cents(from: number), cents > 0 else { return nil }
        return (cents, text)
    }

    private func resolvedKind(
        for anchor: ReceiptTransactionAmountAnchor,
        sourceCategory: String?,
        groupText: String
    ) -> RecordKind {
        if anchor.explicitSign == "+" {
            return .income
        }
        if anchor.explicitSign == "-" {
            return .expense
        }

        let incomeHints = ["收入", "转入", "自动转入", "收款", "退款", "到账", "红包"]
        if incomeHints.contains(where: { groupText.localizedCaseInsensitiveContains($0) }) {
            return .income
        }
        if let sourceCategory,
           ["投资理财", "转账红包"].contains(where: { sourceCategory.localizedCaseInsensitiveContains($0) }) {
            return .income
        }
        return .expense
    }

    private func bestSourceCategory(in lines: [PositionedReceiptLine]) -> String? {
        lines
            .map(\.text)
            .first { knownSourceCategory(from: $0) != nil }
            .flatMap(knownSourceCategory(from:))
    }

    private func knownSourceCategory(from text: String) -> String? {
        let categories = [
            "日用百货", "文化休闲", "投资理财", "转账红包", "商业服务",
            "餐饮美食", "交通出行", "服饰装扮", "生活服务", "医疗健康",
            "住房物业", "教育培训", "数码电器", "运动户外", "美容美发"
        ]
        return categories.first { text.localizedCaseInsensitiveContains($0) }
    }

    private func bestTimeText(in lines: [PositionedReceiptLine]) -> String? {
        lines.map(\.text).first { looksLikeReceiptTime($0) }
    }

    private func looksLikeReceiptTime(_ text: String) -> Bool {
        text.range(
            of: #"(今天|昨天|前天|\d{1,2}月\d{1,2}日|\d{4}[-/年]\d{1,2}[-/月]\d{1,2})\s*\d{1,2}[:：]\d{1,2}"#,
            options: .regularExpression
        ) != nil
    }

    private func bestTransactionMerchant(
        in lines: [PositionedReceiptLine],
        sourceLabel: String
    ) -> String {
        let blockedTokens = [
            "等待确认", "自动扣款成功", "交易成功", "付款成功", "收款成功",
            "客服", "搜索", "筛选", "全部", "支出", "收入"
        ]

        for line in lines {
            guard knownSourceCategory(from: line.text) == nil else { continue }
            guard !looksLikeReceiptTime(line.text) else { continue }
            guard signedAmount(from: line.text) == nil, unsignedTransactionAmount(from: line.text) == nil else { continue }
            guard !blockedTokens.contains(where: { line.text.localizedCaseInsensitiveContains($0) }) else { continue }

            let merchant = cleanedMerchantName(from: line.text) ?? line.text
            let cleaned = merchant
                .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
                .trimmingCharacters(in: .whitespacesAndNewlines)
            guard cleaned.count >= 2 else { continue }
            return String(cleaned.prefix(32))
        }

        return sourceLabel
    }

    private func resolveReceiptDate(from timeText: String?, referenceDate: Date) -> Date {
        guard let timeText else { return referenceDate }

        let calendar = Calendar.tallyDefault
        let todayStart = calendar.startOfDay(for: referenceDate)
        let dayOffset: Int
        if timeText.contains("前天") {
            dayOffset = -2
        } else if timeText.contains("昨天") {
            dayOffset = -1
        } else {
            dayOffset = 0
        }

        let day = calendar.date(byAdding: .day, value: dayOffset, to: todayStart) ?? todayStart
        guard let clock = receiptClockTime(in: timeText) else { return day }
        return calendar.date(
            bySettingHour: clock.hour,
            minute: clock.minute,
            second: 0,
            of: day
        ) ?? day
    }

    private func receiptClockTime(in text: String) -> (hour: Int, minute: Int)? {
        guard let regex = try? NSRegularExpression(pattern: #"(\d{1,2})[:：](\d{1,2})"#) else {
            return nil
        }
        let nsText = text as NSString
        guard let match = regex.firstMatch(in: text, range: NSRange(location: 0, length: nsText.length)),
              let hour = Int(nsText.substring(with: match.range(at: 1))),
              let minute = Int(nsText.substring(with: match.range(at: 2))),
              (0...23).contains(hour),
              (0...59).contains(minute)
        else {
            return nil
        }
        return (hour, minute)
    }

    private func suggestedCategoryID(
        sourceCategory: String?,
        merchant: String,
        kind: RecordKind
    ) -> UUID? {
        if kind == .income {
            return SeedCatalog.incomeCategoryID
        }

        let text = "\(sourceCategory ?? "") \(merchant)"
        if ["餐饮", "美食", "咖啡", "奶茶", "饭"].contains(where: { text.localizedCaseInsensitiveContains($0) }) {
            return SeedCatalog.diningCategoryID
        }
        if ["交通", "出行", "打车", "地铁", "公交"].contains(where: { text.localizedCaseInsensitiveContains($0) }) {
            return SeedCatalog.commuteCategoryID
        }
        if ["日用百货", "购物", "服饰", "数码", "电器", "超市", "百货"].contains(where: { text.localizedCaseInsensitiveContains($0) }) {
            return SeedCatalog.shoppingCategoryID
        }
        if ["文化休闲", "娱乐", "游戏", "App Store", "Apple Music", "会员"].contains(where: { text.localizedCaseInsensitiveContains($0) }) {
            return SeedCatalog.entertainmentCategoryID
        }
        if ["住房", "物业", "生活服务", "家政", "水电"].contains(where: { text.localizedCaseInsensitiveContains($0) }) {
            return SeedCatalog.homeCategoryID
        }
        if ["医疗", "健康", "药", "医院"].contains(where: { text.localizedCaseInsensitiveContains($0) }) {
            return SeedCatalog.medicalCategoryID
        }
        return nil
    }

    private func transactionConfidence(
        anchor: ReceiptTransactionAmountAnchor,
        merchant: String,
        sourceCategory: String?,
        timeText: String?
    ) -> Double {
        var confidence = 0.52
        if anchor.explicitSign != nil { confidence += 0.16 }
        if merchant.count >= 2 { confidence += 0.12 }
        if sourceCategory != nil { confidence += 0.1 }
        if timeText != nil { confidence += 0.1 }
        return min(confidence, 0.96)
    }

    private func normalizedNumber(_ rawNumber: String) -> String {
        let trimmed = rawNumber.trimmingCharacters(in: .whitespacesAndNewlines)
        let unsigned = trimmed.trimmingCharacters(in: CharacterSet(charactersIn: "+-"))
        if unsigned.contains("."), unsigned.contains(",") {
            return unsigned.replacingOccurrences(of: ",", with: "")
        }
        return unsigned
    }

    private func amountIsNearLineEnd(fullRange: NSRange, lineLength: Int) -> Bool {
        lineLength - (fullRange.location + fullRange.length) <= 4
    }

    private func looksLikeSummaryLine(_ line: String) -> Bool {
        if line.localizedCaseInsensitiveContains("今年累计") || line.localizedCaseInsensitiveContains("预算") {
            return true
        }

        return line.range(
            of: #"^(支出|收入)\s*(¥|￥)?\s*\d"#,
            options: [.regularExpression, .caseInsensitive]
        ) != nil
    }

    private func bestMerchantName(in lines: [String], amountLine: String?) -> String? {
        if let amountLine,
           let cleaned = cleanedMerchantName(from: amountLine) {
            return cleaned
        }

        for line in lines.prefix(8) {
            if let cleaned = cleanedMerchantName(from: line) {
                return cleaned
            }
        }

        return nil
    }

    private func cleanedMerchantName(from line: String) -> String? {
        let blockedTokens = [
            "支付", "付款", "收款", "金额", "合计", "总计", "实付", "订单", "交易", "时间",
            "成功", "凭证", "账单", "小票", "微信", "支付宝", "客服", "搜索", "筛选",
            "商业服务", "文化休闲", "日用百货", "自动扣款"
        ]
        var trimmed = line
            .replacingOccurrences(of: #"(?:¥|￥)?\s*[+-]?(?:(?:\d{1,3}(?:,\d{3})+|\d{1,6})(?:\.\d{1,2})?|\d{1,6},\d{1,2})(?:\s*(?:元|块|人民币|rmb|cny|¥|￥))?"#, with: " ", options: [.regularExpression, .caseInsensitive])
            .replacingOccurrences(of: "商户", with: "")
            .replacingOccurrences(of: "店铺", with: "")
            .replacingOccurrences(of: "名称", with: "")
            .replacingOccurrences(of: ":", with: "")
            .replacingOccurrences(of: "：", with: "")
            .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)

        if let separatorRange = trimmed.range(of: #"[,，;；].*"#, options: .regularExpression) {
            trimmed.removeSubrange(separatorRange)
            trimmed = trimmed.trimmingCharacters(in: .whitespacesAndNewlines)
        }

        guard trimmed.count >= 2, trimmed.count <= 26 else { return nil }
        guard !trimmed.contains(where: { $0.isNumber }) || trimmed.count >= 4 else { return nil }
        guard !blockedTokens.contains(where: { trimmed.localizedCaseInsensitiveContains($0) }) else { return nil }
        return trimmed
    }
}

private struct ReceiptAmountCandidate {
    let cents: Int64
    let score: Int
    let line: String
    let rawAmount: String
    let lineIndex: Int
}

private struct PositionedReceiptLine {
    let index: Int
    let text: String
    let boundingBox: CGRect
    let confidence: Float

    var centerY: CGFloat {
        boundingBox.midY
    }
}

private struct ReceiptTransactionAmountAnchor {
    let line: PositionedReceiptLine
    let amountCents: Int64
    let rawAmount: String
    let explicitSign: String?

    var centerY: CGFloat {
        line.centerY
    }
}

enum ReceiptInputError: LocalizedError {
    case imageDecodeFailed
    case noTextFound

    var errorDescription: String? {
        switch self {
        case .imageDecodeFailed:
            return "图片读取失败，请换一张清晰截图。".localized
        case .noTextFound:
            return "没识别到文字，可先手动输入金额和备注。".localized
        }
    }
}
